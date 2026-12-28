// Windows CNG (bcrypt.dll) behind `crypto.blood`. Every function answers 0 for done or equal,
// 1 for a signature or a key that is not good, and -1 when the system itself failed.
#include <windows.h>
#include <bcrypt.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// CNG is part of Windows 7 and newer. Check that both providers this file uses can be opened.
int32_t charon_crypto_ready(void) {
    BCRYPT_ALG_HANDLE hash = NULL;
    BCRYPT_ALG_HANDLE rsa = NULL;
    int32_t answer = -1;
    if (BCryptOpenAlgorithmProvider(&hash, BCRYPT_SHA256_ALGORITHM, NULL, 0) >= 0) {
        if (BCryptOpenAlgorithmProvider(&rsa, BCRYPT_RSA_ALGORITHM, NULL, 0) >= 0) {
            answer = 0;
            BCryptCloseAlgorithmProvider(rsa, 0);
        }
        BCryptCloseAlgorithmProvider(hash, 0);
    }
    return answer;
}

static int32_t win_sha256(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    static const uint8_t none = 0;
    if (out_len != 32u) return -1;
    BCRYPT_ALG_HANDLE hash = NULL;
    BCRYPT_HASH_HANDLE state = NULL;
    int32_t answer = -1;
    if (BCryptOpenAlgorithmProvider(&hash, BCRYPT_SHA256_ALGORITHM, NULL, 0) < 0) return -1;
    if (BCryptCreateHash(hash, &state, NULL, 0, NULL, 0, 0) >= 0) {
        int32_t good = 0;
        uint64_t at = 0;
        while (at < len) {
            uint64_t left = len - at;
            ULONG take = left > 0xffffffffu ? 0xffffffffu : (ULONG)left;
            if (BCryptHashData(state, (PUCHAR)(data + at), take, 0) < 0) {
                good = 1;
                break;
            }
            at += take;
        }
        if (good == 0 && len == 0u && BCryptHashData(state, (PUCHAR)&none, 0, 0) < 0) good = 1;
        if (good == 0 && BCryptFinishHash(state, out, 32, 0) < 0) good = 1;
        if (good == 0) answer = 0;
        BCryptDestroyHash(state);
    }
    BCryptCloseAlgorithmProvider(hash, 0);
    return answer;
}

int32_t charon_crypto_sha256(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    return win_sha256(data, len, out, out_len);
}

int32_t charon_crypto_same(const uint8_t *a, uint64_t a_len, const uint8_t *b, uint64_t b_len) {
    if (a_len != b_len) return 1;
    if (a_len == 0) return 0;
    if (charon_crypto_ready() != 0) return -1;
    volatile uint8_t diff = 0;
    for (uint64_t i = 0; i < a_len; i++) diff |= (uint8_t)(a[i] ^ b[i]);
    return diff == 0 ? 0 : 1;
}

static int32_t der_len(const uint8_t **at, const uint8_t *end, uint64_t *out) {
    if (*at >= end) return 0;
    uint8_t first = *(*at)++;
    if (first < 0x80u) {
        *out = first;
        return 1;
    }
    uint64_t n = first & 0x7fu;
    if (n == 0u || n > 4u || (uint64_t)(end - *at) < n) return 0;
    uint64_t value = 0;
    for (uint64_t i = 0; i < n; i++) value = (value << 8) | *(*at)++;
    *out = value;
    return 1;
}

// `.blood` gives the PKCS #1 RSAPublicKey: SEQUENCE { modulus INTEGER, publicExponent INTEGER }.
static int32_t import_public_key(BCRYPT_ALG_HANDLE rsa, const uint8_t *key, uint64_t key_len, BCRYPT_KEY_HANDLE *made) {
    if (key == NULL || key_len == 0u || key_len > INT32_MAX) return 1;
    const uint8_t *at = key;
    const uint8_t *end = key + key_len;
    uint64_t seq_len = 0;
    if (at >= end || *at++ != 0x30u || !der_len(&at, end, &seq_len) || seq_len != (uint64_t)(end - at)) return 1;
    if (at >= end || *at++ != 0x02u) return 1;
    uint64_t mod_len = 0;
    if (!der_len(&at, end, &mod_len) || mod_len == 0u || mod_len > (uint64_t)(end - at)) return 1;
    const uint8_t *mod = at;
    at += mod_len;
    uint64_t exp_len = 0;
    if (at >= end || *at++ != 0x02u || !der_len(&at, end, &exp_len) || exp_len == 0u || exp_len > (uint64_t)(end - at)) return 1;
    const uint8_t *exp = at;
    at += exp_len;
    if (at != end) return 1;
    while (mod_len > 1u && mod[0] == 0u) {
        mod++;
        mod_len--;
    }
    while (exp_len > 1u && exp[0] == 0u) {
        exp++;
        exp_len--;
    }
    if (mod_len == 0u || mod_len > 1024u || exp_len == 0u || exp_len > 8u) return 1;
    size_t blob_len = sizeof(BCRYPT_RSAKEY_BLOB) + (size_t)exp_len + (size_t)mod_len;
    uint8_t *blob = (uint8_t *)malloc(blob_len);
    if (blob == NULL) return -1;
    BCRYPT_RSAKEY_BLOB header;
    header.Magic = BCRYPT_RSAPUBLIC_MAGIC;
    header.BitLength = (ULONG)(mod_len * 8u);
    header.cbPublicExp = (ULONG)exp_len;
    header.cbModulus = (ULONG)mod_len;
    header.cbPrime1 = 0u;
    header.cbPrime2 = 0u;
    memcpy(blob, &header, sizeof(header));
    memcpy(blob + sizeof(header), exp, (size_t)exp_len);
    memcpy(blob + sizeof(header) + exp_len, mod, (size_t)mod_len);
    NTSTATUS status = BCryptImportKeyPair(rsa, NULL, BCRYPT_RSAPUBLIC_BLOB, made, blob, (ULONG)blob_len, 0);
    free(blob);
    return status >= 0 ? 0 : 1;
}

// `key` is an RSA public key in PKCS #1 form.
int32_t charon_crypto_rs256(const uint8_t *key, uint64_t key_len, const uint8_t *data, uint64_t len,
                            const uint8_t *signature, uint64_t signature_len) {
    if (key_len == 0u || len == 0u || signature_len == 0u) return 1;
    if (key_len > INT32_MAX || len > INT32_MAX || signature_len > INT32_MAX) return 1;
    BCRYPT_ALG_HANDLE rsa = NULL;
    BCRYPT_KEY_HANDLE public_key = NULL;
    int32_t answer = 1;
    if (BCryptOpenAlgorithmProvider(&rsa, BCRYPT_RSA_ALGORITHM, NULL, 0) < 0) return -1;
    if (import_public_key(rsa, key, key_len, &public_key) == 0) {
        uint8_t digest[32];
        if (win_sha256(data, len, digest, 32u) != 0) {
            answer = -1;
        } else {
            BCRYPT_PKCS1_PADDING_INFO padding;
            padding.pszAlgId = BCRYPT_SHA256_ALGORITHM;
            NTSTATUS status = BCryptVerifySignature(public_key, &padding, digest, 32u,
                                                    (PUCHAR)signature, (ULONG)signature_len, BCRYPT_PAD_PKCS1);
            answer = status >= 0 ? 0 : 1;
        }
        BCryptDestroyKey(public_key);
    }
    BCryptCloseAlgorithmProvider(rsa, 0);
    return answer;
}
