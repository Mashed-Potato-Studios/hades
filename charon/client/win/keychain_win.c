// Windows Credential Manager (Advapi32) behind `win_cred.blood`. Each part is one generic
// credential whose target name encodes the service, account and part number.
#include <windows.h>
#include <wincred.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Some Windows SDK wide-character helpers reference this run-time flag; Clang does not emit
// the header's alternatename pragma, so provide it as a selectable symbol here too.
__declspec(selectany) int _Avx2WmemEnabled = 0;

#define CRED_OK 0
#define CRED_ERR_NOT_FOUND (-1)
#define CRED_ERR_ACCESS_DENIED (-2)
#define CRED_ERR_INVALID_KEY (-3)
#define CRED_ERR_INVALID_SECRET (-4)
#define CRED_ERR_FAILED (-6)

// Windows generic credentials hold at most 2,560 bytes; the Blood layer sends smaller pieces.
#define WIN_CRED_BLOB_MAX 2560u

static int32_t map_error(DWORD error) {
    if (error == ERROR_NOT_FOUND) return CRED_ERR_NOT_FOUND;
    if (error == ERROR_ACCESS_DENIED) return CRED_ERR_ACCESS_DENIED;
    if (error == ERROR_INVALID_PARAMETER) return CRED_ERR_INVALID_KEY;
    return CRED_ERR_FAILED;
}

static void zero_bytes(void *p, size_t n) {
    volatile uint8_t *v = (volatile uint8_t *)p;
    while (n-- > 0u) *v++ = 0u;
}

// `charon:<hex service>:<hex account>:<decimal part>`, so separators and case cannot collide.
static wchar_t *target_for(const uint8_t *svc, uint64_t svc_len, const uint8_t *acct, uint64_t acct_len, uint64_t part) {
    static const wchar_t hex[] = L"0123456789ABCDEF";
    if (svc == NULL || acct == NULL || svc_len == 0u || acct_len == 0u) return NULL;
    if (svc_len > 256u || acct_len > 256u) return NULL;
    uint64_t n = 7u + svc_len * 2u + 1u + acct_len * 2u + 1u + 20u;
    wchar_t *out = (wchar_t *)calloc((size_t)n + 1u, sizeof(wchar_t));
    if (out == NULL) return NULL;
    size_t at = 0u;
    const wchar_t prefix[] = L"charon:";
    for (size_t i = 0u; i < 7u; i++) out[at++] = prefix[i];
    for (uint64_t i = 0u; i < svc_len; i++) {
        out[at++] = hex[(svc[i] >> 4) & 0x0fu];
        out[at++] = hex[svc[i] & 0x0fu];
    }
    out[at++] = L':';
    for (uint64_t i = 0u; i < acct_len; i++) {
        out[at++] = hex[(acct[i] >> 4) & 0x0fu];
        out[at++] = hex[acct[i] & 0x0fu];
    }
    out[at++] = L':';
    wchar_t digits[21];
    size_t used = 0u;
    uint64_t value = part;
    do {
        digits[used++] = (wchar_t)(L'0' + (value % 10u));
        value /= 10u;
    } while (value > 0u);
    while (used > 0u) out[at++] = digits[--used];
    out[at] = L'\0';
    return out;
}

int32_t charon_win_cred_get(
    const uint8_t *svc, uint64_t svc_len,
    const uint8_t *acct, uint64_t acct_len,
    uint64_t part,
    uint8_t *out, uint64_t out_cap,
    uint64_t *out_len
) {
    if (out_len == NULL) return CRED_ERR_FAILED;
    *out_len = 0u;
    if (out == NULL || out_cap == 0u) return CRED_ERR_INVALID_SECRET;
    wchar_t *target = target_for(svc, svc_len, acct, acct_len, part);
    if (target == NULL) return CRED_ERR_INVALID_KEY;
    PCREDENTIALW cred = NULL;
    if (!CredReadW(target, CRED_TYPE_GENERIC, 0, &cred)) {
        DWORD error = GetLastError();
        free(target);
        return map_error(error);
    }
    int32_t answer = CRED_OK;
    if (cred == NULL || cred->CredentialBlob == NULL || cred->CredentialBlobSize == 0u) {
        answer = CRED_ERR_NOT_FOUND;
    } else if ((uint64_t)cred->CredentialBlobSize > out_cap) {
        answer = CRED_ERR_FAILED;
    } else {
        memcpy(out, cred->CredentialBlob, cred->CredentialBlobSize);
        *out_len = (uint64_t)cred->CredentialBlobSize;
    }
    if (cred != NULL) CredFree(cred);
    free(target);
    return answer;
}

int32_t charon_win_cred_set(
    const uint8_t *svc, uint64_t svc_len,
    const uint8_t *acct, uint64_t acct_len,
    uint64_t part,
    const uint8_t *secret, uint64_t secret_len
) {
    if (secret == NULL || secret_len == 0u) return CRED_ERR_INVALID_SECRET;
    if (secret_len > WIN_CRED_BLOB_MAX) return CRED_ERR_INVALID_SECRET;
    wchar_t *target = target_for(svc, svc_len, acct, acct_len, part);
    if (target == NULL) return CRED_ERR_INVALID_KEY;
    CREDENTIALW cred;
    memset(&cred, 0, sizeof(cred));
    cred.Type = CRED_TYPE_GENERIC;
    cred.TargetName = target;
    cred.CredentialBlobSize = (DWORD)secret_len;
    cred.CredentialBlob = (LPBYTE)secret;
    cred.Persist = CRED_PERSIST_LOCAL_MACHINE;
    BOOL ok = CredWriteW(&cred, 0);
    DWORD error = ok ? 0u : GetLastError();
    if (!ok && error == ERROR_ALREADY_EXISTS) {
        (void)CredDeleteW(target, CRED_TYPE_GENERIC, 0);
        ok = CredWriteW(&cred, 0);
        error = ok ? 0u : GetLastError();
    }
    free(target);
    return ok ? CRED_OK : map_error(error);
}

int32_t charon_win_cred_delete(
    const uint8_t *svc, uint64_t svc_len,
    const uint8_t *acct, uint64_t acct_len,
    uint64_t part
) {
    wchar_t *target = target_for(svc, svc_len, acct, acct_len, part);
    if (target == NULL) return CRED_ERR_INVALID_KEY;
    BOOL ok = CredDeleteW(target, CRED_TYPE_GENERIC, 0);
    DWORD error = ok ? 0u : GetLastError();
    free(target);
    return ok ? CRED_OK : map_error(error);
}
