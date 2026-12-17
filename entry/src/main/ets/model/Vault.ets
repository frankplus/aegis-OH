/**
 * The Aegis vault file, read and written exactly as the original's `vault` package does, so a vault
 * exported here opens in Aegis and one exported there opens here.
 *
 *   { "version": 1, "header": { "slots": [...], "params": {...} | null }, "db": <plain object | base64> }
 *
 * `header` empty (slots and params null) -> `db` is the plain vault object. Otherwise `db` is
 * base64(AES-256-GCM ciphertext) and `params` is `{nonce, tag}` (hex); the tag is stored apart from
 * the ciphertext, which is what Android's AES/GCM returns before it is split.
 *
 * A password slot holds the 32-byte master key, AES-256-GCM-encrypted under scrypt(password, salt,
 * n, r, p, 32): `key` = hex(ciphertext), `key_params` = {nonce, tag}. A vault's `db` is encrypted
 * under the master key the same way.
 */

import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { taskpool, util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { scrypt } from './Scrypt';
import { scryptConcurrent } from './ScryptTask';
import { base64Decode, base64Encode } from './Base64';
import { hexDecode, hexEncode } from './Bytes';

const DOMAIN = 0x0000;
const TAG = 'Vault';

export const SLOT_TYPE_RAW = 0;
export const SLOT_TYPE_PASSWORD = 1;
export const SLOT_TYPE_BIOMETRIC = 2;

export const SCRYPT_N = 1 << 15;
export const SCRYPT_R = 8;
export const SCRYPT_P = 1;
export const KEY_SIZE = 32;
const GCM_TAG_SIZE = 16;
const GCM_NONCE_SIZE = 12;

export class VaultError extends Error {
}

export class KeyParams {
  nonce: string;
  tag: string;
  constructor(nonce: string, tag: string) {
    this.nonce = nonce;
    this.tag = tag;
  }
}

export class PasswordSlot {
  type: number = SLOT_TYPE_PASSWORD;
  uuid: string = '';
  key: string = '';
  keyParams: KeyParams = new KeyParams('', '');
  n: number = SCRYPT_N;
  r: number = SCRYPT_R;
  p: number = SCRYPT_P;
  salt: string = '';
  repaired: boolean = true;
  isBackup: boolean = false;
}

export class ParsedVault {
  encrypted: boolean = false;
  slots: PasswordSlot[] = [];
  params: KeyParams | null = null;
  /** The raw `db`: a JSON text when the vault is plain, base64 when it is encrypted. */
  dbRaw: string = '';
}

// ---- AES-256-GCM through cryptoFramework ------------------------------------

function aesGcmKey(key: Uint8Array): cryptoFramework.SymKey {
  const gen = cryptoFramework.createSymKeyGenerator('AES256');
  return gen.convertKeySync({ data: key });
}

function randomNonce(): Uint8Array {
  const out = new Uint8Array(GCM_NONCE_SIZE);
  out.set(new Uint8Array(cryptoFramework.createRandom().generateRandomSync(GCM_NONCE_SIZE).data));
  return out;
}

export class AesResult {
  data: Uint8Array;
  tag: Uint8Array;
  nonce: Uint8Array;
  constructor(data: Uint8Array, tag: Uint8Array, nonce: Uint8Array) {
    this.data = data;
    this.tag = tag;
    this.nonce = nonce;
  }
}

/** Decrypt `ciphertext` (tag kept apart) with AES-256-GCM. */
export function aesGcmDecrypt(key: Uint8Array, nonce: Uint8Array, ciphertext: Uint8Array, tag: Uint8Array): Uint8Array {
  const cipher = cryptoFramework.createCipher('AES256|GCM|NoPadding');
  const spec: cryptoFramework.GcmParamsSpec = {
    algName: 'GcmParamsSpec',
    iv: { data: nonce },
    aad: { data: new Uint8Array(0) },
    authTag: { data: tag },
  };
  cipher.initSync(cryptoFramework.CryptoMode.DECRYPT_MODE, aesGcmKey(key), spec);
  const out = cipher.doFinalSync({ data: ciphertext });
  return new Uint8Array(out.data);
}

/** Encrypt with AES-256-GCM, returning the ciphertext with the tag kept apart. */
export function aesGcmEncrypt(key: Uint8Array, plaintext: Uint8Array): AesResult {
  const nonce = randomNonce();
  const cipher = cryptoFramework.createCipher('AES256|GCM|NoPadding');
  const spec: cryptoFramework.GcmParamsSpec = {
    algName: 'GcmParamsSpec',
    iv: { data: nonce },
    aad: { data: new Uint8Array(0) },
    authTag: { data: new Uint8Array(0) },
  };
  cipher.initSync(cryptoFramework.CryptoMode.ENCRYPT_MODE, aesGcmKey(key), spec);
  const out = new Uint8Array(cipher.doFinalSync({ data: plaintext }).data);
  // cryptoFramework appends the 16-byte tag to the ciphertext
  const ciphertext = out.subarray(0, out.length - GCM_TAG_SIZE);
  const tag = out.subarray(out.length - GCM_TAG_SIZE);
  return new AesResult(new Uint8Array(ciphertext), new Uint8Array(tag), nonce);
}

// ---- the file's JSON --------------------------------------------------------

class KeyParamsJson {
  nonce: string = '';
  tag: string = '';
}

class SlotJson {
  type: number = 0;
  uuid: string = '';
  key: string = '';
  key_params: KeyParamsJson = new KeyParamsJson();
  n?: number;
  r?: number;
  p?: number;
  salt?: string;
  repaired?: boolean;
  is_backup?: boolean;
}

class HeaderJson {
  slots: SlotJson[] | null = null;
  params: KeyParamsJson | null = null;
}

class VaultFileJson {
  version: number = 1;
  header: HeaderJson = new HeaderJson();
  db: string | Object = '';
}

/** Parse a vault file's text. Throws on anything malformed. */
export function parseVaultFile(text: string): ParsedVault {
  const parsed = JSON.parse(text) as Record<string, Object>;
  const header = parsed['header'] as Record<string, Object>;
  const result = new ParsedVault();
  const slotsRaw = header['slots'] as Object[] | null;
  const paramsRaw = header['params'] as Record<string, Object> | null;
  if (slotsRaw != null && paramsRaw != null) {
    result.encrypted = true;
    for (const s of slotsRaw) {
      const so = s as Record<string, Object>;
      const slot = new PasswordSlot();
      slot.type = so['type'] as number;
      slot.uuid = so['uuid'] as string;
      slot.key = so['key'] as string;
      const kp = so['key_params'] as Record<string, Object>;
      slot.keyParams = new KeyParams(kp['nonce'] as string, kp['tag'] as string);
      if (slot.type === SLOT_TYPE_PASSWORD) {
        slot.n = so['n'] as number;
        slot.r = so['r'] as number;
        slot.p = so['p'] as number;
        slot.salt = so['salt'] as string;
        const repaired = so['repaired'] as boolean | undefined;
        slot.repaired = repaired === undefined ? false : repaired;
        const isBackup = so['is_backup'] as boolean | undefined;
        slot.isBackup = isBackup === undefined ? false : isBackup;
      }
      result.slots.push(slot);
    }
    result.params = new KeyParams(paramsRaw['nonce'] as string, paramsRaw['tag'] as string);
  }
  const db = parsed['db'];
  result.dbRaw = result.encrypted ? (db as string) : JSON.stringify(db);
  return result;
}

function bufferOf(data: Uint8Array): ArrayBuffer {
  const buf = new ArrayBuffer(data.length);
  new Uint8Array(buf).set(data);
  return buf;
}

/** scrypt off the UI thread (a task pool worker): the key-byte derivation Aegis' parameters take a second for. */
export async function scryptAsync(password: Uint8Array, salt: Uint8Array, n: number, r: number, p: number, dkLen: number): Promise<Uint8Array> {
  const started: number = Date.now();
  const result = await taskpool.execute(scryptConcurrent, bufferOf(password), bufferOf(salt), n, r, p, dkLen);
  // The port's one slow operation: the line says how long the derivation took, and a flow observes it to
  // hold the vault's unlock to what it should take on the device.
  hilog.info(DOMAIN, TAG, 'scrypt took %{public}s ms', `${Date.now() - started}`);
  return new Uint8Array(result as ArrayBuffer);
}

/** The master key from a password slot, or null when the password is wrong. */
export function unlockSlot(slot: PasswordSlot, password: string): Uint8Array | null {
  const passwordBytes = new util.TextEncoder().encodeInto(password);
  const key = scrypt(passwordBytes, hexDecode(slot.salt), slot.n, slot.r, slot.p, KEY_SIZE);
  try {
    return aesGcmDecrypt(key, hexDecode(slot.keyParams.nonce), hexDecode(slot.key), hexDecode(slot.keyParams.tag));
  } catch (e) {
    return null;
  }
}

/** As `unlockSlot`, with the scrypt on a worker. */
export async function unlockSlotAsync(slot: PasswordSlot, password: string): Promise<Uint8Array | null> {
  const key = await scryptAsync(new util.TextEncoder().encodeInto(password), hexDecode(slot.salt), slot.n, slot.r, slot.p, KEY_SIZE);
  try {
    return aesGcmDecrypt(key, hexDecode(slot.keyParams.nonce), hexDecode(slot.key), hexDecode(slot.keyParams.tag));
  } catch (e) {
    return null;
  }
}

/** The vault's JSON text, decrypted with the master key. */
export function decryptVaultDb(file: ParsedVault, masterKey: Uint8Array): string {
  const params = file.params;
  if (params == null) {
    throw new VaultError('vault is not encrypted');
  }
  const plain = aesGcmDecrypt(masterKey, hexDecode(params.nonce), base64Decode(file.dbRaw), hexDecode(params.tag));
  return new util.TextDecoder().decodeToString(plain);
}

/** The file's JSON text from a vault object and a master key (or plain, when there is none). */
export function buildVaultFile(dbJson: string, slots: PasswordSlot[], masterKey: Uint8Array | null): string {
  const root = new VaultFileJson();
  if (masterKey != null) {
    const res = aesGcmEncrypt(masterKey, new util.TextEncoder().encodeInto(dbJson));
    const slotsJson: SlotJson[] = [];
    for (const s of slots) {
      slotsJson.push(slotToJson(s));
    }
    root.header.slots = slotsJson;
    const params = new KeyParamsJson();
    params.nonce = hexEncode(res.nonce);
    params.tag = hexEncode(res.tag);
    root.header.params = params;
    root.db = base64Encode(res.data);
  } else {
    root.header.slots = null;
    root.header.params = null;
    root.db = JSON.parse(dbJson) as Object;
  }
  return JSON.stringify(root);
}

function slotToJson(s: PasswordSlot): SlotJson {
  const obj = new SlotJson();
  obj.type = s.type;
  obj.uuid = s.uuid;
  obj.key = s.key;
  obj.key_params = new KeyParamsJson();
  obj.key_params.nonce = s.keyParams.nonce;
  obj.key_params.tag = s.keyParams.tag;
  if (s.type === SLOT_TYPE_PASSWORD) {
    obj.n = s.n;
    obj.r = s.r;
    obj.p = s.p;
    obj.salt = s.salt;
    obj.repaired = s.repaired;
    obj.is_backup = s.isBackup;
  }
  return obj;
}

/** A new password slot that seals `masterKey` under `password` (fresh salt, n/r/p as the original). */
export function createPasswordSlot(password: string, masterKey: Uint8Array, uuid: string, n: number = SCRYPT_N, isBackup: boolean = false): PasswordSlot {
  const salt = new Uint8Array(KEY_SIZE);
  salt.set(new Uint8Array(cryptoFramework.createRandom().generateRandomSync(KEY_SIZE).data));
  const key = scrypt(new util.TextEncoder().encodeInto(password), salt, n, SCRYPT_R, SCRYPT_P, KEY_SIZE);
  return buildSlot(key, salt, masterKey, uuid, n, isBackup);
}

/** As `createPasswordSlot`, with the scrypt on a worker. */
export async function createPasswordSlotAsync(password: string, masterKey: Uint8Array, uuid: string, n: number = SCRYPT_N, isBackup: boolean = false): Promise<PasswordSlot> {
  const salt = new Uint8Array(KEY_SIZE);
  salt.set(new Uint8Array(cryptoFramework.createRandom().generateRandomSync(KEY_SIZE).data));
  const key = await scryptAsync(new util.TextEncoder().encodeInto(password), salt, n, SCRYPT_R, SCRYPT_P, KEY_SIZE);
  return buildSlot(key, salt, masterKey, uuid, n, isBackup);
}

function buildSlot(key: Uint8Array, salt: Uint8Array, masterKey: Uint8Array, uuid: string, n: number, isBackup: boolean): PasswordSlot {
  const res = aesGcmEncrypt(key, masterKey);
  const slot = new PasswordSlot();
  slot.uuid = uuid;
  slot.key = hexEncode(res.data);
  slot.keyParams = new KeyParams(hexEncode(res.nonce), hexEncode(res.tag));
  slot.salt = hexEncode(salt);
  slot.n = n;
  slot.r = SCRYPT_R;
  slot.p = SCRYPT_P;
  slot.repaired = true;
  slot.isBackup = isBackup;
  return slot;
}

/**
 * A biometric slot (`type` 2, the original's `BiometricSlot`): the master key sealed under a device key
 * that only the platform's key store (behind a biometric prompt) can use. The slot travels with the
 * vault file, but the key does not, which is why the original strips it from every export (`exportable`).
 */
export function createBiometricSlot(deviceKey: Uint8Array, masterKey: Uint8Array, uuid: string): PasswordSlot {
  const res = aesGcmEncrypt(deviceKey, masterKey);
  const slot = new PasswordSlot();
  slot.type = SLOT_TYPE_BIOMETRIC;
  slot.uuid = uuid;
  slot.key = hexEncode(res.data);
  slot.keyParams = new KeyParams(hexEncode(res.nonce), hexEncode(res.tag));
  return slot;
}

/** The master key from a biometric slot, using the device key (`Biometric.ets`); null when it does not fit. */
export function unlockBiometricSlot(slot: PasswordSlot, deviceKey: Uint8Array): Uint8Array | null {
  try {
    return aesGcmDecrypt(deviceKey, hexDecode(slot.keyParams.nonce), hexDecode(slot.key), hexDecode(slot.keyParams.tag));
  } catch (e) {
    return null;
  }
}

/**
 * The slots an export keeps (the original's `SlotList.exportable`): a biometric slot is left out (its key
 * cannot leave the device), and when a backup password slot exists the regular password slots are left out
 * too, so an export asks for the backup password and not for the vault's own one.
 */
export function exportableSlots(slots: PasswordSlot[]): PasswordSlot[] {
  const hasBackup = slots.some((s) => s.type === SLOT_TYPE_PASSWORD && s.isBackup);
  const out: PasswordSlot[] = [];
  for (const s of slots) {
    if (s.type === SLOT_TYPE_BIOMETRIC) {
      continue;
    }
    if (hasBackup && s.type === SLOT_TYPE_PASSWORD && !s.isBackup) {
      continue;
    }
    out.push(s);
  }
  return out;
}
