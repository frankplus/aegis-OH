/**
 * scrypt (RFC 7914) from the native library (libscrypt.so, entry/src/main/cpp).
 *
 * cryptoFramework has no scrypt, and the ArkTS implementation beside this (Scrypt.ets) is ~100x slower
 * than a native build on the device: the same Aegis parameters took ~8.8 s against ~0.3 s native. This
 * is the same derivation the RFC vectors pin down; Scrypt.ets stays as the fallback and for the tests
 * that run off the device.
 */
import nativeScrypt from 'libscrypt.so';

function toBuffer(data: Uint8Array): ArrayBuffer {
  const out = new ArrayBuffer(data.length);
  new Uint8Array(out).set(data);
  return out;
}

/** scrypt(password, salt, n, r, p, dkLen) through NAPI: n must be a power of two above 1. */
export function scryptNative(password: Uint8Array, salt: Uint8Array, n: number, r: number, p: number,
                             dkLen: number): Uint8Array {
  const out: ArrayBuffer = nativeScrypt.scrypt(toBuffer(password), toBuffer(salt), n, r, p, dkLen) as ArrayBuffer;
  return new Uint8Array(out);
}
