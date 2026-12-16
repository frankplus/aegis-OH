/**
 * One-time password generation, byte-for-byte as the original's `crypto/otp` and `otp` packages:
 * HOTP (RFC 4226) with dynamic truncation, TOTP (RFC 6238) and Steam's base-26 rendering.
 * The HMAC (SHA-1, SHA-256, SHA-512) comes from cryptoFramework.
 */

import { cryptoFramework } from '@kit.CryptoArchitectureKit';

export class OtpInfoError extends Error {
}

/** HMAC(algo, key, msg). `algo` is the digest name cryptoFramework knows: SHA1, SHA256, SHA512. */
export function hmac(algo: string, key: Uint8Array, msg: Uint8Array): Uint8Array {
  const gen = cryptoFramework.createSymKeyGenerator('HMAC');
  const mac = cryptoFramework.createMac(algo);
  const symKey = gen.convertKeySync({ data: key });
  mac.initSync(symKey);
  mac.updateSync({ data: msg });
  const out = mac.doFinalSync();
  return new Uint8Array(out.data);
}

const STEAM_ALPHABET = '23456789BCDFGHJKMNPQRTVWXY';

/** The counter as an 8-byte big-endian buffer. */
export function counterBytes(counter: number): Uint8Array {
  const out = new Uint8Array(8);
  let hi = Math.floor(counter / 0x100000000);
  let lo = counter % 0x100000000;
  for (let i = 3; i >= 0; i--) {
    out[i] = hi & 0xff;
    hi = Math.floor(hi / 256);
    out[4 + i] = lo & 0xff;
    lo = Math.floor(lo / 256);
  }
  return out;
}

/** The truncated 31-bit HOTP value. */
export function hotpValue(secret: Uint8Array, algo: string, counter: number): number {
  const hash = hmac(algo, secret, counterBytes(counter));
  const offset = hash[hash.length - 1] & 0xf;
  return ((hash[offset] & 0x7f) << 24) | ((hash[offset + 1] & 0xff) << 16) |
    ((hash[offset + 2] & 0xff) << 8) | (hash[offset + 3] & 0xff);
}

/** The code as `digits` characters, zero-padded, as OTP.toString() in the original. */
export function formatDigits(code: number, digits: number): string {
  let mod = 1;
  for (let i = 0; i < digits; i++) {
    mod *= 10;
  }
  let s = `${code % mod}`;
  while (s.length < digits) {
    s = '0' + s;
  }
  return s;
}

/** Steam's base-26 rendering. */
export function formatSteam(code: number, digits: number): string {
  let c = code;
  let res = '';
  for (let i = 0; i < digits; i++) {
    res += STEAM_ALPHABET.charAt(c % STEAM_ALPHABET.length);
    c = Math.floor(c / STEAM_ALPHABET.length);
  }
  return res;
}

export function hotpCode(secret: Uint8Array, algo: string, digits: number, counter: number): string {
  return formatDigits(hotpValue(secret, algo, counter), digits);
}

export function totpCode(secret: Uint8Array, algo: string, digits: number, period: number, seconds: number): string {
  return hotpCode(secret, algo, digits, Math.floor(seconds / period));
}

export function steamCode(secret: Uint8Array, algo: string, digits: number, period: number, seconds: number): string {
  return formatSteam(hotpValue(secret, algo, Math.floor(seconds / period)), digits);
}

/** Milliseconds left in the current TOTP window (the original's TotpInfo.getMillisTillNextRotation). */
export function millisTillRotation(period: number, nowMs: number): number {
  const p = period * 1000;
  return p - (nowMs % p);
}
