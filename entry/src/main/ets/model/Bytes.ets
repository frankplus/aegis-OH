/**
 * The encodings the vault format uses, matching the original's `encoding` package:
 * base32 (RFC 4648, the OTP secrets) and lowercase hex (the crypto parameters).
 */

const B32_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
const HEX = '0123456789abcdef';

export class EncodingError extends Error {
}

/** 0-31 per character, or -1. */
function b32Value(c: string): number {
  const code = c.charCodeAt(0);
  if (code >= 65 && code <= 90) { // A-Z
    return code - 65;
  }
  if (code >= 97 && code <= 122) { // a-z
    return code - 97;
  }
  if (code >= 50 && code <= 55) { // 2-7
    return code - 50 + 26;
  }
  return -1;
}

export function base32Decode(input: string): Uint8Array {
  let clean = '';
  for (let i = 0; i < input.length; i++) {
    const ch = input.charAt(i);
    if (b32Value(ch) >= 0) {
      clean += ch;
    }
  }
  const outLen = Math.floor((clean.length * 5) / 8);
  const out = new Uint8Array(outLen);
  let buffer = 0;
  let bits = 0;
  let idx = 0;
  for (let i = 0; i < clean.length; i++) {
    buffer = (buffer << 5) | b32Value(clean.charAt(i));
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      out[idx++] = (buffer >> bits) & 0xff;
    }
  }
  return out;
}

/**
 * The original's `GoogleAuthInfo.parseSecret`, minus the decoding: strips dashes, spaces and surrounding
 * whitespace, upper cases, and applies Guava's base32 rules — every character off the alphabet is refused,
 * the trailing padding is taken off, and what is left must be 0, 2, 4, 5 or 7 characters modulo 8. Guava
 * does not look at the bits a partly filled last group leaves over, and neither does this.
 */
export function base32SecretIsValid(text: string): boolean {
  let clean = '';
  for (let i = 0; i < text.length; i++) {
    const ch = text.charAt(i);
    if (ch !== '-' && ch !== ' ' && ch !== '\t' && ch !== '\n' && ch !== '\r') {
      clean += ch;
    }
  }
  clean = clean.trim().toUpperCase();
  while (clean.length > 0 && clean.charAt(clean.length - 1) === '=') {
    clean = clean.substring(0, clean.length - 1);
  }
  if (clean.length === 0) {
    return false;
  }
  for (let i = 0; i < clean.length; i++) {
    if (b32Value(clean.charAt(i)) < 0) {
      return false;
    }
  }
  const rem = clean.length % 8;
  return rem === 0 || rem === 2 || rem === 4 || rem === 5 || rem === 7;
}

export function base32Encode(data: Uint8Array): string {
  let out = '';
  let buffer = 0;
  let bits = 0;
  for (let i = 0; i < data.length; i++) {
    buffer = (buffer << 8) | data[i];
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      out += B32_ALPHABET.charAt((buffer >> bits) & 0x1f);
    }
  }
  if (bits > 0) {
    out += B32_ALPHABET.charAt((buffer << (5 - bits)) & 0x1f);
  }
  return out;
}

export function hexEncode(data: Uint8Array): string {
  let out = '';
  for (let i = 0; i < data.length; i++) {
    out += HEX.charAt((data[i] >> 4) & 0xf);
    out += HEX.charAt(data[i] & 0xf);
  }
  return out;
}

export function hexDecode(text: string): Uint8Array {
  const clean = text.trim();
  const out = new Uint8Array(Math.floor(clean.length / 2));
  for (let i = 0; i < out.length; i++) {
    const hi = parseInt(clean.substring(i * 2, i * 2 + 1), 16);
    const lo = parseInt(clean.substring(i * 2 + 1, i * 2 + 2), 16);
    if (Number.isNaN(hi) || Number.isNaN(lo)) {
      throw new EncodingError('invalid hex');
    }
    out[i] = (hi << 4) | lo;
  }
  return out;
}
