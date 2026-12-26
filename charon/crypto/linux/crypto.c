// OpenSSL's libcrypto behind `crypto.blood`. The answers are those of `mac/crypto.c`. No state is kept.
#include <openssl/crypto.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/rsa.h>
#include <openssl/x509.h>
#include <limits.h>
#include <stdint.h>

int32_t charon_crypto_sha256(const uint8_t *data, uint64_t len, uint8_t *out, uint64_t out_len) {
    static const uint8_t none = 0;
    if (out_len != 32) return -1;
    return EVP_Digest(len ? data : &none, (size_t)len, out, NULL, EVP_sha256(), NULL) == 1 ? 0 : -1;
}

int32_t charon_crypto_same(const uint8_t *a, uint64_t a_len, const uint8_t *b, uint64_t b_len) {
    if (a_len != b_len) return 1;
    return a_len == 0 || CRYPTO_memcmp(a, b, (size_t)a_len) == 0 ? 0 : 1;
}

// `key` is an RSA public key in PKCS #1 form.
int32_t charon_crypto_rs256(const uint8_t *key, uint64_t key_len, const uint8_t *data, uint64_t len,
                            const uint8_t *signature, uint64_t signature_len) {
    if (key_len == 0 || len == 0 || signature_len == 0) return 1;
    if (key_len > INT_MAX || len > INT_MAX || signature_len > INT_MAX) return 1;
    const uint8_t *at = key;
    int32_t answer = -1;
    EVP_PKEY *made = d2i_PublicKey(EVP_PKEY_RSA, NULL, &at, (long)key_len);
    EVP_MD_CTX *check = EVP_MD_CTX_new();
    EVP_PKEY_CTX *way = NULL;
    if (!made) answer = 1;
    else if (check && EVP_DigestVerifyInit(check, &way, EVP_sha256(), NULL, made) == 1 &&
             EVP_PKEY_CTX_set_rsa_padding(way, RSA_PKCS1_PADDING) > 0)
        answer = EVP_DigestVerify(check, signature, (size_t)signature_len, data, (size_t)len) == 1 ? 0 : 1;
    EVP_MD_CTX_free(check);
    EVP_PKEY_free(made);
    ERR_clear_error();
    return answer;
}
