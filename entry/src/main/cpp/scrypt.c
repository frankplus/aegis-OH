/*
 * scrypt (RFC 7914) for the Aegis port: PBKDF2-HMAC-SHA256, Salsa20/8, BlockMix and ROMix.
 *
 * cryptoFramework has no scrypt and the ArkTS port of the same algorithm is about 100x slower than a
 * native build on the device (an unlock at Aegis' parameters took ~8.8 s), so the key derivation is a
 * native library the ArkTS side calls through NAPI. The algorithm follows the RFC and the reference
 * implementation; the RFC vectors are checked by the module's unit tests.
 */

#include "scrypt.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* ---- SHA-256 (FIPS 180-4) ------------------------------------------------------------------ */

static const uint32_t SHA256_K[64] = {
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
};

static uint32_t rotr32(uint32_t x, int n) {
  return (x >> n) | (x << (32 - n));
}

static void sha256_block(uint32_t h[8], const uint8_t *p) {
  uint32_t w[64];
  for (int i = 0; i < 16; i++) {
    w[i] = ((uint32_t) p[i * 4] << 24) | ((uint32_t) p[i * 4 + 1] << 16) |
           ((uint32_t) p[i * 4 + 2] << 8) | (uint32_t) p[i * 4 + 3];
  }
  for (int i = 16; i < 64; i++) {
    uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
    uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
    w[i] = w[i - 16] + s0 + w[i - 7] + s1;
  }
  uint32_t a = h[0];
  uint32_t b = h[1];
  uint32_t c = h[2];
  uint32_t d = h[3];
  uint32_t e = h[4];
  uint32_t f = h[5];
  uint32_t g = h[6];
  uint32_t hh = h[7];
  for (int i = 0; i < 64; i++) {
    uint32_t s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
    uint32_t ch = (e & f) ^ ((~e) & g);
    uint32_t t1 = hh + s1 + ch + SHA256_K[i] + w[i];
    uint32_t s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
    uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
    uint32_t t2 = s0 + maj;
    hh = g;
    g = f;
    f = e;
    e = d + t1;
    d = c;
    c = b;
    b = a;
    a = t1 + t2;
  }
  h[0] += a;
  h[1] += b;
  h[2] += c;
  h[3] += d;
  h[4] += e;
  h[5] += f;
  h[6] += g;
  h[7] += hh;
}

typedef struct {
  uint32_t h[8];
  uint8_t buf[64];
  size_t used;
  uint64_t bits;
} Sha256;

static void sha256_init(Sha256 *s) {
  s->h[0] = 0x6a09e667;
  s->h[1] = 0xbb67ae85;
  s->h[2] = 0x3c6ef372;
  s->h[3] = 0xa54ff53a;
  s->h[4] = 0x510e527f;
  s->h[5] = 0x9b05688c;
  s->h[6] = 0x1f83d9ab;
  s->h[7] = 0x5be0cd19;
  s->used = 0;
  s->bits = 0;
}

static void sha256_update(Sha256 *s, const uint8_t *data, size_t len) {
  s->bits += (uint64_t) len * 8;
  while (len > 0) {
    size_t room = 64 - s->used;
    size_t take = len < room ? len : room;
    memcpy(s->buf + s->used, data, take);
    s->used += take;
    data += take;
    len -= take;
    if (s->used == 64) {
      sha256_block(s->h, s->buf);
      s->used = 0;
    }
  }
}

static void sha256_final(Sha256 *s, uint8_t out[32]) {
  uint64_t bits = s->bits;
  s->buf[s->used++] = 0x80;
  if (s->used > 56) {
    memset(s->buf + s->used, 0, 64 - s->used);
    sha256_block(s->h, s->buf);
    s->used = 0;
  }
  memset(s->buf + s->used, 0, 56 - s->used);
  for (int i = 0; i < 8; i++) {
    s->buf[56 + i] = (uint8_t) (bits >> (56 - i * 8));
  }
  sha256_block(s->h, s->buf);
  for (int i = 0; i < 8; i++) {
    out[i * 4] = (uint8_t) (s->h[i] >> 24);
    out[i * 4 + 1] = (uint8_t) (s->h[i] >> 16);
    out[i * 4 + 2] = (uint8_t) (s->h[i] >> 8);
    out[i * 4 + 3] = (uint8_t) s->h[i];
  }
}

static void sha256_simple(const uint8_t *data, size_t len, uint8_t out[32]) {
  Sha256 s;
  sha256_init(&s);
  sha256_update(&s, data, len);
  sha256_final(&s, out);
}

static void hmac_sha256(const uint8_t *key, size_t keylen, const uint8_t *m1, size_t l1,
                        const uint8_t *m2, size_t l2, uint8_t out[32]) {
  uint8_t k[64];
  uint8_t ipad[64];
  uint8_t opad[64];
  memset(k, 0, sizeof(k));
  if (keylen > 64) {
    sha256_simple(key, keylen, k);
  } else {
    memcpy(k, key, keylen);
  }
  for (int i = 0; i < 64; i++) {
    ipad[i] = (uint8_t) (k[i] ^ 0x36);
    opad[i] = (uint8_t) (k[i] ^ 0x5c);
  }
  uint8_t inner[32];
  Sha256 s;
  sha256_init(&s);
  sha256_update(&s, ipad, 64);
  sha256_update(&s, m1, l1);
  sha256_update(&s, m2, l2);
  sha256_final(&s, inner);
  sha256_init(&s);
  sha256_update(&s, opad, 64);
  sha256_update(&s, inner, 32);
  sha256_final(&s, out);
}

/* PBKDF2-HMAC-SHA256 (RFC 2898) with c = 1, which is all scrypt asks for. */
static void pbkdf2_sha256_one(const uint8_t *passwd, size_t passwdlen, const uint8_t *salt, size_t saltlen,
                              uint8_t *out, size_t outlen) {
  uint8_t counter[4];
  uint32_t c = 1;
  size_t done = 0;
  while (done < outlen) {
    counter[0] = (uint8_t) (c >> 24);
    counter[1] = (uint8_t) (c >> 16);
    counter[2] = (uint8_t) (c >> 8);
    counter[3] = (uint8_t) c;
    uint8_t u[32];
    hmac_sha256(passwd, passwdlen, salt, saltlen, counter, 4, u);
    size_t take = outlen - done < 32 ? outlen - done : 32;
    memcpy(out + done, u, take);
    done += take;
    c++;
  }
}

/* ---- Salsa20/8, BlockMix, ROMix ------------------------------------------------------------ */

#define ROTL(a, b) (((a) << (b)) | ((a) >> (32 - (b))))

static void salsa20_8(uint32_t b[16]) {
  uint32_t x[16];
  memcpy(x, b, 64);
  for (int i = 0; i < 8; i += 2) {
    x[4] ^= ROTL(x[0] + x[12], 7);
    x[8] ^= ROTL(x[4] + x[0], 9);
    x[12] ^= ROTL(x[8] + x[4], 13);
    x[0] ^= ROTL(x[12] + x[8], 18);
    x[9] ^= ROTL(x[5] + x[1], 7);
    x[13] ^= ROTL(x[9] + x[5], 9);
    x[1] ^= ROTL(x[13] + x[9], 13);
    x[5] ^= ROTL(x[1] + x[13], 18);
    x[14] ^= ROTL(x[10] + x[6], 7);
    x[2] ^= ROTL(x[14] + x[10], 9);
    x[6] ^= ROTL(x[2] + x[14], 13);
    x[10] ^= ROTL(x[6] + x[2], 18);
    x[3] ^= ROTL(x[15] + x[11], 7);
    x[7] ^= ROTL(x[3] + x[15], 9);
    x[11] ^= ROTL(x[7] + x[3], 13);
    x[15] ^= ROTL(x[11] + x[7], 18);
    x[1] ^= ROTL(x[0] + x[3], 7);
    x[2] ^= ROTL(x[1] + x[0], 9);
    x[3] ^= ROTL(x[2] + x[1], 13);
    x[0] ^= ROTL(x[3] + x[2], 18);
    x[6] ^= ROTL(x[5] + x[4], 7);
    x[7] ^= ROTL(x[6] + x[5], 9);
    x[4] ^= ROTL(x[7] + x[6], 13);
    x[5] ^= ROTL(x[4] + x[7], 18);
    x[11] ^= ROTL(x[10] + x[9], 7);
    x[8] ^= ROTL(x[11] + x[10], 9);
    x[9] ^= ROTL(x[8] + x[11], 13);
    x[10] ^= ROTL(x[9] + x[8], 18);
    x[12] ^= ROTL(x[15] + x[14], 7);
    x[13] ^= ROTL(x[12] + x[15], 9);
    x[14] ^= ROTL(x[13] + x[12], 13);
    x[15] ^= ROTL(x[14] + x[13], 18);
  }
  for (int i = 0; i < 16; i++) {
    b[i] += x[i];
  }
}

/* BlockMix (RFC 7914, 4): X = B[2r-1]; for i: X = Salsa20/8(X xor B[i]); Y[i] = X; output Y even then odd. */
static void blockmix(const uint32_t *in, uint32_t *out, uint32_t *x, uint32_t r) {
  memcpy(x, in + (2 * r - 1) * 16, 64);
  for (uint32_t i = 0; i < 2 * r; i++) {
    const uint32_t *bi = in + i * 16;
    for (int k = 0; k < 16; k++) {
      x[k] ^= bi[k];
    }
    salsa20_8(x);
    uint32_t slot = (i % 2 == 0) ? (i / 2) : (r + i / 2);
    memcpy(out + slot * 16, x, 64);
  }
}

/* ROMix (RFC 7914, 5) over one 128r-byte block. */
static void romix(uint8_t *block, uint32_t r, uint64_t n, uint32_t *x, uint32_t *v, uint32_t *scratch) {
  const size_t block_bytes = (size_t) 128 * r;
  const size_t words = (size_t) 32 * r;
  uint32_t salsa[16];
  uint32_t *b = (uint32_t *) (void *) block;
  memcpy(x, b, block_bytes);
  for (uint64_t i = 0; i < n; i++) {
    memcpy(v + (size_t) i * words, x, block_bytes);
    blockmix(x, scratch, salsa, r);
    memcpy(x, scratch, block_bytes);
  }
  for (uint64_t i = 0; i < n; i++) {
    uint64_t j = (uint64_t) x[(2 * r - 1) * 16] & (n - 1);
    const uint32_t *vj = v + (size_t) j * words;
    for (size_t k = 0; k < words; k++) {
      x[k] ^= vj[k];
    }
    blockmix(x, scratch, salsa, r);
    memcpy(x, scratch, block_bytes);
  }
  memcpy(b, x, block_bytes);
}

int scrypt_kdf(const uint8_t *passwd, size_t passwdlen, const uint8_t *salt, size_t saltlen,
               uint64_t n, uint32_t r, uint32_t p, uint8_t *out, size_t outlen) {
  if (n < 2 || (n & (n - 1)) != 0 || r == 0 || p == 0 || outlen == 0) {
    return -1;
  }
  const size_t block_bytes = (size_t) 128 * r;
  const size_t words = (size_t) 32 * r;
  /* The 128r-byte scratch used by one ROMix plus the x and v working sets. */
  uint32_t *x = (uint32_t *) malloc(block_bytes);
  uint32_t *scratch = (uint32_t *) malloc(block_bytes);
  uint32_t *v = (uint32_t *) malloc((size_t) n * block_bytes);
  if (x == NULL || scratch == NULL || v == NULL) {
    free(x);
    free(scratch);
    free(v);
    return -1;
  }
  uint8_t *b = (uint8_t *) malloc((size_t) p * block_bytes);
  if (b == NULL) {
    free(x);
    free(scratch);
    free(v);
    return -1;
  }
  pbkdf2_sha256_one(passwd, passwdlen, salt, saltlen, b, (size_t) p * block_bytes);
  for (uint32_t i = 0; i < p; i++) {
    romix(b + (size_t) i * block_bytes, r, n, x, v, scratch);
  }
  pbkdf2_sha256_one(passwd, passwdlen, b, (size_t) p * block_bytes, out, outlen);
  memset(b, 0, (size_t) p * block_bytes);
  memset(v, 0, (size_t) n * block_bytes);
  memset(x, 0, block_bytes);
  memset(scratch, 0, block_bytes);
  free(b);
  free(x);
  free(scratch);
  free(v);
  return 0;
}
