/*
 * The native scrypt the ArkTS side calls: one function, and the header the module's C++ glue uses.
 */
#ifndef AEGIS_SCRYPT_H
#define AEGIS_SCRYPT_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * scrypt(password, salt, n, r, p, dkLen), as RFC 7914 defines it. `n` must be a power of two above 1.
 * Writes `outlen` bytes to `out`. Returns 0, or -1 on bad parameters or out of memory.
 */
int scrypt_kdf(const uint8_t *passwd, size_t passwdlen, const uint8_t *salt, size_t saltlen,
               uint64_t n, uint32_t r, uint32_t p, uint8_t *out, size_t outlen);

#ifdef __cplusplus
}
#endif

#endif /* AEGIS_SCRYPT_H */
