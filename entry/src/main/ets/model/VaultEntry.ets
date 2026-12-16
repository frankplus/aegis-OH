/**
 * The vault's `db` object: its accounts and groups, read and written as the original's
 * `VaultEntry`/`VaultGroup` do, so the file goes both ways.
 *
 *   { "version": 3, "entries": [ ... ], "groups": [ ... ], "icons_optimized": true }
 *
 * An entry: { "type", "uuid", "name", "issuer", "note", "favorite", "icon", "icon_mime",
 *             "icon_hash", "info": { "secret"(base32), "algo", "digits", "period"|"counter" },
 *             "groups": [ group uuid ] }. A v1 file has only "version" and "entries".
 */

import { base32Decode } from './Bytes';
import { hotpCode, totpCode, steamCode } from './Otp';

export class VaultEntryData {
  uuid: string = '';
  name: string = '';
  issuer: string = '';
  note: string = '';
  favorite: boolean = false;
  type: string = 'totp';
  secret: string = '';
  algo: string = 'SHA1';
  digits: number = 6;
  period: number = 30;
  counter: number = 0;
  icon: string = '';
  iconMime: string = '';
  iconHash: string = '';
  groups: string[] = [];
  usageCount: number = 0;
  lastUsedTimestamp: number = 0;

  copy(): VaultEntryData {
    const e = new VaultEntryData();
    e.uuid = this.uuid;
    e.name = this.name;
    e.issuer = this.issuer;
    e.note = this.note;
    e.favorite = this.favorite;
    e.type = this.type;
    e.secret = this.secret;
    e.algo = this.algo;
    e.digits = this.digits;
    e.period = this.period;
    e.counter = this.counter;
    e.icon = this.icon;
    e.iconMime = this.iconMime;
    e.iconHash = this.iconHash;
    e.groups = this.groups.slice();
    e.usageCount = this.usageCount;
    e.lastUsedTimestamp = this.lastUsedTimestamp;
    return e;
  }
}

export class VaultGroupData {
  uuid: string = '';
  name: string = '';

  copy(): VaultGroupData {
    const g = new VaultGroupData();
    g.uuid = this.uuid;
    g.name = this.name;
    return g;
  }
}

export class VaultDb {
  version: number = 3;
  iconsOptimized: boolean = true;
  entries: VaultEntryData[] = [];
  groups: VaultGroupData[] = [];

  findEntry(uuid: string): VaultEntryData | null {
    for (const e of this.entries) {
      if (e.uuid === uuid) {
        return e;
      }
    }
    return null;
  }

  findGroup(uuid: string): VaultGroupData | null {
    for (const g of this.groups) {
      if (g.uuid === uuid) {
        return g;
      }
    }
    return null;
  }
}

function asObject(value: Object | undefined): Record<string, Object> | null {
  if (value === undefined || value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function str(o: Record<string, Object>, key: string, def: string): string {
  const v = o[key];
  return typeof v === 'string' ? v : def;
}

function num(o: Record<string, Object>, key: string, def: number): number {
  const v = o[key];
  return typeof v === 'number' ? v : def;
}

function bool(o: Record<string, Object>, key: string, def: boolean): boolean {
  const v = o[key];
  return typeof v === 'boolean' ? v : def;
}

/** Parse the vault's db text into entries and groups. Throws on a shape it cannot read. */
export function parseVaultDb(jsonText: string): VaultDb {
  const db = new VaultDb();
  const root = JSON.parse(jsonText) as Record<string, Object>;
  db.version = num(root, 'version', 1);
  db.iconsOptimized = bool(root, 'icons_optimized', true);

  const groupsRaw = root['groups'];
  if (Array.isArray(groupsRaw)) {
    for (const g of groupsRaw as Object[]) {
      const go = asObject(g);
      if (go == null) {
        continue;
      }
      const group = new VaultGroupData();
      group.uuid = str(go, 'uuid', '');
      group.name = str(go, 'name', '');
      db.groups.push(group);
    }
  }

  const entriesRaw = root['entries'];
  if (!Array.isArray(entriesRaw)) {
    throw new Error('vault db has no entries');
  }
  for (const e of entriesRaw as Object[]) {
    const eo = asObject(e);
    if (eo == null) {
      continue;
    }
    const entry = new VaultEntryData();
    entry.type = str(eo, 'type', 'totp');
    entry.uuid = str(eo, 'uuid', '');
    entry.name = str(eo, 'name', '');
    entry.issuer = str(eo, 'issuer', '');
    entry.note = str(eo, 'note', '');
    entry.favorite = bool(eo, 'favorite', false);
    const info = asObject(eo['info']);
    if (info != null) {
      entry.secret = str(info, 'secret', '');
      entry.algo = str(info, 'algo', 'SHA1');
      entry.digits = num(info, 'digits', 6);
      entry.period = num(info, 'period', 30);
      entry.counter = num(info, 'counter', 0);
    }
    const icon = eo['icon'];
    if (typeof icon === 'string') {
      entry.icon = icon;
      entry.iconMime = str(eo, 'icon_mime', '');
      entry.iconHash = str(eo, 'icon_hash', '');
    }
    const groups = eo['groups'];
    if (Array.isArray(groups)) {
      for (const g of groups as Object[]) {
        if (typeof g === 'string') {
          entry.groups.push(g);
        }
      }
    }
    db.entries.push(entry);
  }
  return db;
}

class InfoJson {
  secret: string = '';
  algo: string = '';
  digits: number = 6;
  period?: number;
  counter?: number;
}

class EntryJson {
  type: string = '';
  uuid: string = '';
  name: string = '';
  issuer: string = '';
  note: string = '';
  favorite: boolean = false;
  icon: string | null = null;
  icon_mime?: string;
  icon_hash?: string;
  info: InfoJson = new InfoJson();
  groups: string[] = [];
}

class GroupJson {
  uuid: string = '';
  name: string = '';
}

class VaultDbJson {
  version: number = 3;
  entries: EntryJson[] = [];
  groups: GroupJson[] = [];
  icons_optimized: boolean = true;
}

/** The db as the original writes it (the field order and names are theirs). */
export function serializeVaultDb(db: VaultDb): string {
  const root = new VaultDbJson();
  root.icons_optimized = db.iconsOptimized;
  for (const e of db.entries) {
    const eo = new EntryJson();
    eo.type = e.type;
    eo.uuid = e.uuid;
    eo.name = e.name;
    eo.issuer = e.issuer;
    eo.note = e.note;
    eo.favorite = e.favorite;
    if (e.icon.length > 0) {
      eo.icon = e.icon;
      eo.icon_mime = e.iconMime;
      eo.icon_hash = e.iconHash;
    } else {
      eo.icon = null;
    }
    eo.info.secret = e.secret;
    eo.info.algo = e.algo;
    eo.info.digits = e.digits;
    if (e.type === 'hotp') {
      eo.info.counter = e.counter;
    } else if (e.type === 'totp' || e.type === 'steam') {
      eo.info.period = e.period;
    }
    eo.groups = e.groups.slice();
    root.entries.push(eo);
  }
  for (const g of db.groups) {
    const go = new GroupJson();
    go.uuid = g.uuid;
    go.name = g.name;
    root.groups.push(go);
  }
  return JSON.stringify(root, null, 4);
}

/** The code as a screen shows it: digits in groups of `groupSize` (the original's default is 3). */
export function formatCode(code: string, groupSize: number): string {
  if (groupSize <= 0 || code.length <= groupSize) {
    return code;
  }
  let out = '';
  for (let i = 0; i < code.length; i++) {
    if (i > 0 && i % groupSize === 0) {
      out += ' ';
    }
    out += code.charAt(i);
  }
  return out;
}

/** The code an entry shows at `nowMs`, or an empty string when its secret cannot be read. */
export function entryCode(entry: VaultEntryData, nowMs: number): string {
  if (entry.secret.length === 0) {
    return '';
  }
  try {
    const secret = base32Decode(entry.secret);
    if (secret.length === 0) {
      return '';
    }
    const algo = entry.algo;
    const digits = entry.digits;
    if (entry.type === 'hotp') {
      return hotpCode(secret, algo, digits, entry.counter);
    }
    const seconds = Math.floor(nowMs / 1000);
    if (entry.type === 'steam') {
      return steamCode(secret, algo, digits, entry.period, seconds);
    }
    return totpCode(secret, algo, digits, entry.period, seconds);
  } catch (e) {
    return '';
  }
}
