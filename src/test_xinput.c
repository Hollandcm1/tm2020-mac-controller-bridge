#include <windows.h>
#include <stdio.h>
#include <stdint.h>
typedef struct { uint16_t b; uint8_t lt, rt; int16_t lx, ly, rx, ry; } GP;
typedef struct { uint32_t n; GP g; } XS;
typedef DWORD (WINAPI *GS)(DWORD, XS*);
int main(void) {
    HMODULE m = LoadLibraryA("xinput9_1_0.dll");
    if (!m) { printf("LoadLibrary failed %lu\n", GetLastError()); return 1; }
    GS gs = (GS)GetProcAddress(m, "XInputGetState");
    if (!gs) { printf("no XInputGetState\n"); return 1; }
    printf("polling 8s...\n");
    for (int i = 0; i < 16; i++) {
        XS s; DWORD r = gs(0, &s);
        printf("r=%lu seq=%u buttons=%04x LX=%d LY=%d LT=%u\n", r, s.n, s.g.b, s.g.lx, s.g.ly, s.g.lt);
        Sleep(500);
    }
    return 0;
}
