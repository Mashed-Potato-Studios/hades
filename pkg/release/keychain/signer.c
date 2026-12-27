// The one key that signs what is new, in the person's login Keychain. It is made there, cannot be taken out, and
// every signature is made by macOS. Every function answers how many bytes it wrote, or a negative number:
// -1 when the system failed, -2 when there is no key, -3 when there already is one.
#include <stdint.h>
#include <string.h>

#ifdef __APPLE__
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>

#define LABEL CFSTR("Hades update key")

static SecKeyRef find_key(int32_t *answer) {
    const void *names[] = { kSecClass, kSecAttrKeyClass, kSecAttrLabel, kSecReturnRef, kSecMatchLimit };
    const void *values[] = { kSecClassKey, kSecAttrKeyClassPrivate, LABEL, kCFBooleanTrue, kSecMatchLimitOne };
    CFDictionaryRef query = CFDictionaryCreate(NULL, names, values, 5, &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks);
    CFTypeRef found = NULL;
    *answer = -1;
    if (!query) return NULL;
    OSStatus status = SecItemCopyMatching(query, &found);
    CFRelease(query);
    if (status == errSecItemNotFound) *answer = -2;
    if (status != errSecSuccess) return NULL;
    return (SecKeyRef)found;
}

static int32_t give(CFDataRef data, uint8_t *out, uint64_t out_len) {
    int32_t answer = -1;
    if (!data) return answer;
    CFIndex len = CFDataGetLength(data);
    if (len > 0 && (uint64_t)len <= out_len) {
        memcpy(out, CFDataGetBytePtr(data), (size_t)len);
        answer = (int32_t)len;
    }
    CFRelease(data);
    return answer;
}

int32_t hades_signer_make(void) {
    int32_t answer;
    SecKeyRef there = find_key(&answer);
    if (there) { CFRelease(there); return -3; }
    if (answer != -2) return -1;
    int bits = 3072;
    CFNumberRef size = CFNumberCreate(NULL, kCFNumberIntType, &bits);
    const void *names[] = { kSecAttrKeyType, kSecAttrKeySizeInBits, kSecAttrLabel, kSecAttrIsPermanent, kSecAttrIsExtractable };
    const void *values[] = { kSecAttrKeyTypeRSA, size, LABEL, kCFBooleanTrue, kCFBooleanFalse };
    CFDictionaryRef how = CFDictionaryCreate(NULL, names, values, 5, &kCFTypeDictionaryKeyCallBacks,
                                             &kCFTypeDictionaryValueCallBacks);
    SecKeyRef made = how ? SecKeyCreateRandomKey(how, NULL) : NULL;
    if (how) CFRelease(how);
    if (size) CFRelease(size);
    if (!made) return -1;
    CFRelease(made);
    return 0;
}

// The public half as PKCS #1 writes it.
int32_t hades_signer_public(uint8_t *out, uint64_t out_len) {
    int32_t answer;
    SecKeyRef key = find_key(&answer);
    if (!key) return answer;
    SecKeyRef half = SecKeyCopyPublicKey(key);
    CFRelease(key);
    if (!half) return -1;
    CFDataRef data = SecKeyCopyExternalRepresentation(half, NULL);
    CFRelease(half);
    return give(data, out, out_len);
}

int32_t hades_signer_sign(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    int32_t answer;
    if (len == 0 || len > INT32_MAX) return -1;
    SecKeyRef key = find_key(&answer);
    if (!key) return answer;
    CFDataRef input = CFDataCreate(NULL, data, (CFIndex)len);
    CFDataRef made = input ? SecKeyCreateSignature(key, kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256, input, NULL) : NULL;
    if (input) CFRelease(input);
    CFRelease(key);
    return give(made, out, out_len);
}
#else
// Only a Mac signs with the Keychain.
int32_t hades_signer_make(void) { return -1; }
int32_t hades_signer_public(uint8_t *out, uint64_t out_len) { (void)out; (void)out_len; return -2; }
int32_t hades_signer_sign(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    (void)data; (void)len; (void)out; (void)out_len;
    return -2;
}
#endif
