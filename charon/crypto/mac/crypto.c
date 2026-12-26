// CommonCrypto, libc and the Security framework behind `mac.blood`. Every function answers 0 for done or equal,
// 1 for a signature or a key that is not good, and -1 when the system itself failed. No state is kept.
#include <CommonCrypto/CommonDigest.h>
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <stdint.h>
#include <string.h>

// The Mac always has what this file needs.
int32_t charon_crypto_ready(void) { return 0; }

int32_t charon_crypto_sha256(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    static const uint8_t none = 0;
    if (out_len != CC_SHA256_DIGEST_LENGTH || len > UINT32_MAX) return -1;
    return CC_SHA256(len ? data : &none, (CC_LONG)len, out) ? 0 : -1;
}

int32_t charon_crypto_same(const uint8_t *a, uint64_t a_len, const uint8_t *b, uint64_t b_len) {
    if (a_len != b_len) return 1;
    return a_len == 0 || timingsafe_bcmp(a, b, (size_t)a_len) == 0 ? 0 : 1;
}

// `key` is an RSA public key in PKCS #1 form.
int32_t charon_crypto_rs256(const uint8_t *key, uint64_t key_len, const uint8_t *data, uint64_t len,
                            const uint8_t *signature, uint64_t signature_len) {
    int32_t answer = -1;
    const void *names[] = { kSecAttrKeyType, kSecAttrKeyClass };
    const void *values[] = { kSecAttrKeyTypeRSA, kSecAttrKeyClassPublic };
    if (key_len == 0 || len == 0 || signature_len == 0) return 1;
    if (key_len > INT32_MAX || len > INT32_MAX || signature_len > INT32_MAX) return 1;
    CFDictionaryRef kind = CFDictionaryCreate(NULL, names, values, 2, &kCFTypeDictionaryKeyCallBacks,
                                              &kCFTypeDictionaryValueCallBacks);
    CFDataRef key_data = CFDataCreate(NULL, key, (CFIndex)key_len);
    CFDataRef input = CFDataCreate(NULL, data, (CFIndex)len);
    CFDataRef signed_with = CFDataCreate(NULL, signature, (CFIndex)signature_len);
    if (kind && key_data && input && signed_with) {
        SecKeyRef made = SecKeyCreateWithData(key_data, kind, NULL);
        // A key that Apple cannot read is a bad key, and not a fault of the system.
        answer = 1;
        if (made) {
            if (SecKeyVerifySignature(made, kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256, input, signed_with, NULL)) answer = 0;
            CFRelease(made);
        }
    }
    if (kind) CFRelease(kind);
    if (key_data) CFRelease(key_data);
    if (input) CFRelease(input);
    if (signed_with) CFRelease(signed_with);
    return answer;
}
