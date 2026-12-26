// OpenSSL's libcrypto behind `crypto.blood`. The answers are those of `mac/crypto.c`.
//
// Some systems have version 4 of the library, others only version 3, and a program that is linked with one does
// not start with the other. So it is looked for when it is first needed. What is used here is the same in both.
// Without a library every answer is -1, never "good".
#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <openssl/crypto.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/rsa.h>
#include <openssl/x509.h>
#include <pthread.h>
#include <stdint.h>

#define USED(X)                                                                                                    \
    X(CRYPTO_memcmp) X(ERR_clear_error) X(EVP_Digest) X(EVP_DigestVerify) X(EVP_DigestVerifyInit)                  \
    X(EVP_MD_CTX_free) X(EVP_MD_CTX_new) X(EVP_PKEY_CTX_set_rsa_padding) X(EVP_PKEY_free) X(EVP_sha256)            \
    X(d2i_PublicKey)

#undef EVP_PKEY_CTX_set_rsa_padding
#define FIELD(name) __typeof__(&name) name;
static struct { USED(FIELD) } ssl;
static int found = 0;
static pthread_once_t once = PTHREAD_ONCE_INIT;

static int take_all(void *library) {
#define TAKE(name) if (!(*(void **)&ssl.name = dlsym(library, #name))) return 0;
    USED(TAKE)
    return 1;
}

static void look(void) {
    static const char *const names[] = {"libcrypto.so.4", "libcrypto.so.3"};
    for (unsigned i = 0; i < sizeof names / sizeof *names && !found; i++) {
        void *library = dlopen(names[i], RTLD_NOW | RTLD_LOCAL);
        if (!library) continue;
        found = take_all(library);
        if (!found) dlclose(library);
    }
}

// Whether the system has a library this program can use: 0 for yes, -1 for no.
int32_t charon_crypto_ready(void) {
    return pthread_once(&once, look) == 0 && found ? 0 : -1;
}

int32_t charon_crypto_sha256(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    static const uint8_t none = 0;
    if (out_len != 32 || charon_crypto_ready() != 0) return -1;
    return ssl.EVP_Digest(len ? data : &none, (size_t)len, out, NULL, ssl.EVP_sha256(), NULL) == 1 ? 0 : -1;
}

int32_t charon_crypto_same(const uint8_t *a, uint64_t a_len, const uint8_t *b, uint64_t b_len) {
    if (a_len != b_len) return 1;
    if (a_len == 0) return 0;
    if (charon_crypto_ready() != 0) return -1;
    return ssl.CRYPTO_memcmp(a, b, (size_t)a_len) == 0 ? 0 : 1;
}

// `key` is an RSA public key in PKCS #1 form.
int32_t charon_crypto_rs256(const uint8_t *key, uint64_t key_len, const uint8_t *data, uint64_t len,
                            const uint8_t *signature, uint64_t signature_len) {
    if (key_len == 0 || len == 0 || signature_len == 0) return 1;
    if (key_len > INT_MAX || len > INT_MAX || signature_len > INT_MAX) return 1;
    if (charon_crypto_ready() != 0) return -1;
    const uint8_t *at = key;
    int32_t answer = -1;
    EVP_PKEY *made = ssl.d2i_PublicKey(EVP_PKEY_RSA, NULL, &at, (long)key_len);
    EVP_MD_CTX *check = ssl.EVP_MD_CTX_new();
    EVP_PKEY_CTX *way = NULL;
    if (!made) answer = 1;
    else if (check && ssl.EVP_DigestVerifyInit(check, &way, ssl.EVP_sha256(), NULL, made) == 1 &&
             ssl.EVP_PKEY_CTX_set_rsa_padding(way, RSA_PKCS1_PADDING) > 0)
        answer = ssl.EVP_DigestVerify(check, signature, (size_t)signature_len, data, (size_t)len) == 1 ? 0 : 1;
    ssl.EVP_MD_CTX_free(check);
    ssl.EVP_PKEY_free(made);
    ssl.ERR_clear_error();
    return answer;
}
