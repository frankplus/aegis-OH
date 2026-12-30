/**
 * The icon packs, the original's `icons` package: the packs a user installed live under
 * `<files>/icons/<pack uuid>/<version>/`, each with a `pack.json` naming the pack and listing its icons,
 * and one file per icon next to it.
 *
 *   { "uuid": "…", "name": "Simple Icons", "version": 1,
 *     "icons": [ { "filename": "svg/deno.svg", "name": "Deno", "category": "…", "issuer": ["deno"] } ] }
 *
 * The pack a screen opens first is the one with the smallest name, as the original's `AssignIconsActivity`
 * picks it, and an entry's issuer decides which icons that pack suggests for it.
 *
 * An icon a user assigned to an entry is kept in the entry itself (the vault format's `icon`,
 * `icon_mime` and `icon_hash`), not as a reference to the pack: the pack can be removed afterwards.
 */

import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { zlib } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { hexEncode } from './Bytes';
import { base64Encode } from './Base64';
import { VaultEntryData } from './VaultEntry';

const DOMAIN = 0x0000;
const TAG = 'IconPacks';
const PACK_DEF = 'pack.json';

/** The original's `IconType`. */
export enum IconType {
  INVALID = 0,
  SVG = 1,
  PNG = 2,
  JPEG = 3,
}

export function iconTypeOfFile(name: string): IconType {
  const dot = name.lastIndexOf('.');
  const ext = dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  if (ext === 'svg') {
    return IconType.SVG;
  }
  if (ext === 'png') {
    return IconType.PNG;
  }
  if (ext === 'jpg' || ext === 'jpeg') {
    return IconType.JPEG;
  }
  return IconType.INVALID;
}

export function iconMimeType(type: IconType): string {
  if (type === IconType.SVG) {
    return 'image/svg+xml';
  }
  if (type === IconType.PNG) {
    return 'image/png';
  }
  if (type === IconType.JPEG) {
    return 'image/jpeg';
  }
  return '';
}

/** One icon of a pack. */
export class PackIcon {
  relFilename: string = '';
  name: string = '';
  category: string = '';
  issuers: string[] = [];

  type(): IconType {
    return iconTypeOfFile(this.relFilename);
  }
}

/** One installed pack. */
export class IconPack {
  uuid: string = '';
  name: string = '';
  version: number = 0;
  /** The directory the pack's icons live in. */
  dir: string = '';
  icons: PackIcon[] = [];

  iconPath(icon: PackIcon): string {
    return `${this.dir}/${icon.relFilename}`;
  }
}

function optString(o: Record<string, Object>, key: string): string {
  const v = o[key];
  return typeof v === 'string' ? v : '';
}

function parsePack(text: string, dir: string): IconPack | null {
  let root: Record<string, Object>;
  try {
    root = JSON.parse(text) as Record<string, Object>;
  } catch (e) {
    hilog.error(DOMAIN, TAG, 'a pack.json could not be read: %{public}s', JSON.stringify(e));
    return null;
  }
  const pack = new IconPack();
  pack.uuid = optString(root, 'uuid');
  pack.name = optString(root, 'name');
  const version = root['version'];
  pack.version = typeof version === 'number' ? version : 0;
  pack.dir = dir;
  const icons = root['icons'];
  if (Array.isArray(icons)) {
    for (const raw of icons as Object[]) {
      if (raw === null || typeof raw !== 'object' || Array.isArray(raw)) {
        continue;
      }
      const io = raw as Record<string, Object>;
      const icon = new PackIcon();
      icon.relFilename = optString(io, 'filename');
      icon.name = optString(io, 'name');
      if (icon.name.length === 0) {
        const base = icon.relFilename.substring(icon.relFilename.lastIndexOf('/') + 1);
        const dot = base.lastIndexOf('.');
        icon.name = dot >= 0 ? base.substring(0, dot) : base;
      }
      const category = io['category'];
      icon.category = typeof category === 'string' ? category : '';
      const issuers = io['issuer'];
      if (Array.isArray(issuers)) {
        for (const s of issuers as Object[]) {
          if (typeof s === 'string') {
            icon.issuers.push(s);
          }
        }
      }
      if (icon.relFilename.length > 0) {
        pack.icons.push(icon);
      }
    }
  }
  return pack;
}

/** The pack's icons suggested for an issuer: the original's `IconPack.getSuggestedIcons`. */
export function suggestedIcons(pack: IconPack, issuer: string): PackIcon[] {
  if (issuer.length === 0) {
    return [];
  }
  const lower = issuer.toLowerCase();
  const normal: PackIcon[] = [];
  const inverse: PackIcon[] = [];
  for (const icon of pack.icons) {
    let normalMatch = false;
    let inverseMatch = false;
    for (const candidate of icon.issuers) {
      const lowerIcon = candidate.toLowerCase();
      if (lowerIcon.includes(lower)) {
        normalMatch = true;
        break;
      }
      if (lower.includes(lowerIcon)) {
        inverseMatch = true;
      }
    }
    if (normalMatch) {
      normal.push(icon);
    } else if (inverseMatch) {
      inverse.push(icon);
    }
  }
  return normal.concat(inverse);
}

/**
 * The installed icon packs, read from the app's `icons` directory once. A screen reads them through
 * `getPacks()`; `rescan()` reads the directory again (a pack may have been installed since).
 */
export class IconPacks {
  private static packs: IconPack[] = [];
  private static baseDir: string = '';

  static init(context: common.Context): void {
    if (IconPacks.baseDir.length > 0) {
      return;
    }
    IconPacks.baseDir = `${context.filesDir}/icons`;
    IconPacks.installBundled(context);
    IconPacks.rescan();
  }

  /**
   * The pack the app ships with: `resources/rawfile/default_icons.json` holds a small pack (the icons and
   * their issuer names), and it is written into the icon directory the first time the app starts, so the
   * icon chooser has something to show before the user installs a pack of their own (the Icon packs
   * settings screen). The original ships no pack and its icon chooser has nothing to show until one is
   * imported; this is the port's one deliberate difference, and it only adds a pack.
   */
  private static installBundled(context: common.Context): void {
    const uuid = '3f2a1c40-8b7d-4c2e-9a1f-6d5e4b3a2c10';
    const version = 1;
    const dir = `${IconPacks.baseDir}/${uuid}/${version}`;
    try {
      if (fs.accessSync(dir)) {
        return;
      }
    } catch (e) {
      // not installed yet
    }
    try {
      const bytes = context.resourceManager.getRawFileContentSync('default_icons.json');
      const root = JSON.parse(new util.TextDecoder().decodeToString(bytes)) as Record<string, Object>;
      const icons = root['icons'];
      if (!Array.isArray(icons)) {
        return;
      }
      fs.mkdirSync(dir, true);
      const def: Record<string, Object>[] = [];
      for (const raw of icons as Object[]) {
        if (raw === null || typeof raw !== 'object' || Array.isArray(raw)) {
          continue;
        }
        const io = raw as Record<string, Object>;
        const filename = typeof io['filename'] === 'string' ? io['filename'] as string : '';
        const svg = typeof io['svg'] === 'string' ? io['svg'] as string : '';
        if (filename.length === 0 || svg.length === 0) {
          continue;
        }
        const file = fs.openSync(`${dir}/${filename}`,
          fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
        try {
          fs.writeSync(file.fd, svg);
        } finally {
          fs.closeSync(file);
        }
        def.push({ 'filename': filename, 'name': io['name'], 'category': io['category'], 'issuer': io['issuer'] });
      }
      const packFile = fs.openSync(`${dir}/${PACK_DEF}`,
        fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(packFile.fd, JSON.stringify({
          'uuid': uuid, 'name': root['name'], 'version': version, 'icons': def,
        }));
      } finally {
        fs.closeSync(packFile);
      }
      hilog.info(DOMAIN, TAG, 'the bundled icon pack was installed');
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the bundled icon pack could not be installed: %{public}s', JSON.stringify(e));
    }
  }

  static rescan(): void {
    const packs: IconPack[] = [];
    if (IconPacks.baseDir.length === 0) {
      IconPacks.packs = packs;
      return;
    }
    let dirs: string[] = [];
    try {
      if (fs.accessSync(IconPacks.baseDir)) {
        dirs = fs.listFileSync(IconPacks.baseDir);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reading the icon directory failed: %{public}s', JSON.stringify(e));
    }
    for (const uuid of dirs) {
      const packDir = `${IconPacks.baseDir}/${uuid}`;
      const versionDir = IconPacks.latestVersionDir(packDir);
      if (versionDir.length === 0) {
        continue;
      }
      try {
        const pack = parsePack(fs.readTextSync(`${versionDir}/${PACK_DEF}`), versionDir);
        if (pack === null) {
          continue;
        }
        if (pack.uuid !== uuid || `${pack.version}` !== versionDir.substring(versionDir.lastIndexOf('/') + 1)) {
          continue;
        }
        packs.push(pack);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'the pack %{public}s could not be read: %{public}s', uuid, JSON.stringify(e));
      }
    }
    packs.sort((a, b) => (a.name < b.name ? -1 : (a.name > b.name ? 1 : 0)));
    IconPacks.packs = packs;
  }

  private static latestVersionDir(packDir: string): string {
    let best = '';
    let bestVersion = -1;
    let entries: string[] = [];
    try {
      entries = fs.listFileSync(packDir);
    } catch (e) {
      return '';
    }
    for (const name of entries) {
      const version = Number.parseInt(name, 10);
      if (Number.isNaN(version)) {
        continue;
      }
      if (bestVersion === -1 || version > bestVersion) {
        bestVersion = version;
        best = name;
      }
    }
    return best.length > 0 ? `${packDir}/${best}` : '';
  }

  static getPacks(): IconPack[] {
    return IconPacks.packs;
  }

  static hasPack(): boolean {
    return IconPacks.packs.length > 0;
  }

  /** The pack the chooser opens on: the one whose name comes first, as the original picks it. */
  static getDefaultPack(): IconPack | null {
    return IconPacks.packs.length > 0 ? IconPacks.packs[0] : null;
  }

  /**
   * Import an icon pack from a ZIP (the original's `IconPackManager.importPack`): the ZIP holds a
   * `pack.json` at its root and one file per icon under it. Extracted under `<icons>/<uuid>/<version>/`.
   * Refuses a pack that is already installed (same uuid), as the original's `IconPackExistsException`.
   */
  static async importPack(zipPath: string): Promise<ImportPackResult> {
    const result = new ImportPackResult();
    const tmp = `${IconPacks.baseDir}/.import`;
    try {
      IconPacks.removeDir(tmp);
      fs.mkdirSync(tmp, true);
      await zlib.decompressFile(zipPath, tmp);
      const defText: string = await fs.readText(`${tmp}/${PACK_DEF}`);
      const pack = parsePack(defText, tmp);
      if (pack === null || pack.uuid.length === 0 || pack.version <= 0) {
        result.status = 'error';
        return result;
      }
      const existing = IconPacks.packs.find((p) => p.uuid === pack.uuid);
      if (existing !== undefined) {
        result.status = 'exists';
        result.existing = existing;
        return result;
      }
      const packDir = `${IconPacks.baseDir}/${pack.uuid}/${pack.version}`;
      if (fs.accessSync(packDir)) {
        result.status = 'exists';
        result.existing = IconPacks.packs.find((p) => p.uuid === pack.uuid) ?? null;
        return result;
      }
      fs.mkdirSync(`${IconPacks.baseDir}/${pack.uuid}`, true);
      IconPacks.copyDir(tmp, packDir);
      result.status = 'ok';
      IconPacks.rescan();
      result.pack = IconPacks.packs.find((p) => p.uuid === pack.uuid) ?? null;
      return result;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'importing a pack failed: %{public}s', JSON.stringify(e));
      result.status = 'error';
      return result;
    } finally {
      IconPacks.removeDir(tmp);
    }
  }

  /** Remove an installed pack (the original's `IconPackManager.removeIconPack`): its version directory goes. */
  static removePack(pack: IconPack): boolean {
    try {
      IconPacks.removeDir(pack.dir);
      const parent = pack.dir.substring(0, pack.dir.lastIndexOf('/'));
      try {
        if (fs.accessSync(parent) && fs.listFileSync(parent).length === 0) {
          fs.rmdirSync(parent);
        }
      } catch (e) {
        // an empty parent directory left behind is harmless
      }
      IconPacks.rescan();
      return true;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'removing a pack failed: %{public}s', JSON.stringify(e));
      return false;
    }
  }

  private static removeDir(path: string): void {
    try {
      if (!fs.accessSync(path)) {
        return;
      }
      const stat = fs.statSync(path);
      if (!stat.isDirectory()) {
        fs.unlinkSync(path);
        return;
      }
      for (const name of fs.listFileSync(path)) {
        IconPacks.removeDir(`${path}/${name}`);
      }
      fs.rmdirSync(path);
    } catch (e) {
      // not there, or being used elsewhere: leave it
    }
  }

  private static copyDir(from: string, to: string): void {
    fs.mkdirSync(to, true);
    for (const name of fs.listFileSync(from)) {
      const src = `${from}/${name}`;
      const dst = `${to}/${name}`;
      const stat = fs.statSync(src);
      if (stat.isDirectory()) {
        IconPacks.copyDir(src, dst);
      } else {
        const bytes = readIconBytes(src);
        const file = fs.openSync(dst, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
        try {
          fs.writeSync(file.fd, bytes);
        } finally {
          fs.closeSync(file);
        }
      }
    }
  }
}

/** What importing a pack did (the original's `ImportIconPackTask` result and its exceptions). */
export class ImportPackResult {
  /** 'ok' | 'exists' | 'error' */
  status: string = 'error';
  pack: IconPack | null = null;
  /** The pack already installed that made the import fail with 'exists'. */
  existing: IconPack | null = null;
}

/** The bytes of an icon file. Throws when it cannot be read. */
export function readIconBytes(path: string): Uint8Array {
  const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
  try {
    const stat = fs.statSync(file.fd);
    const buffer = new ArrayBuffer(stat.size);
    fs.readSync(file.fd, buffer);
    return new Uint8Array(buffer);
  } finally {
    fs.closeSync(file);
  }
}

/** The original's `VaultEntryIcon.generateHash`: SHA-256 over the MIME type and then the icon's bytes. */
export function iconHash(bytes: Uint8Array, type: IconType): string {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: new util.TextEncoder().encodeInto(iconMimeType(type)) });
  md.updateSync({ data: bytes });
  return hexEncode(new Uint8Array(md.digestSync().data));
}

/** Assign a pack's icon to an entry, as the original's `AssignIconsActivity` does on Save. */
export function assignIcon(entry: VaultEntryData, pack: IconPack, icon: PackIcon): boolean {
  const type = icon.type();
  if (type === IconType.INVALID) {
    return false;
  }
  try {
    const bytes = readIconBytes(pack.iconPath(icon));
    entry.icon = base64Encode(bytes);
    entry.iconMime = iconMimeType(type);
    entry.iconHash = iconHash(bytes, type);
    return true;
  } catch (e) {
    hilog.error(DOMAIN, TAG, 'an icon could not be read: %{public}s', JSON.stringify(e));
    return false;
  }
}

/** The original's "Restore default icon": the entry goes back to having no icon of its own. */
export function clearIcon(entry: VaultEntryData): void {
  entry.icon = '';
  entry.iconMime = '';
  entry.iconHash = '';
}
