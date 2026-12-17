/**
 * Reading a code out of what a QR code holds, the original's `GoogleAuthInfo`:
 *
 *  - `otpauth://totp|hotp|steam/Issuer:account?secret=…&algorithm=…&digits=…&period=…|counter=…`,
 *    the URI the scanner turns into one entry, with the original's own error messages;
 *  - `otpauth-migration://offline?data=<base64 protobuf>`, the Google Authenticator batch (see
 *    `app/src/main/proto/google_auth.proto`), which the transfer screen writes for the
 *    "Export for Google Authenticator" row and the scanner reads back.
 */

import { util } from '@kit.ArkTS';
import { base32Decode, base32Encode } from './Bytes';
import { base64Decode, base64Encode } from './Base64';
import { VaultEntryData } from './VaultEntry';

/** What the original's `GoogleAuthInfoException` carries: the URI and why it was refused. */
export class GoogleAuthError extends Error {
}

/** The original's `GoogleAuthInfo.SCHEME_EXPORT`. */
export const SCHEME_EXPORT = 'otpauth-migration';

/** The original's `OtpInfo.DEFAULT_*`. */
export const DEFAULT_DIGITS = 6;
export const DEFAULT_ALGORITHM = 'SHA1';

/** The original's `GoogleAuthInfo.parseSecret`: dashes and spaces come off before the decode. */
function parseSecret(text: string): Uint8Array {
  return base32Decode(text.trim().replace(/[- ]/g, ''));
}

class ParsedUri {
  scheme: string = '';
  authority: string = '';
  path: string = '';
  /** Query parameters in order, already percent-decoded ('+' as a space, as Android's Uri does). */
  params: Map<string, string> = new Map<string, string>();

  get(name: string): string | null {
    const v = this.params.get(name);
    return v === undefined ? null : v;
  }
}

function decodeComponent(text: string, plusAsSpace: boolean): string {
  const withSpace = plusAsSpace ? text.replace(/\+/g, ' ') : text;
  try {
    return decodeURIComponent(withSpace);
  } catch (e) {
    return withSpace;
  }
}

/** `Uri.parse`, for the shapes an otpauth URI has. */
function parseUri(text: string): ParsedUri | null {
  const out = new ParsedUri();
  const colon = text.indexOf(':');
  if (colon <= 0) {
    return null;
  }
  out.scheme = text.substring(0, colon).toLowerCase();
  let rest = text.substring(colon + 1);
  if (rest.startsWith('//')) {
    rest = rest.substring(2);
    let end = rest.length;
    for (let i = 0; i < rest.length; i++) {
      const c = rest.charAt(i);
      if (c === '/' || c === '?') {
        end = i;
        break;
      }
    }
    out.authority = rest.substring(0, end);
    rest = rest.substring(end);
  }
  const q = rest.indexOf('?');
  const pathText = q >= 0 ? rest.substring(0, q) : rest;
  out.path = decodeComponent(pathText, false);
  if (q >= 0) {
    const query = rest.substring(q + 1);
    for (const pair of query.split('&')) {
      if (pair.length === 0) {
        continue;
      }
      const eq = pair.indexOf('=');
      const key = decodeComponent(eq >= 0 ? pair.substring(0, eq) : pair, true);
      const value = eq >= 0 ? decodeComponent(pair.substring(eq + 1), true) : '';
      if (!out.params.has(key)) {
        out.params.set(key, value);
      }
    }
  }
  return out;
}

/** `OtpInfo.setAlgorithm`: the four algorithms the original knows. */
function normalizeAlgorithm(algorithm: string): string {
  let algo = algorithm;
  if (algo.substring(0, 4).toLowerCase() === 'hmac') {
    algo = algo.substring(4);
  }
  algo = algo.toUpperCase();
  if (algo !== 'SHA1' && algo !== 'SHA256' && algo !== 'SHA512' && algo !== 'MD5') {
    throw new GoogleAuthError(`unsupported algorithm: ${algo}`);
  }
  return algo;
}

function checkDigits(digits: number): number {
  if (!(digits > 0 && digits <= 10)) {
    throw new GoogleAuthError(`unsupported amount of digits: ${digits}`);
  }
  return digits;
}

function checkPeriod(period: number): number {
  if (!(period > 0)) {
    throw new GoogleAuthError(`bad period: ${period}`);
  }
  return period;
}

/**
 * One entry out of an `otpauth://` URI, as the original's `GoogleAuthInfo.parseUri` reads it.
 * Throws a `GoogleAuthError` with the original's message when the URI cannot be read.
 */
export function parseOtpauthUri(text: string): VaultEntryData {
  const uri = parseUri(text);
  if (uri === null) {
    throw new GoogleAuthError(`Bad URI format: ${text}`);
  }
  if (uri.scheme !== 'otpauth') {
    throw new GoogleAuthError(`Unsupported protocol: ${uri.scheme}`);
  }

  const encodedSecret = uri.get('secret');
  if (encodedSecret === null) {
    throw new GoogleAuthError("Parameter 'secret' is not present");
  }
  const secret = parseSecret(encodedSecret);
  if (secret.length === 0) {
    throw new GoogleAuthError('Secret is empty');
  }

  const entry = new VaultEntryData();
  entry.uuid = util.generateRandomUUID(true);
  entry.secret = base32Encode(secret);

  const type = uri.authority.toLowerCase();
  if (type === 'totp' || type === 'steam') {
    entry.type = type;
    entry.period = 30;
    const period = uri.get('period');
    if (period !== null) {
      const value = Number.parseInt(period, 10);
      if (Number.isNaN(value)) {
        throw new GoogleAuthError(`Bad URI format: ${text}`);
      }
      entry.period = checkPeriod(value);
    }
  } else if (type === 'hotp') {
    entry.type = 'hotp';
    const counter = uri.get('counter');
    if (counter === null) {
      throw new GoogleAuthError("Parameter 'counter' is not present");
    }
    const value = Number.parseInt(counter, 10);
    if (Number.isNaN(value)) {
      throw new GoogleAuthError(`Bad URI format: ${text}`);
    }
    entry.counter = value;
  } else if (type.length === 0) {
    throw new GoogleAuthError(`Host not present in URI: ${text}`);
  } else {
    throw new GoogleAuthError(`Unsupported OTP type: ${type}`);
  }

  // The label: 'Issuer:account' when it holds one colon, the account name alone otherwise.
  const path = uri.path;
  const label = path.length > 0 && path.charAt(0) === '/' ? path.substring(1) : path;
  let issuer = '';
  let accountName = '';
  if (label.includes(':')) {
    const parts = label.split(':');
    if (parts.length === 2) {
      issuer = parts[0];
      accountName = parts[1];
    } else {
      accountName = label;
    }
  } else {
    const issuerParam = uri.get('issuer');
    issuer = issuerParam !== null ? issuerParam : '';
    accountName = label;
  }

  const algorithm = uri.get('algorithm');
  if (algorithm !== null) {
    entry.algo = normalizeAlgorithm(algorithm);
  }
  const digits = uri.get('digits');
  if (digits !== null) {
    const value = Number.parseInt(digits, 10);
    if (Number.isNaN(value)) {
      throw new GoogleAuthError(`Bad URI format: ${text}`);
    }
    entry.digits = checkDigits(value);
  }

  entry.issuer = issuer;
  entry.name = accountName;
  return entry;
}

/** Whether a QR code's text is the Google Authenticator batch format. */
export function isMigrationUri(text: string): boolean {
  const uri = parseUri(text.trim());
  return uri !== null && uri.scheme === SCHEME_EXPORT;
}

/** The original's `GoogleAuthInfo.Export`: one QR of a batch of them. */
export class MigrationExport {
  batchId: number = 0;
  batchIndex: number = 0;
  batchSize: number = 1;
  entries: VaultEntryData[] = [];
}

/** The original's `Export.isSingleBatch`: every QR of the set belongs to the same batch. */
export function isSingleBatch(exports: MigrationExport[]): boolean {
  if (exports.length === 0) {
    return false;
  }
  const first = exports[0];
  for (const e of exports) {
    if (e.batchId !== first.batchId || e.batchSize !== first.batchSize) {
      return false;
    }
  }
  return true;
}

/** The original's `Export.getMissingIndices`: the batch indexes a set of QRs does not hold. */
export function missingIndices(exports: MigrationExport[]): number[] {
  if (!isSingleBatch(exports)) {
    throw new Error('multiple batches');
  }
  const present: number[] = exports.map((e) => e.batchIndex);
  const out: number[] = [];
  for (let i = 0; i < exports[0].batchSize; i++) {
    if (!present.includes(i)) {
      out.push(i);
    }
  }
  return out;
}

// ---- the migration payload (protobuf) --------------------------------------

class PbWriter {
  private buf: number[] = [];

  private varint(value: number): void {
    let v = value;
    while (v > 0x7f) {
      this.buf.push((v & 0x7f) | 0x80);
      v = Math.floor(v / 128);
    }
    this.buf.push(v & 0x7f);
  }

  private tag(field: number, wire: number): void {
    this.varint((field << 3) | wire);
  }

  int32(field: number, value: number): void {
    if (value === 0) {
      return;
    }
    this.tag(field, 0);
    this.varint(value);
  }

  /** An `optional` field: written even when it holds the default (proto3 explicit presence). */
  optionalInt32(field: number, value: number): void {
    this.tag(field, 0);
    this.varint(value);
  }

  bytes(field: number, data: Uint8Array): void {
    this.tag(field, 2);
    this.varint(data.length);
    for (let i = 0; i < data.length; i++) {
      this.buf.push(data[i]);
    }
  }

  str(field: number, value: string): void {
    if (value.length === 0) {
      return;
    }
    this.bytes(field, new util.TextEncoder().encodeInto(value));
  }

  toBytes(): Uint8Array {
    return new Uint8Array(this.buf);
  }
}

class PbReader {
  private data: Uint8Array;
  private pos: number = 0;

  constructor(data: Uint8Array) {
    this.data = data;
  }

  atEnd(): boolean {
    return this.pos >= this.data.length;
  }

  private varint(): number {
    let value = 0;
    let shift = 1;
    while (this.pos < this.data.length) {
      const b = this.data[this.pos++];
      value += (b & 0x7f) * shift;
      if ((b & 0x80) === 0) {
        return value;
      }
      shift *= 128;
    }
    throw new GoogleAuthError('truncated payload');
  }

  /** The next field: its number, its wire type, and its value for the two shapes the payload uses. */
  next(): PbField {
    const key = this.varint();
    const field = new PbField();
    field.number = key >> 3;
    field.wire = key & 7;
    if (field.wire === 0) {
      field.value = this.varint();
    } else if (field.wire === 2) {
      const length = this.varint();
      if (this.pos + length > this.data.length) {
        throw new GoogleAuthError('truncated payload');
      }
      field.bytes = this.data.slice(this.pos, this.pos + length);
      this.pos += length;
    } else if (field.wire === 1) {
      this.pos += 8;
    } else if (field.wire === 5) {
      this.pos += 4;
    } else {
      throw new GoogleAuthError(`unsupported wire type ${field.wire}`);
    }
    return field;
  }
}

class PbField {
  number: number = 0;
  wire: number = 0;
  value: number = 0;
  bytes: Uint8Array = new Uint8Array(0);
}

const ALGORITHM_SHA1 = 1;
const ALGORITHM_SHA256 = 2;
const ALGORITHM_SHA512 = 3;
const ALGORITHM_MD5 = 4;
const DIGIT_COUNT_SIX = 1;
const DIGIT_COUNT_EIGHT = 2;
const OTP_TYPE_HOTP = 1;
const OTP_TYPE_TOTP = 2;

function algorithmOf(value: number): string {
  if (value === ALGORITHM_SHA256) {
    return 'SHA256';
  }
  if (value === ALGORITHM_SHA512) {
    return 'SHA512';
  }
  if (value === ALGORITHM_MD5) {
    return 'MD5';
  }
  if (value === ALGORITHM_SHA1) {
    return 'SHA1';
  }
  return '';
}

function encodeParameters(w: PbWriter, entry: VaultEntryData): void {
  const inner = new PbWriter();
  inner.bytes(1, base32Decode(entry.secret));
  inner.str(2, entry.name);
  inner.str(3, entry.issuer);
  if (entry.algo === 'SHA256') {
    inner.int32(4, ALGORITHM_SHA256);
  } else if (entry.algo === 'SHA512') {
    inner.int32(4, ALGORITHM_SHA512);
  } else if (entry.algo === 'MD5') {
    inner.int32(4, ALGORITHM_MD5);
  } else {
    inner.int32(4, ALGORITHM_SHA1);
  }
  inner.int32(5, entry.digits === 8 ? DIGIT_COUNT_EIGHT : DIGIT_COUNT_SIX);
  if (entry.type === 'hotp') {
    inner.int32(6, OTP_TYPE_HOTP);
    inner.int32(7, entry.counter);
  } else {
    inner.int32(6, OTP_TYPE_TOTP);
  }
  w.bytes(1, inner.toBytes());
}

/** One QR of a batch, as the original's `GoogleAuthInfo.Export.getUri()` builds it. */
export function migrationUri(entries: VaultEntryData[], batchId: number, batchIndex: number,
  batchSize: number): string {
  const w = new PbWriter();
  for (const entry of entries) {
    encodeParameters(w, entry);
  }
  w.int32(2, 1);
  w.int32(3, batchSize);
  w.optionalInt32(4, batchIndex);
  w.int32(5, batchId);
  return `${SCHEME_EXPORT}://offline?data=${encodeURIComponent(base64Encode(w.toBytes()))}`;
}

/** What one migration QR holds. Throws a `GoogleAuthError` when it cannot be read. */
export function parseMigrationUri(text: string): MigrationExport {
  const uri = parseUri(text.trim());
  if (uri === null) {
    throw new GoogleAuthError('Bad URI format');
  }
  if (uri.scheme !== SCHEME_EXPORT) {
    throw new GoogleAuthError('Unsupported protocol');
  }
  if (uri.authority.toLowerCase() !== 'offline') {
    throw new GoogleAuthError('Unsupported host');
  }
  const data = uri.get('data');
  if (data === null) {
    throw new GoogleAuthError("Parameter 'data' is not set");
  }

  const out = new MigrationExport();
  const reader = new PbReader(base64Decode(data));
  while (!reader.atEnd()) {
    const field = reader.next();
    if (field.number === 1 && field.wire === 2) {
      out.entries.push(decodeParameters(field.bytes));
    } else if (field.number === 2 && field.wire === 0) {
      // version: the original reads it and does nothing with it
    } else if (field.number === 3 && field.wire === 0) {
      out.batchSize = field.value;
    } else if (field.number === 4 && field.wire === 0) {
      out.batchIndex = field.value;
    } else if (field.number === 5 && field.wire === 0) {
      out.batchId = field.value;
    }
  }
  return out;
}

function decodeParameters(data: Uint8Array): VaultEntryData {
  const entry = new VaultEntryData();
  entry.uuid = util.generateRandomUUID(true);
  entry.type = 'totp';
  entry.algo = 'SHA1';
  entry.digits = DEFAULT_DIGITS;
  entry.period = 30;
  let algorithm = ALGORITHM_SHA1;
  let digits = DIGIT_COUNT_SIX;
  let type = OTP_TYPE_TOTP;
  const reader = new PbReader(data);
  while (!reader.atEnd()) {
    const field = reader.next();
    if (field.number === 1 && field.wire === 2) {
      entry.secret = base32Encode(field.bytes);
    } else if (field.number === 2 && field.wire === 2) {
      entry.name = new util.TextDecoder().decodeToString(field.bytes);
    } else if (field.number === 3 && field.wire === 2) {
      entry.issuer = new util.TextDecoder().decodeToString(field.bytes);
    } else if (field.number === 4 && field.wire === 0) {
      algorithm = field.value;
    } else if (field.number === 5 && field.wire === 0) {
      digits = field.value;
    } else if (field.number === 6 && field.wire === 0) {
      type = field.value;
    } else if (field.number === 7 && field.wire === 0) {
      entry.counter = field.value;
    }
  }
  const algo = algorithmOf(algorithm);
  if (algo.length > 0) {
    entry.algo = algo;
  }
  if (digits === DIGIT_COUNT_EIGHT) {
    entry.digits = 8;
  }
  if (type === OTP_TYPE_HOTP) {
    entry.type = 'hotp';
  }
  return entry;
}

/**
 * The original's `Preferences`-driven filter of the Google-style export: only TOTP and HOTP entries with
 * SHA1 and six digits can be carried by a migration payload.
 */
export function isGoogleAuthCompatible(entry: VaultEntryData): boolean {
  const type = entry.type;
  return (type === 'totp' || type === 'hotp')
    && entry.digits === DEFAULT_DIGITS
    && entry.algo === DEFAULT_ALGORITHM;
}

/**
 * What a scanned QR code holds: one entry for an `otpauth://` URI, the whole batch for a migration QR.
 * Throws a `GoogleAuthError` for anything else.
 */
export function parseQrText(text: string): VaultEntryData[] {
  const trimmed = text.trim();
  if (isMigrationUri(trimmed)) {
    return parseMigrationUri(trimmed).entries;
  }
  return [parseOtpauthUri(trimmed)];
}
