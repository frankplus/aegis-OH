/**
 * scrypt (RFC 7914) in pure ArkTS: SHA-256, HMAC, PBKDF2 and the Salsa20/8 ROMix.
 *
 * cryptoFramework has no scrypt, and Aegis' vault format needs exactly
 * scrypt(N=2^15, r=8, p=1, dkLen=32) to turn a password into a slot key. Everything here is
 * synchronous and depends on nothing outside ArkTS, so it is unit-testable against the RFC vectors.
 */

const K: number[] = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

function rotr(x: number, n: number): number {
  return ((x >>> n) | (x << (32 - n))) >>> 0;
}

/** SHA-256 (FIPS 180-4). */
export function sha256(data: Uint8Array): Uint8Array {
  const h: number[] = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];
  const len = data.length;
  const bitLen = len * 8;
  // padded length: message + 0x80 + zeros + 8-byte length, a multiple of 64
  const padded = new Uint8Array(((len + 9 + 63) >> 6) << 6);
  padded.set(data);
  padded[len] = 0x80;
  // 64-bit big-endian bit length (high 32 bits are 0 for our sizes)
  const hi = Math.floor(bitLen / 0x100000000);
  padded[padded.length - 8] = (hi >>> 24) & 0xff;
  padded[padded.length - 7] = (hi >>> 16) & 0xff;
  padded[padded.length - 6] = (hi >>> 8) & 0xff;
  padded[padded.length - 5] = hi & 0xff;
  const lo = bitLen >>> 0;
  padded[padded.length - 4] = (lo >>> 24) & 0xff;
  padded[padded.length - 3] = (lo >>> 16) & 0xff;
  padded[padded.length - 2] = (lo >>> 8) & 0xff;
  padded[padded.length - 1] = lo & 0xff;

  const w = new Array<number>(64).fill(0);
  for (let off = 0; off < padded.length; off += 64) {
    for (let i = 0; i < 16; i++) {
      const j = off + i * 4;
      w[i] = ((padded[j] << 24) | (padded[j + 1] << 16) | (padded[j + 2] << 8) | padded[j + 3]) >>> 0;
    }
    for (let i = 16; i < 64; i++) {
      const s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      const s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
    }
    let a = h[0];
    let b = h[1];
    let c = h[2];
    let d = h[3];
    let e = h[4];
    let f = h[5];
    let g = h[6];
    let hh = h[7];
    for (let i = 0; i < 64; i++) {
      const S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      const ch = (e & f) ^ (~e & g);
      const t1 = (hh + S1 + ch + K[i] + w[i]) >>> 0;
      const S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const t2 = (S0 + maj) >>> 0;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) >>> 0;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) >>> 0;
    }
    h[0] = (h[0] + a) >>> 0;
    h[1] = (h[1] + b) >>> 0;
    h[2] = (h[2] + c) >>> 0;
    h[3] = (h[3] + d) >>> 0;
    h[4] = (h[4] + e) >>> 0;
    h[5] = (h[5] + f) >>> 0;
    h[6] = (h[6] + g) >>> 0;
    h[7] = (h[7] + hh) >>> 0;
  }
  const out = new Uint8Array(32);
  for (let i = 0; i < 8; i++) {
    out[i * 4] = (h[i] >>> 24) & 0xff;
    out[i * 4 + 1] = (h[i] >>> 16) & 0xff;
    out[i * 4 + 2] = (h[i] >>> 8) & 0xff;
    out[i * 4 + 3] = h[i] & 0xff;
  }
  return out;
}

/** HMAC-SHA256 (RFC 2104). */
export function hmacSha256(key: Uint8Array, msg: Uint8Array): Uint8Array {
  let k = key;
  if (k.length > 64) {
    k = sha256(k);
  }
  const ipad = new Uint8Array(64 + msg.length);
  const opad = new Uint8Array(64 + 32);
  for (let i = 0; i < 64; i++) {
    const kb = i < k.length ? k[i] : 0;
    ipad[i] = kb ^ 0x36;
    opad[i] = kb ^ 0x5c;
  }
  ipad.set(msg, 64);
  const inner = sha256(ipad);
  opad.set(inner, 64);
  return sha256(opad);
}

/** PBKDF2-HMAC-SHA256 (RFC 8018). */
export function pbkdf2Sha256(password: Uint8Array, salt: Uint8Array, iterations: number, dkLen: number): Uint8Array {
  const out = new Uint8Array(dkLen);
  const blocks = Math.ceil(dkLen / 32);
  const saltBlock = new Uint8Array(salt.length + 4);
  saltBlock.set(salt);
  for (let i = 1; i <= blocks; i++) {
    saltBlock[salt.length] = (i >>> 24) & 0xff;
    saltBlock[salt.length + 1] = (i >>> 16) & 0xff;
    saltBlock[salt.length + 2] = (i >>> 8) & 0xff;
    saltBlock[salt.length + 3] = i & 0xff;
    let u = hmacSha256(password, saltBlock);
    const t = new Uint8Array(u);
    for (let c = 1; c < iterations; c++) {
      u = hmacSha256(password, u);
      for (let j = 0; j < 32; j++) {
        t[j] = t[j] ^ u[j];
      }
    }
    const off = (i - 1) * 32;
    const n = Math.min(32, dkLen - off);
    for (let j = 0; j < n; j++) {
      out[off + j] = t[j];
    }
  }
  return out;
}

// The Salsa20/8 core runs a million times at Aegis' parameters, so BlockMix below holds the block's
// 16 words in locals across the xor, the rounds and the store, and the rounds are unrolled with their
// rotations inline (a rotation as a call cost more than the whole rest of the round).

/**
 * BlockMix (RFC 7914) from `src` into `dst`, both Int32Arrays of 2r 64-byte blocks. The block's 16
 * words live in locals across the xor, the Salsa rounds and the store (typed-array access is this
 * runtime's whole cost), and the Salsa rounds are unrolled with their rotations inline.
 */
function blockMix(src: Int32Array, r: number, dst: Int32Array): void {
  const last: number = (2 * r - 1) * 16;
  let a0: number = src[last + 0];
  let a1: number = src[last + 1];
  let a2: number = src[last + 2];
  let a3: number = src[last + 3];
  let a4: number = src[last + 4];
  let a5: number = src[last + 5];
  let a6: number = src[last + 6];
  let a7: number = src[last + 7];
  let a8: number = src[last + 8];
  let a9: number = src[last + 9];
  let a10: number = src[last + 10];
  let a11: number = src[last + 11];
  let a12: number = src[last + 12];
  let a13: number = src[last + 13];
  let a14: number = src[last + 14];
  let a15: number = src[last + 15];
  let t: number = 0;
  for (let i = 0; i < 2 * r; i++) {
    const b: number = i * 16;
    a0 ^= src[b + 0];
    a1 ^= src[b + 1];
    a2 ^= src[b + 2];
    a3 ^= src[b + 3];
    a4 ^= src[b + 4];
    a5 ^= src[b + 5];
    a6 ^= src[b + 6];
    a7 ^= src[b + 7];
    a8 ^= src[b + 8];
    a9 ^= src[b + 9];
    a10 ^= src[b + 10];
    a11 ^= src[b + 11];
    a12 ^= src[b + 12];
    a13 ^= src[b + 13];
    a14 ^= src[b + 14];
    a15 ^= src[b + 15];
    const o0: number = a0;
    const o1: number = a1;
    const o2: number = a2;
    const o3: number = a3;
    const o4: number = a4;
    const o5: number = a5;
    const o6: number = a6;
    const o7: number = a7;
    const o8: number = a8;
    const o9: number = a9;
    const o10: number = a10;
    const o11: number = a11;
    const o12: number = a12;
    const o13: number = a13;
    const o14: number = a14;
    const o15: number = a15;
    for (let j = 0; j < 8; j += 2) {
      t = (a0 + a12) | 0; a4 ^= (t << 7) | (t >>> 25);
      t = (a4 + a0) | 0; a8 ^= (t << 9) | (t >>> 23);
      t = (a8 + a4) | 0; a12 ^= (t << 13) | (t >>> 19);
      t = (a12 + a8) | 0; a0 ^= (t << 18) | (t >>> 14);
      t = (a5 + a1) | 0; a9 ^= (t << 7) | (t >>> 25);
      t = (a9 + a5) | 0; a13 ^= (t << 9) | (t >>> 23);
      t = (a13 + a9) | 0; a1 ^= (t << 13) | (t >>> 19);
      t = (a1 + a13) | 0; a5 ^= (t << 18) | (t >>> 14);
      t = (a10 + a6) | 0; a14 ^= (t << 7) | (t >>> 25);
      t = (a14 + a10) | 0; a2 ^= (t << 9) | (t >>> 23);
      t = (a2 + a14) | 0; a6 ^= (t << 13) | (t >>> 19);
      t = (a6 + a2) | 0; a10 ^= (t << 18) | (t >>> 14);
      t = (a15 + a11) | 0; a3 ^= (t << 7) | (t >>> 25);
      t = (a3 + a15) | 0; a7 ^= (t << 9) | (t >>> 23);
      t = (a7 + a3) | 0; a11 ^= (t << 13) | (t >>> 19);
      t = (a11 + a7) | 0; a15 ^= (t << 18) | (t >>> 14);
      t = (a0 + a3) | 0; a1 ^= (t << 7) | (t >>> 25);
      t = (a1 + a0) | 0; a2 ^= (t << 9) | (t >>> 23);
      t = (a2 + a1) | 0; a3 ^= (t << 13) | (t >>> 19);
      t = (a3 + a2) | 0; a0 ^= (t << 18) | (t >>> 14);
      t = (a5 + a4) | 0; a6 ^= (t << 7) | (t >>> 25);
      t = (a6 + a5) | 0; a7 ^= (t << 9) | (t >>> 23);
      t = (a7 + a6) | 0; a4 ^= (t << 13) | (t >>> 19);
      t = (a4 + a7) | 0; a5 ^= (t << 18) | (t >>> 14);
      t = (a10 + a9) | 0; a11 ^= (t << 7) | (t >>> 25);
      t = (a11 + a10) | 0; a8 ^= (t << 9) | (t >>> 23);
      t = (a8 + a11) | 0; a9 ^= (t << 13) | (t >>> 19);
      t = (a9 + a8) | 0; a10 ^= (t << 18) | (t >>> 14);
      t = (a15 + a14) | 0; a12 ^= (t << 7) | (t >>> 25);
      t = (a12 + a15) | 0; a13 ^= (t << 9) | (t >>> 23);
      t = (a13 + a12) | 0; a14 ^= (t << 13) | (t >>> 19);
      t = (a14 + a13) | 0; a15 ^= (t << 18) | (t >>> 14);
    }
    a0 = (a0 + o0) | 0;
    a1 = (a1 + o1) | 0;
    a2 = (a2 + o2) | 0;
    a3 = (a3 + o3) | 0;
    a4 = (a4 + o4) | 0;
    a5 = (a5 + o5) | 0;
    a6 = (a6 + o6) | 0;
    a7 = (a7 + o7) | 0;
    a8 = (a8 + o8) | 0;
    a9 = (a9 + o9) | 0;
    a10 = (a10 + o10) | 0;
    a11 = (a11 + o11) | 0;
    a12 = (a12 + o12) | 0;
    a13 = (a13 + o13) | 0;
    a14 = (a14 + o14) | 0;
    a15 = (a15 + o15) | 0;
    const outBase: number = ((i & 1) === 0 ? (i >> 1) : (r + ((i - 1) >> 1))) * 16;
    dst[outBase + 0] = a0;
    dst[outBase + 1] = a1;
    dst[outBase + 2] = a2;
    dst[outBase + 3] = a3;
    dst[outBase + 4] = a4;
    dst[outBase + 5] = a5;
    dst[outBase + 6] = a6;
    dst[outBase + 7] = a7;
    dst[outBase + 8] = a8;
    dst[outBase + 9] = a9;
    dst[outBase + 10] = a10;
    dst[outBase + 11] = a11;
    dst[outBase + 12] = a12;
    dst[outBase + 13] = a13;
    dst[outBase + 14] = a14;
    dst[outBase + 15] = a15;
  }
}

/** Salsa20/8-based scrypt (RFC 7914). `n` must be a power of two. */
export function scrypt(password: Uint8Array, salt: Uint8Array, n: number, r: number, p: number, dkLen: number): Uint8Array {
  const blockWords = 32 * r; // 2r blocks of 16 words
  const b = pbkdf2Sha256(password, salt, 1, p * 128 * r);
  const bWords = new Int32Array(p * blockWords);
  for (let i = 0; i < bWords.length; i++) {
    const j = i * 4;
    bWords[i] = ((b[j] | (b[j + 1] << 8) | (b[j + 2] << 16) | (b[j + 3] << 24))) | 0;
  }

  // Three same-size buffers whose roles rotate, so a BlockMix result is never copied.
  let xa = new Int32Array(blockWords);
  const xb = new Int32Array(blockWords);
  let other = new Int32Array(blockWords);
  const v = new Int32Array(n * blockWords);
  for (let pi = 0; pi < p; pi++) {
    const base = pi * blockWords;
    for (let i = 0; i < blockWords; i++) {
      xa[i] = bWords[base + i];
    }
    // V_i = X; X = BlockMix(X)
    for (let i = 0; i < n; i++) {
      v.set(xa, i * blockWords);
      blockMix(xa, r, other);
      const sw = xa;
      xa = other;
      other = sw;
    }
    // X = BlockMix(X xor V[Integerify(X) mod n])
    for (let i = 0; i < n; i++) {
      const j = (xa[(2 * r - 1) * 16] >>> 0) % n;
      const vj = j * blockWords;
      for (let k = 0; k < blockWords; k++) {
        xb[k] = xa[k] ^ v[vj + k];
      }
      blockMix(xb, r, other);
      const sw = xa;
      xa = other;
      other = sw;
    }
    for (let i = 0; i < blockWords; i++) {
      bWords[base + i] = xa[i];
    }
  }

  const out = new Uint8Array(p * 128 * r);
  for (let i = 0; i < bWords.length; i++) {
    const w = bWords[i];
    out[i * 4] = w & 0xff;
    out[i * 4 + 1] = (w >>> 8) & 0xff;
    out[i * 4 + 2] = (w >>> 16) & 0xff;
    out[i * 4 + 3] = (w >>> 24) & 0xff;
  }
  return pbkdf2Sha256(password, out, 1, dkLen);
}
