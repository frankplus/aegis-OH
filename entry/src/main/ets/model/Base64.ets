/** Base64 (standard alphabet, with padding), as the original's `encoding.Base64`. */

const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

export function base64Encode(data: Uint8Array): string {
  let out = '';
  let i = 0;
  for (; i + 2 < data.length; i += 3) {
    const n = (data[i] << 16) | (data[i + 1] << 8) | data[i + 2];
    out += ALPHABET.charAt((n >> 18) & 0x3f);
    out += ALPHABET.charAt((n >> 12) & 0x3f);
    out += ALPHABET.charAt((n >> 6) & 0x3f);
    out += ALPHABET.charAt(n & 0x3f);
  }
  const left = data.length - i;
  if (left === 1) {
    const n = data[i] << 16;
    out += ALPHABET.charAt((n >> 18) & 0x3f);
    out += ALPHABET.charAt((n >> 12) & 0x3f);
    out += '==';
  } else if (left === 2) {
    const n = (data[i] << 16) | (data[i + 1] << 8);
    out += ALPHABET.charAt((n >> 18) & 0x3f);
    out += ALPHABET.charAt((n >> 12) & 0x3f);
    out += ALPHABET.charAt((n >> 6) & 0x3f);
    out += '=';
  }
  return out;
}

function value(c: string): number {
  const code = c.charCodeAt(0);
  if (code >= 65 && code <= 90) {
    return code - 65;
  }
  if (code >= 97 && code <= 122) {
    return code - 97 + 26;
  }
  if (code >= 48 && code <= 57) {
    return code - 48 + 52;
  }
  if (c === '+') {
    return 62;
  }
  if (c === '/') {
    return 63;
  }
  return -1;
}

export function base64Decode(text: string): Uint8Array {
  let clean = '';
  for (let i = 0; i < text.length; i++) {
    const ch = text.charAt(i);
    if (value(ch) >= 0) {
      clean += ch;
    }
  }
  const outLen = Math.floor((clean.length * 6) / 8);
  const out = new Uint8Array(outLen);
  let buffer = 0;
  let bits = 0;
  let idx = 0;
  for (let i = 0; i < clean.length; i++) {
    buffer = (buffer << 6) | value(clean.charAt(i));
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      out[idx++] = (buffer >> bits) & 0xff;
    }
  }
  return out;
}
