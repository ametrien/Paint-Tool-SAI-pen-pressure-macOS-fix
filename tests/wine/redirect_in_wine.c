/*
 * In a real Wine: stands in for SAI. It asks for its functions the way SAI does
 * (import table, and one address from GetProcAddress kept in its own data), loads
 * Pen's wintab32.dll, and says:
 *   - is every byte of this program the same afterwards, but for its own variables?
 *   - does Wine's rename bug (issue #25) go away? With WT_NO_RENAME_FIX it must show.
 *   - do messages, properties, files and drawing still work through Pen's versions?
 * No SAI is needed. Run by tests/wine/run.sh.
 */
#include <windows.h>
#include <stdio.h>
#include "../../wintab-src/wine_redirect.h"
static int bad;
static void say(int ok, const char *what) { printf("  %s %s\n", ok ? "ok  " : "FAIL", what); if (!ok) bad++; }

typedef LONG (WINAPI *setinfo_fn)(HANDLE, PVOID, PVOID, ULONG, int);
static setinfo_fn stored;               /* as SAI keeps it: an address among its data */

/* every section but .data and .bss, where this program's own variables are */
static unsigned long long image_sum(int *parts) {
    BYTE *b = (BYTE *)GetModuleHandleW(NULL);
    IMAGE_NT_HEADERS *nt = (IMAGE_NT_HEADERS *)(b + ((IMAGE_DOS_HEADER *)b)->e_lfanew);
    IMAGE_SECTION_HEADER *s = IMAGE_FIRST_SECTION(nt);
    unsigned long long h = 1469598103934665603ULL;
    *parts = 0;
    for (int i = 0; i < nt->FileHeader.NumberOfSections; i++) {
        if (!memcmp(s[i].Name, ".data", 6) || !memcmp(s[i].Name, ".bss", 5) || !memcmp(s[i].Name, ".CRT", 5)
            || !memcmp(s[i].Name, ".tls", 5)) continue;
        (*parts)++;
        for (DWORD k = 0; k < s[i].Misc.VirtualSize; k++) h = (h ^ b[s[i].VirtualAddress + k]) * 1099511628211ULL;
    }
    return h;
}

/* SAI's own way to rename: only the new name, in the folder the file is in */
static LONG bare_rename(void) {
    WCHAR dir[MAX_PATH], from[MAX_PATH], to[MAX_PATH];
    GetTempPathW(MAX_PATH - 40, dir);
    wsprintfW(from, L"%swr-from.dat", dir);
    wsprintfW(to, L"%swr-to.dat", dir);
    DeleteFileW(to);
    HANDLE h = CreateFileW(from, GENERIC_WRITE | DELETE, 0, NULL, CREATE_ALWAYS, 0, NULL);
    if (h == INVALID_HANDLE_VALUE) return -1;
    struct { FILE_RENAME_INFO i; WCHAR room[40]; } r;
    ULONG_PTR io[2] = { 0, 0 };
    memset(&r, 0, sizeof r);
    r.i.FileNameLength = 9 * sizeof(WCHAR);
    memcpy(r.i.FileName, L"wr-to.dat", 9 * sizeof(WCHAR));
    LONG st = stored(h, io, &r, sizeof r, 10);
    CloseHandle(h);
    if (st == 0 && GetFileAttributesW(to) == INVALID_FILE_ATTRIBUTES) st = -2;
    DeleteFileW(from);
    DeleteFileW(to);
    return st;
}

static int mine_calls, mine_from_here;
static BOOL (WINAPI *real_write)(LPCWSTR, LPCWSTR, LPCWSTR, LPCWSTR);
static DWORD (WINAPI *real_get)(LPCWSTR, LPCWSTR, LPCWSTR, LPWSTR, DWORD, LPCWSTR);
static int (WINAPI *real_release)(HWND, HDC);
static BOOL (WINAPI *real_wait)(void);
static BOOL WINAPI my_write(LPCWSTR a, LPCWSTR b, LPCWSTR c, LPCWSTR d) { mine_calls++; mine_from_here += wr_from_program(__builtin_return_address(0)); return real_write(a, b, c, d); }
static DWORD WINAPI my_get(LPCWSTR a, LPCWSTR b, LPCWSTR c, LPWSTR o, DWORD n, LPCWSTR f) { mine_calls++; mine_from_here += wr_from_program(__builtin_return_address(0)); return real_get(a, b, c, o, n, f); }
static int WINAPI my_release(HWND h, HDC d) { mine_calls++; mine_from_here += wr_from_program(__builtin_return_address(0)); return real_release(h, d); }
static BOOL WINAPI my_wait(void) { mine_calls++; mine_from_here += wr_from_program(__builtin_return_address(0)); return real_wait(); }

/* begins like one that could be redirected; it must never be */
__declspec(dllexport) __attribute__((naked)) int own_function(int x) {
    (void)x;
    __asm__("push %rbx\n push %rsi\n push %rdi\n push %rbp\n push %r12\n lea 1(%rcx),%eax\n"
            "pop %r12\n pop %rbp\n pop %rdi\n pop %rsi\n pop %rbx\n ret");
}

int main(int argc, char **argv) {
    int parts, parts2, fixed = argc > 1 && !strcmp(argv[1], "fixed");
    void *none = NULL;
    stored = (setinfo_fn)(void *)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "NtSetInformationFile");
    void *was = (void *)stored;
    unsigned long long before = image_sum(&parts);

    HMODULE pen = LoadLibraryW(L"pen-wintab32.dll");
    say(pen && GetProcAddress(pen, "SAIPP_BridgeBuild"), "Pen's own wintab32.dll is loaded");
    LONG st = bare_rename();
    printf("       the rename gave %08lx\n", (unsigned long)st);
    say(fixed ? st == 0 : st != 0, fixed ? "SAI's rename works with the fix" : "without the fix Wine's bug shows, so this test sees it");

    /* the rest of the functions, with stand-ins of this test's */
    say(wr_redirect("kernel32.dll", "WritePrivateProfileStringW", (void *)my_write, (void **)&real_write), "WritePrivateProfileStringW is redirected");
    say(wr_redirect("kernel32.dll", "GetPrivateProfileStringW", (void *)my_get, (void **)&real_get), "GetPrivateProfileStringW is redirected");
    say(wr_redirect("user32.dll", "ReleaseDC", (void *)my_release, (void **)&real_release), "ReleaseDC is redirected");
    say(wr_redirect("user32.dll", "WaitMessage", (void *)my_wait, (void **)&real_wait), "WaitMessage is redirected");
    say(!wr_redirect("no-such.dll", "X", (void *)my_wait, &none) && !wr_redirect("user32.dll", "NoSuch", (void *)my_wait, &none), "what is not there is refused");
    say(GetProcAddress(GetModuleHandleW(NULL), "own_function") && !wr_redirect("redirect_in_wine.exe", "own_function", (void *)my_wait, &none)
        && own_function(1) == 2, "a function of this program itself is refused");
    static const char *const others[] = { "GetPropW", "SetPropW", "GetMessageW", "PeekMessageW" };
    for (int i = 0; i < 4; i++) {
        BYTE *p = (BYTE *)(void *)GetProcAddress(GetModuleHandleW(L"user32.dll"), others[i]);
        say(p && wr_slot(p) != 0, others[i]);
    }
    static const char *const files[] = { "FindFirstFileExW", "FindNextFileW", "FindClose", "CreateFileW", "MoveFileExW" };
    for (int i = 0; i < 5; i++) {
        BYTE *p = (BYTE *)(void *)GetProcAddress(GetModuleHandleW(L"kernel32.dll"), files[i]);
        say(p && wr_slot(p) != 0, files[i]);
    }

    WCHAR ini[MAX_PATH], got[64] = L"";
    GetTempPathW(MAX_PATH - 20, ini);
    lstrcatW(ini, L"wr-test.ini");
    say(WritePrivateProfileStringW(L"A", L"key", L"value", ini) && GetPrivateProfileStringW(L"A", L"key", L"no", got, 64, ini) == 5
        && !lstrcmpW(got, L"value"), "a settings file is written and read through them");
    say(GetPrivateProfileStringW(L"B", L"key", L"no", got, 64, ini) == 2 && !lstrcmpW(got, L"no"), "and a missing entry gives the default");
    DeleteFileW(ini);

    HWND w = CreateWindowExW(0, L"STATIC", L"t", WS_OVERLAPPED, 0, 0, 50, 50, NULL, NULL, NULL, NULL);
    HDC dc = GetDC(w);
    say(w && dc && ReleaseDC(w, dc) == 1, "a window's DC is released");
    MSG m;
    PostMessageW(w, WM_APP, 7, 9);
    say(WaitMessage() && GetMessageW(&m, w, WM_APP, WM_APP) > 0 && m.wParam == 7 && m.lParam == 9, "a message arrives");
    PostMessageW(w, WM_APP, 8, 0);
    say(PeekMessageW(&m, w, WM_APP, WM_APP, PM_NOREMOVE) && PeekMessageW(&m, w, WM_APP, WM_APP, PM_REMOVE) && m.wParam == 8
        && !PeekMessageW(&m, w, WM_APP, WM_APP, PM_REMOVE), "and is looked at, then taken, once");
    int right = 1;
    for (ULONG_PTR i = 1; i < 2000; i++) right &= SetPropW(w, L"SYSTEMAX-WININFO", (HANDLE)i) && GetPropW(w, L"SYSTEMAX-WININFO") == (HANDLE)i;
    say(right && !GetPropW(w, L"other") && SetPropW(w, L"other", (HANDLE)5) && GetPropW(w, L"other") == (HANDLE)5, "2000 window notes, each the newest");
    DestroyWindow(w);
    printf("       %d calls came to this test's versions, %d of them straight from the program\n", mine_calls, mine_from_here);
    say(mine_calls >= 5 && mine_from_here >= 5, "calls from the program are known as such");

    unsigned long long after = image_sum(&parts2);
    say(parts == parts2 && parts >= 3 && before == after, "code, constants and import table of the program: not a byte changed");
    say((void *)stored == was, "the address it kept: not changed");
    printf("%s\n", bad ? "FAILED" : "all ok");
    return bad != 0;
}
