/**
 * The vault out of the app and back in: the export the settings screen writes and the import it reads.
 *
 * Both directions are the original's, file for file:
 *  - the Aegis export is the vault file itself (`Vault.ets`), encrypted under the vault's own master key
 *    and slots, or plain when the user asked for that;
 *  - the Google Authenticator export is one `otpauth://` URI per line (`exportGoogleAuthUris`), the same
 *    URI the original builds in `GoogleAuthInfo.getUri()`;
 *  - the import reads a file the original wrote, plain or wrapped in scrypt + AES-256-GCM, and turns its
 *    `db` into the entries and groups the import screen shows.
 */

import { util } from '@kit.ArkTS';
import { base32Decode, base32Encode } from './Bytes';
import { VaultDb, VaultEntryData, parseVaultDb, serializeVaultDb } from './VaultEntry';
import {
  KEY_SIZE, ParsedVault, PasswordSlot, buildVaultFile, createPasswordSlotAsync, decryptVaultDb,
  parseVaultFile, unlockSlotAsync,
} from './Vault';

/** What a file held: the vault file, and whether it asks for a password. */
export class ImportSource {
  encrypted: boolean = false;
  file: ParsedVault = new ParsedVault();
}

/** The Aegis export: the vault file as text, encrypted under `masterKey`/`slots` when there is a key. */
export function exportAegisText(db: VaultDb, slots: PasswordSlot[], masterKey: Uint8Array | null): string {
  return buildVaultFile(serializeVaultDb(db), slots, masterKey);
}

/** A new password slot for an export of a vault that has no password of its own (the original's dialog). */
export async function exportSlotFor(password: string, masterKey: Uint8Array, uuid: string): Promise<PasswordSlot> {
  return createPasswordSlotAsync(password, masterKey, uuid);
}

/** One `otpauth://` URI for an entry, as the original's `GoogleAuthInfo.getUri()` builds it. */
export function googleAuthUri(entry: VaultEntryData): string {
  const secret = base32Encode(decodeSecret(entry.secret));
  const type = entry.type === 'hotp' ? 'hotp' : (entry.type === 'steam' ? 'steam' : 'totp');
  const authority = type;
  let query = '';
  if (type === 'hotp') {
    query += `counter=${entry.counter}`;
  } else {
    query += `period=${entry.period}`;
  }
  query += `&digits=${entry.digits}`;
  query += `&algorithm=${entry.algo}`;
  query += `&secret=${secret}`;
  let path = encodeURIComponent(entry.name);
  if (entry.issuer.length > 0) {
    path = `${encodeURIComponent(entry.issuer)}:${encodeURIComponent(entry.name)}`;
    query += `&issuer=${encodeURIComponent(entry.issuer)}`;
  }
  return `otpauth://${authority}/${path}?${query}`;
}

function decodeSecret(secret: string): Uint8Array {
  return base32Decode(secret);
}

/** The Google Authenticator export: one URI per line, as the original's `exportGoogleUris` writes it. */
export function exportGoogleAuthUris(entries: VaultEntryData[]): string {
  let out = '';
  for (const entry of entries) {
    out += googleAuthUri(entry) + '\n';
  }
  return out;
}

/** Read a file the user picked: parse it as an Aegis vault file. Throws on anything malformed. */
export function readImport(text: string): ImportSource {
  const source = new ImportSource();
  source.file = parseVaultFile(text);
  source.encrypted = source.file.encrypted && source.file.slots.length > 0;
  return source;
}

/**
 * The imported vault's db text, unlocked with `password`; null when the password is wrong.
 * The scrypt runs on a worker (see `Vault.unlockSlotAsync`), so this is safe to await from a screen.
 */
export async function unlockImport(file: ParsedVault, password: string): Promise<string | null> {
  for (const slot of file.slots) {
    if (slot.type !== 1) {
      continue;
    }
    const key = await unlockSlotAsync(slot, password);
    if (key === null) {
      continue;
    }
    try {
      return decryptVaultDb(file, key);
    } catch (e) {
      return null;
    }
  }
  return null;
}

/** The entries and groups an imported db holds (the same reader the vault itself uses). */
export function importDb(dbText: string): VaultDb {
  return parseVaultDb(dbText);
}

/** The master key and slots a vault that is already encrypted exports with. */
export class ExportCredentials {
  masterKey: Uint8Array | null = null;
  slots: PasswordSlot[] = [];
}

export const EXPORT_KEY_SIZE = KEY_SIZE;

/** The text as UTF-8 bytes, for the file writers. */
export function textBytes(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}
