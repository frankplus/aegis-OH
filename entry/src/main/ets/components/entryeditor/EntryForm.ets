// The rules the editor's form holds to, from the original's `EditEntryActivity.parseEntry` and
// `onSave`: the secret it accepts and the value of a number field. Plain functions, so the page and
// its parts share one copy of each.
import { base32SecretIsValid } from '../../model/Bytes';

/** The secret without the spacing a user may paste in with it, upper case as the vault stores it. */
export function cleanSecret(text: string): string {
  let out = '';
  for (let i = 0; i < text.length; i++) {
    const ch = text.charAt(i);
    if (ch !== ' ' && ch !== '\t' && ch !== '-' && ch !== '\n') {
      out += ch;
    }
  }
  return out.toUpperCase();
}

/** RFC 4648 base32 (A-Z and 2-7), the only secret the original accepts. */
export function isBase32Secret(text: string): boolean {
  const clean = cleanSecret(text);
  if (clean.length === 0) {
    return false;
  }
  return base32SecretIsValid(clean);
}

/** A number field's value, or its default when it is empty or out of range. */
export function numberField(text: string, fallback: number, min: number, max: number): number {
  const value = parseInt(text, 10);
  if (Number.isNaN(value) || value < min || value > max) {
    return fallback;
  }
  return value;
}
