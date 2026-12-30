// JarvisPad xinput9_1_0.dll — serves XInput slot 0 from UDP 127.0.0.1:28900
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <windows.h>
#include <stdint.h>

#define ERROR_DEVICE_NOT_CONNECTED_ 1167
#define PORT 28900

typedef struct { uint16_t wButtons; uint8_t bLeftTrigger, bRightTrigger; int16_t sThumbLX, sThumbLY, sThumbRX, sThumbRY; } GP;
typedef struct { uint32_t dwPacketNumber; GP Gamepad; } XSTATE;
typedef struct { uint8_t Type, SubType; uint16_t Flags; GP Gamepad; struct { uint8_t l, r; } Vibration; } XCAPS;

static CRITICAL_SECTION g_cs;
static SOCKET g_sock = INVALID_SOCKET;
static volatile LONG g_init = 0;
static GP g_pad; static uint32_t g_seq = 0; static ULONGLONG g_last = 0;

static void jp_init(void) {
    if (InterlockedCompareExchange(&g_init, 1, 0)) return;
    InitializeCriticalSection(&g_cs);
    WSADATA w; WSAStartup(MAKEWORD(2,2), &w);
    g_sock = socket(AF_INET, SOCK_DGRAM, 0);
    u_long nb = 1; ioctlsocket(g_sock, FIONBIO, &nb);
    BOOL re = TRUE; setsockopt(g_sock, SOL_SOCKET, SO_REUSEADDR, (char*)&re, sizeof(re));
    struct sockaddr_in a; a.sin_family = AF_INET; a.sin_port = htons(PORT); a.sin_addr.s_addr = inet_addr("127.0.0.1");
    bind(g_sock, (struct sockaddr*)&a, sizeof(a));
}

static void jp_drain(void) {
    char buf[64]; int n;
    while ((n = recv(g_sock, buf, sizeof(buf), 0)) >= 20) {
        if (buf[0]=='J' && buf[1]=='P' && buf[2]=='A' && buf[3]=='D') {
            memcpy(&g_seq, buf+4, 4);
            memcpy(&g_pad.wButtons, buf+8, 2);
            g_pad.bLeftTrigger = (uint8_t)buf[10]; g_pad.bRightTrigger = (uint8_t)buf[11];
            memcpy(&g_pad.sThumbLX, buf+12, 2); memcpy(&g_pad.sThumbLY, buf+14, 2);
            memcpy(&g_pad.sThumbRX, buf+16, 2); memcpy(&g_pad.sThumbRY, buf+18, 2);
            g_last = GetTickCount64();
        }
    }
}

__declspec(dllexport) DWORD WINAPI XInputGetState(DWORD i, XSTATE *st) {
    if (i != 0 || !st) return ERROR_DEVICE_NOT_CONNECTED_;
    jp_init();
    EnterCriticalSection(&g_cs); jp_drain();
    DWORD r;
    if (g_last && GetTickCount64() - g_last < 1500) {
        st->dwPacketNumber = g_seq; st->Gamepad = g_pad; r = ERROR_SUCCESS;
    } else r = ERROR_DEVICE_NOT_CONNECTED_;
    LeaveCriticalSection(&g_cs);
    return r;
}
__declspec(dllexport) DWORD WINAPI XInputSetState(DWORD i, void *vib) { return i == 0 ? ERROR_SUCCESS : ERROR_DEVICE_NOT_CONNECTED_; }
__declspec(dllexport) DWORD WINAPI XInputGetCapabilities(DWORD i, DWORD fl, XCAPS *c) {
    if (i != 0 || !c) return ERROR_DEVICE_NOT_CONNECTED_;
    jp_init(); memset(c, 0, sizeof(*c));
    c->Type = 1; c->SubType = 1; // GAMEPAD
    c->Gamepad.wButtons = 0xF3FF; c->Gamepad.bLeftTrigger = 255; c->Gamepad.bRightTrigger = 255;
    c->Gamepad.sThumbLX = (int16_t)0xFFC0; c->Gamepad.sThumbLY = (int16_t)0xFFC0;
    c->Gamepad.sThumbRX = (int16_t)0xFFC0; c->Gamepad.sThumbRY = (int16_t)0xFFC0;
    return ERROR_SUCCESS;
}
__declspec(dllexport) DWORD WINAPI XInputGetDSoundAudioDeviceGuids(DWORD i, GUID *r, GUID *cap) {
    if (i != 0) return ERROR_DEVICE_NOT_CONNECTED_;
    if (r) memset(r, 0, sizeof(GUID)); if (cap) memset(cap, 0, sizeof(GUID));
    return ERROR_SUCCESS;
}
__declspec(dllexport) void WINAPI XInputEnable(BOOL e) { (void)e; }
BOOL WINAPI DllMain(HINSTANCE h, DWORD r, LPVOID p) { return TRUE; }
