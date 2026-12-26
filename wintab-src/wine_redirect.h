/*
 * wine_redirect.h: Pen's own version of a few of WINE'S functions.
 *
 * SPDX-License-Identifier: GPL-3.0-only
 * Additional terms (GPL 3, section 7): see NOTICE
 *
 * SAI calls Windows' functions, and here those are Wine's: user32.dll,
 * kernel32.dll and ntdll.dll, free software that may be changed. Where Pen has
 * to answer one of them itself (a Wine bug, a slow round trip), it changes Wine,
 * in memory and in this process only. NOTHING OF SAI IS WRITTEN TO: not its code,
 * not its import table, not its data. SAI calls the same address as before, and
 * wr_redirect refuses a module that is the program itself.
 *
 * Two ways, by how Wine's function begins:
 *   - wr_slot: most of these functions are one jump through a pointer in the DLL's
 *     own table ("jmp *NtUserGetMessage"). The pointer is exchanged.
 *   - wr_moves: the function has a body, or is a system call. Its first
 *     instructions are copied elsewhere, and a jump to Pen's function takes their
 *     place. Only beginnings that are known to work from any address are taken.
 * A function that begins in any other way stays as it is, and wr_redirect says 0:
 * the feature is off then, SAI works as in plain Wine.
 *
 * Both ways jump, never call, so __builtin_return_address(0) in Pen's function is
 * the place that called Wine's: wr_from_program tells SAI's calls from Wine's own.
 *
 * The same file is in the Mac project (wintab-src/) and in the Android project
 * (saistart/). The first part has no Windows in it, for the tests.
 */
#ifndef WINE_REDIRECT_H
#define WINE_REDIRECT_H
#include <stdint.h>
#include <string.h>

#define WR_SYSCALL 32                   /* bytes of one of Wine's system calls */

/* How far from the function's beginning the pointer is that it jumps through;
 * 0: it is not such a jump. Before the jump may be Wine's place for hooks. */
static int64_t wr_slot(const uint8_t *p) {
    static const uint8_t hookable[8] = { 0x48, 0x8d, 0xa4, 0x24, 0, 0, 0, 0 };   /* lea 0(%rsp),%rsp */
    int at = 0;
    int32_t off;
    if (memcmp(p, hookable, 8) == 0) at = 8;
    else if (p[0] == 0x66 && p[1] == 0x90) at = 2;
    if (p[at] == 0x48) at++;
    if (p[at] != 0xff || p[at + 1] != 0x25) return 0;
    memcpy(&off, p + at + 2, 4);
    return (int64_t)at + 6 + off;
}

/* How many bytes at the function's beginning can be moved elsewhere to make room
 * for a jump of 5: all of a system call, or whole pushes. 0: not known. */
static int wr_moves(const uint8_t *p) {
    /* mov %rcx,%r10; mov $number,%eax; testb $1,0x7ffe0308; jne +3; syscall; ret;
     * jmp +1; ret; call *0x7ffe1000; ret: no address in it depends on where it is */
    static const uint8_t before[4] = { 0x4c, 0x8b, 0xd1, 0xb8 };
    static const uint8_t after[24] = {
        0xf6, 0x04, 0x25, 0x08, 0x03, 0xfe, 0x7f, 0x01, 0x75, 0x03, 0x0f, 0x05,
        0xc3, 0xeb, 0x01, 0xc3, 0xff, 0x14, 0x25, 0x00, 0x10, 0xfe, 0x7f, 0xc3 };
    int n = 0;
    if (memcmp(p, before, 4) == 0) return memcmp(p + 8, after, 24) == 0 ? WR_SYSCALL : 0;
    while (n < 5) {
        if (p[n] >= 0x50 && p[n] <= 0x57) n += 1;                                  /* push %rax..%rdi */
        else if (p[n] == 0x41 && p[n + 1] >= 0x50 && p[n + 1] <= 0x57) n += 2;     /* push %r8..%r15 */
        else return 0;
    }
    return n;
}

/* "jmp *8 bytes further on", 14 bytes: reaches everywhere */
static void wr_far_jump(uint8_t *out, uint64_t to) {
    static const uint8_t jmp[6] = { 0xff, 0x25, 0, 0, 0, 0 };
    memcpy(out, jmp, 6);
    memcpy(out + 6, &to, 8);
}

/* The function's first 8 bytes with "jmp to" in them, to be written in one go. In a
 * system call the jump stands where "mov $number,%eax" was, 5 bytes for 5: a thread
 * that is between two instructions there at that moment goes on correctly.
 * 0: `to` is more than 2 GB away. */
static int wr_near_jump(const uint8_t *p, int moved, uint64_t from, uint64_t to, uint8_t out[8]) {
    int at = moved == WR_SYSCALL ? 3 : 0;
    int64_t dist = (int64_t)(to - (from + (uint64_t)at + 5));
    int32_t rel = (int32_t)dist;
    if (rel != dist) return 0;
    memcpy(out, p, 8);
    out[at] = 0xe9;
    memcpy(out + at + 1, &rel, 4);
    return 1;
}

#ifdef _WIN32
#include <windows.h>

static DWORD wr_size(HMODULE m) {
    const IMAGE_DOS_HEADER *dos = (const IMAGE_DOS_HEADER *)m;
    if (!m || dos->e_magic != IMAGE_DOS_SIGNATURE) return 0;
    const IMAGE_NT_HEADERS *nt = (const IMAGE_NT_HEADERS *)((const BYTE *)m + dos->e_lfanew);
    return nt->Signature == IMAGE_NT_SIGNATURE ? nt->OptionalHeader.SizeOfImage : 0;
}

static int wr_inside(HMODULE m, const void *p) {
    return m && (const BYTE *)p >= (const BYTE *)m && (SIZE_T)((const BYTE *)p - (const BYTE *)m) < wr_size(m);
}

/* did the program itself (SAI) call, and not a DLL? For __builtin_return_address(0) */
static int wr_from_program(const void *back) {
    static HMODULE program;
    static DWORD size;
    if (!size) { program = GetModuleHandleW(NULL); size = wr_size(program); }
    return (SIZE_T)((const BYTE *)back - (const BYTE *)program) < size;
}

/* a page of our own that a jump from `where` can reach */
static BYTE *wr_page_near(const BYTE *where) {
    const ULONG_PTR step = 0x10000, most = 0x70000000, at = (ULONG_PTR)where & ~(step - 1);
    for (ULONG_PTR d = step; d < most; d += step)
        for (int up = 0; up < 2; up++) {
            if (!up && d >= at) continue;
            MEMORY_BASIC_INFORMATION is;
            void *want = (void *)(up ? at + d : at - d);
            if (!VirtualQuery(want, &is, sizeof is) || is.State != MEM_FREE) continue;
            BYTE *page = (BYTE *)VirtualAlloc(want, 4096, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
            if (page) return page;
        }
    return NULL;
}

/* Calls of Wine's `dll`!`fn` go to `mine` from now on; *real is Wine's own, set
 * before the first call can arrive. 1: done. 0: nothing changed. Each function once. */
static int wr_redirect(const char *dll, const char *fn, void *mine, void **real) {
#ifndef _WIN64
    (void)dll; (void)fn; (void)mine; (void)real;
    return 0;
#else
    HMODULE wine = GetModuleHandleA(dll);
    BYTE *p = wine ? (BYTE *)(void *)GetProcAddress(wine, fn) : NULL;
    DWORD old;
    if (!p || wine == GetModuleHandleW(NULL) || !wr_inside(wine, p) || !wr_inside(wine, p + WR_SYSCALL)) return 0;

    int64_t off = wr_slot(p);
    if (off) {
        void **slot = (void **)(p + off);
        if (!wr_inside(wine, slot) || ((ULONG_PTR)slot & 7)) return 0;
        if (*slot == mine) return 1;
        if (!VirtualProtect(slot, sizeof *slot, PAGE_READWRITE, &old)) return 0;
        *real = *slot;
        InterlockedExchangePointer(slot, mine);
        VirtualProtect(slot, sizeof *slot, old, &old);
        return 1;
    }

    int n = wr_moves(p);
    BYTE *page = n ? wr_page_near(p) : NULL;
    uint8_t first[8];
    if (!page) return 0;
    wr_far_jump(page, (uint64_t)(ULONG_PTR)mine);            /* 0: to ours */
    memcpy(page + 64, p, (size_t)n);                         /* 64: Wine's beginning, then on in Wine's */
    if (n != WR_SYSCALL) wr_far_jump(page + 64 + n, (uint64_t)(ULONG_PTR)(p + n));
    if (!wr_near_jump(p, n, (uint64_t)(ULONG_PTR)p, (uint64_t)(ULONG_PTR)page, first)
        || !VirtualProtect(page, 4096, PAGE_EXECUTE_READ, &old)
        || !VirtualProtect(p, 8, PAGE_EXECUTE_READWRITE, &old)) {
        VirtualFree(page, 0, MEM_RELEASE);
        return 0;
    }
    *real = page + 64;
    uint64_t word;
    memcpy(&word, first, 8);
    InterlockedExchange64((volatile LONG64 *)(void *)p, (LONG64)word);
    VirtualProtect(p, 8, old, &old);
    return 1;
#endif
}
#endif /* _WIN32 */
#endif
