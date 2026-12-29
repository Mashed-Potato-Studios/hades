// Windows settings that Hades asks through the operating system instead of a command line.
#include <windows.h>
#include <winreg.h>
#include <stdint.h>

// Whether Windows is set to reduce motion (Animation effects off).
int32_t hades_win_reduce_motion(void) {
    BOOL enabled = TRUE;
    if (!SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0u, &enabled, 0u)) return 0;
    return enabled ? 0 : 1;
}

// Puts the Hades icon on this process's windows. The icon resource is the first icon in the
// program, added by scripts/embed-windows-icon.ps1. Loaded once and kept for as long as the
// windows use it.
static HICON icon_big = NULL;
static HICON icon_small = NULL;

static BOOL CALLBACK icon_on_window(HWND window, LPARAM unused) {
    (void)unused;
    DWORD owner = 0u;
    GetWindowThreadProcessId(window, &owner);
    if (owner != GetCurrentProcessId()) return TRUE;
    if (icon_big != NULL) {
        SendMessageTimeoutW(window, WM_SETICON, (WPARAM)ICON_BIG, (LPARAM)icon_big, SMTO_ABORTIFHUNG, 1000u, NULL);
        SetClassLongPtrW(window, GCLP_HICON, (LONG_PTR)icon_big);
    }
    if (icon_small != NULL) {
        SendMessageTimeoutW(window, WM_SETICON, (WPARAM)ICON_SMALL, (LPARAM)icon_small, SMTO_ABORTIFHUNG, 1000u, NULL);
        SetClassLongPtrW(window, GCLP_HICONSM, (LONG_PTR)icon_small);
    }
    return TRUE;
}

int32_t hades_win_set_icon(void) {
    if (icon_big == NULL && icon_small == NULL) {
        HINSTANCE instance = GetModuleHandleW(NULL);
        int32_t cx = GetSystemMetrics(SM_CXICON);
        int32_t cy = GetSystemMetrics(SM_CYICON);
        int32_t sx = GetSystemMetrics(SM_CXSMICON);
        int32_t sy = GetSystemMetrics(SM_CYSMICON);
        icon_big = (HICON)LoadImageW(instance, MAKEINTRESOURCEW(1), IMAGE_ICON, cx, cy, LR_DEFAULTCOLOR);
        icon_small = (HICON)LoadImageW(instance, MAKEINTRESOURCEW(1), IMAGE_ICON, sx, sy, LR_DEFAULTCOLOR);
    }
    if (icon_big == NULL && icon_small == NULL) return 0;
    EnumWindows(icon_on_window, 0);
    return 1;
}

// Whether Windows apps use the light appearance (Settings > Personalization > Colors).
int32_t hades_win_system_light(void) {
    DWORD value = 0u;
    DWORD size = (DWORD)sizeof(value);
    LONG rc = RegGetValueW(HKEY_CURRENT_USER,
                           L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
                           L"AppsUseLightTheme", RRF_RT_REG_DWORD, NULL, &value, &size);
    if (rc != ERROR_SUCCESS) return 0;
    return value != 0u ? 1 : 0;
}
