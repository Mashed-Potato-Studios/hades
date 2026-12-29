// Opens a web address in the person's real browser through ShellExecuteW. Called from worker
// threads, so each call enters COM for itself and leaves it as it found it.
#include <windows.h>
#include <objbase.h>
#include <shellapi.h>
#include <stdint.h>
#include <stdlib.h>

int32_t charon_win_open_url(const uint8_t *url, uint64_t url_len) {
    if (url == NULL || url_len == 0u || url_len > 65536u) return -1;
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)url, (int)url_len, NULL, 0);
    if (count <= 0) return -1;
    wchar_t *wide = (wchar_t *)malloc(((size_t)count + 1u) * sizeof(wchar_t));
    if (wide == NULL) return -1;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)url, (int)url_len, wide, count) != count) {
        free(wide);
        return -1;
    }
    wide[count] = L'\0';
    HRESULT entered = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
    HINSTANCE result = ShellExecuteW(NULL, L"open", wide, NULL, NULL, SW_SHOWNORMAL);
    if (SUCCEEDED(entered)) CoUninitialize();
    free(wide);
    return ((INT_PTR)result > 32) ? 0 : -1;
}
