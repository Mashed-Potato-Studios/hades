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
