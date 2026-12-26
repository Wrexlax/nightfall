#pragma once

// Checks that a streaming host is the PC this headset paired with, the way
// Moonlight does.

#include <cstdint>
#include <string>
#include <vector>

namespace nightfall {

// What a request answers when the host's key is not the one saved at pairing.
extern const char *const HOST_IDENTITY_MISMATCH;

// "sha256//<base64>" for CURLOPT_PINNEDPUBLICKEY, from a PEM certificate.
// Empty when the PEM can't be read.
std::string public_key_pin(const std::string &cert_pem);

// The signature bytes of a PEM certificate (what Sunshine and Moonlight hash
// into the pairing challenge). Empty when the PEM can't be read.
std::vector<uint8_t> certificate_signature(const std::string &cert_pem);

// Whether `signature` is the certificate's key signing SHA-256 over `data`.
bool verify_sha256_signature(const std::string &cert_pem, const std::vector<uint8_t> &data,
        const std::vector<uint8_t> &signature);

} // namespace nightfall
