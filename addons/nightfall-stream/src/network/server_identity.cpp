#include "server_identity.h"

#include <openssl/bio.h>
#include <openssl/evp.h>
#include <openssl/pem.h>
#include <openssl/sha.h>
#include <openssl/x509.h>

namespace nightfall {

const char *const HOST_IDENTITY_MISMATCH =
        "This PC's identity doesn't match the one saved when it was paired";

namespace {
struct Cert {
    X509 *x = nullptr;
    explicit Cert(const std::string &pem) {
        BIO *bio = BIO_new_mem_buf(pem.data(), static_cast<int>(pem.size()));
        if (bio) {
            x = PEM_read_bio_X509(bio, nullptr, nullptr, nullptr);
            BIO_free(bio);
        }
    }
    ~Cert() { X509_free(x); }
};
} // namespace

std::string public_key_pin(const std::string &cert_pem) {
    Cert cert(cert_pem);
    if (!cert.x) return "";
    unsigned char *der = nullptr;
    int len = i2d_X509_PUBKEY(X509_get_X509_PUBKEY(cert.x), &der);
    if (len <= 0) return "";
    unsigned char digest[SHA256_DIGEST_LENGTH];
    SHA256(der, static_cast<size_t>(len), digest);
    OPENSSL_free(der);
    unsigned char b64[4 * ((SHA256_DIGEST_LENGTH + 2) / 3) + 1];
    int n = EVP_EncodeBlock(b64, digest, SHA256_DIGEST_LENGTH);
    return "sha256//" + std::string(reinterpret_cast<char *>(b64), static_cast<size_t>(n));
}

std::vector<uint8_t> certificate_signature(const std::string &cert_pem) {
    Cert cert(cert_pem);
    if (!cert.x) return {};
    const ASN1_BIT_STRING *sig = nullptr;
    X509_get0_signature(&sig, nullptr, cert.x);
    if (!sig) return {};
    const unsigned char *p = ASN1_STRING_get0_data(sig);
    return std::vector<uint8_t>(p, p + ASN1_STRING_length(sig));
}

bool verify_sha256_signature(const std::string &cert_pem, const std::vector<uint8_t> &data,
        const std::vector<uint8_t> &signature) {
    Cert cert(cert_pem);
    if (!cert.x || signature.empty()) return false;
    EVP_PKEY *key = X509_get_pubkey(cert.x);
    if (!key) return false;
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    bool ok = ctx && EVP_DigestVerifyInit(ctx, nullptr, EVP_sha256(), nullptr, key) == 1 &&
            EVP_DigestVerify(ctx, signature.data(), signature.size(), data.data(), data.size()) == 1;
    EVP_MD_CTX_free(ctx);
    EVP_PKEY_free(key);
    return ok;
}

} // namespace nightfall
