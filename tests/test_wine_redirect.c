/* wine_redirect.h's rules, without Wine: which beginnings of a function are taken,
 * and the jumps written there. The bytes are those of Wine 10.10 (Android) and
 * Wine Staging 11.23 (macOS). tests/wine/redirect_in_wine.c tries it in Wine. */
#include <stdio.h>
#include "../wintab-src/wine_redirect.h"
static int bad, all;
#define CHECK(c, what) do { all++; if (!(c)) { bad++; printf("  FAIL %s\n", what); } } while (0)

int main(void) {
    static const uint8_t jump[32] = { 0x48, 0xff, 0x25, 0x31, 0x87, 0x0a, 0x00, 0x90 };
    static const uint8_t plain[32] = { 0xff, 0x25, 0x82, 0xd1, 0x0c, 0x00, 0x90 };
    static const uint8_t back[32] = { 0xff, 0x25, 0xf0, 0xff, 0xff, 0xff };
    static const uint8_t hook[32] = { 0x48, 0x8d, 0xa4, 0x24, 0, 0, 0, 0, 0x48, 0xff, 0x25, 0x89, 0x8f, 0x0a, 0x00 };
    static const uint8_t hook2[32] = { 0x48, 0x8d, 0xa4, 0x24, 0, 0, 0, 0, 0xff, 0x25, 0x86, 0x32, 0x04, 0x00 };
    static const uint8_t body[32] = { 0x48, 0x8d, 0xa4, 0x24, 0, 0, 0, 0, 0x53, 0x48, 0x81, 0xec };
    uint8_t call[32] = { 0x4c, 0x8b, 0xd1, 0xb8, 0x27, 0, 0, 0, 0xf6, 0x04, 0x25, 0x08, 0x03, 0xfe, 0x7f, 0x01, 0x75, 0x03,
                         0x0f, 0x05, 0xc3, 0xeb, 0x01, 0xc3, 0xff, 0x14, 0x25, 0x00, 0x10, 0xfe, 0x7f, 0xc3 };
    static const uint8_t get[32] = { 0x41, 0x57, 0x41, 0x56, 0x41, 0x55, 0x41, 0x54, 0x55, 0x57, 0x56, 0x53, 0x48, 0x83, 0xec, 0x78 };
    static const uint8_t odd[32] = { 0x55, 0x41, 0x57, 0x41, 0x56, 0x53 };
    static const uint8_t few[32] = { 0x56, 0x53, 0x48, 0x83, 0xec, 0x28 };
    static const uint8_t taken[32] = { 0xe9, 1, 2, 3, 4 };

    CHECK(wr_slot(jump) == 7 + 0xa8731, "GetPropW: the pointer it jumps through");
    CHECK(wr_slot(plain) == 6 + 0xcd182, "WaitMessage: the same without a prefix");
    CHECK(wr_slot(back) == 6 - 16, "a pointer before the function");
    CHECK(wr_slot(hook) == 15 + 0xa8f89, "GetMessageW: after Wine's place for hooks");
    CHECK(wr_slot(hook2) == 14 + 0x43286, "FindFirstFileExW: the same without a prefix");
    CHECK(!wr_slot(body) && !wr_slot(call) && !wr_slot(get), "a function with a body has no such pointer");

    CHECK(wr_moves(call) == WR_SYSCALL, "NtSetInformationFile: a system call is moved whole");
    call[4] = 0x7a; call[5] = 0x11;
    CHECK(wr_moves(call) == WR_SYSCALL, "another number, the same");
    for (int i = 8; i < 32; i++) {
        call[i] ^= 1;
        CHECK(!wr_moves(call), "a system call written in another way is left alone");
        call[i] ^= 1;
    }
    CHECK(wr_moves(get) == 6, "GetPrivateProfileStringW: three pushes");
    CHECK(wr_moves(odd) == 5, "whole pushes only, never half of one");
    CHECK(!wr_moves(few), "too few pushes for a jump");
    CHECK(!wr_moves(taken) && !wr_moves(jump) && !wr_moves(body), "anything else is left alone");

    uint8_t out[14], first[8];
    uint64_t to = 0;
    wr_far_jump(out, 0x123456789abcdef0ULL);
    memcpy(&to, out + 6, 8);
    CHECK(out[0] == 0xff && out[1] == 0x25 && !out[2] && !out[3] && !out[4] && !out[5] && to == 0x123456789abcdef0ULL, "the far jump");
    CHECK(wr_near_jump(get, 6, 0x17801d3b0ULL, 0x178000000ULL, first) && first[0] == 0xe9 && memcmp(first + 5, get + 5, 3) == 0, "the near jump leaves the rest");
    int32_t rel;
    memcpy(&rel, first + 1, 4);
    CHECK(0x17801d3b0ULL + 5 + (uint64_t)(int64_t)rel == 0x178000000ULL, "and arrives");
    CHECK(wr_near_jump(call, WR_SYSCALL, 0x170056764ULL, 0x170200000ULL, first) && memcmp(first, call, 3) == 0 && first[3] == 0xe9,
          "in a system call the jump takes the place of one whole instruction");
    memcpy(&rel, first + 4, 4);
    CHECK(0x170056764ULL + 8 + (uint64_t)(int64_t)rel == 0x170200000ULL, "and arrives too");
    CHECK(wr_near_jump(get, 6, 0x100000000ULL, 0x100000000ULL + 5 + 0x7fffffff, first), "the farthest there is");
    CHECK(!wr_near_jump(get, 6, 0x100000000ULL, 0x100000000ULL + 5 + 0x80000000ULL, first), "one byte too far");
    CHECK(!wr_near_jump(get, 6, 0x7ff800000000ULL, 0x140000000ULL, first), "far too far");
    printf("wine_redirect: %d checks, %d failed\n", all, bad);
    return bad != 0;
}
