/**
 * The vault: one file in the app's files directory holding the whole database, plain or sealed
 * under a password (the Aegis file format). The store keeps the parsed file, the master key while
 * it is unlocked, and the db; every change writes the file back.
 *
 * Unlock is heavy (scrypt), so it is a plain synchronous call the Unlock screen runs off its first
 * frame; the file is small (a few KiB) and read synchronously.
 */

import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { VaultDb, VaultEntryData, VaultGroupData, parseVaultDb, serializeVaultDb } from './VaultEntry';
import {
  KEY_SIZE, PasswordSlot, ParsedVault, buildVaultFile, createBiometricSlot, createPasswordSlotAsync,
  decryptVaultDb, exportableSlots, parseVaultFile, unlockBiometricSlot, unlockSlotAsync, SCRYPT_N,
  SLOT_TYPE_BIOMETRIC, SLOT_TYPE_PASSWORD,
} from './Vault';
import { Prefs, AUTO_LOCK_ON_BACK_BUTTON, AUTO_LOCK_ON_MINIMIZE, AUTO_LOCK_ON_DEVICE_LOCK } from './Prefs';
import { BackupManager } from './BackupManager';
import { IconPacks } from './IconPacks';
import { Biometric } from './Biometric';
import { AuditLog, AuditEventType } from './AuditLog';

const DOMAIN = 0x0000;
const TAG = 'VaultStore';
const FILENAME = 'aegis.json';

export class VaultStore {
  private static instance: VaultStore | null = null;

  static getInstance(): VaultStore {
    if (VaultStore.instance === null) {
      VaultStore.instance = new VaultStore();
    }
    return VaultStore.instance;
  }

  private context: common.Context | null = null;
  private path: string = '';
  private file: ParsedVault | null = null;
  private masterKey: Uint8Array | null = null;
  private db: VaultDb | null = null;
  /** Bumped on every change; a screen compares it to know when to show its own edits. */
  private revision: number = 0;

  /** Read the vault file once. Safe to call from every screen's aboutToAppear. */
  init(context: common.Context): void {
    if (this.context !== null) {
      return;
    }
    this.context = context;
    Prefs.init(context);
    IconPacks.init(context);
    AuditLog.init(context);
    Biometric.init(context);
    // A backup location picked in an earlier run is usable again only after the grant is activated.
    BackupManager.activate();
    this.path = `${context.filesDir}/${FILENAME}`;
    try {
      if (fs.accessSync(this.path)) {
        const text = fs.readTextSync(this.path);
        this.file = parseVaultFile(text);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reading the vault failed: %{public}s', JSON.stringify(e));
      this.file = null;
    }
  }

  /** A vault exists on disk. */
  isSetUp(): boolean {
    return this.file !== null;
  }

  /** The vault asks for a password. */
  isEncrypted(): boolean {
    const f = this.file;
    return f !== null && f.encrypted && f.slots.length > 0;
  }

  isLocked(): boolean {
    return this.isSetUp() && this.isEncrypted() && this.masterKey === null;
  }

  isUnlocked(): boolean {
    return this.db !== null;
  }

  getRevision(): number {
    return this.revision;
  }

  /** The db; only valid while unlocked. */
  getDb(): VaultDb {
    if (this.db === null) {
      throw new Error('vault is locked');
    }
    return this.db;
  }

  getEntries(): VaultEntryData[] {
    return this.isUnlocked() ? this.getDb().entries : [];
  }

  getGroups(): VaultGroupData[] {
    return this.isUnlocked() ? this.getDb().groups : [];
  }

  getEntry(uuid: string): VaultEntryData | null {
    return this.isUnlocked() ? this.getDb().findEntry(uuid) : null;
  }

  /** Start a vault: an empty db sealed under `password` (empty = a plain vault). The scrypt runs on a worker. */
  async create(password: string): Promise<void> {
    this.db = new VaultDb();
    const master = randomBytes(KEY_SIZE);
    const slots: PasswordSlot[] = [];
    if (password.length > 0) {
      slots.push(await createPasswordSlotAsync(password, master, util.generateRandomUUID(true)));
      this.masterKey = master;
    } else {
      this.masterKey = null;
    }
    this.file = new ParsedVault();
    this.file.encrypted = slots.length > 0;
    this.file.slots = slots;
    this.revision++;
    this.writeFile();
    // The intro's vault creation goes through the original's saveAndBackupVault too: the vault is new
    // and nothing has backed it up, so the list says so from the first time it is shown.
    this.afterChange();
  }

  /** Unlock with the password (the scrypt runs on a worker). Returns false when it is wrong. */
  async unlock(password: string): Promise<boolean> {
    const f = this.file;
    if (f === null) {
      return false;
    }
    if (!f.encrypted) {
      try {
        this.db = parseVaultDb(f.dbRaw);
        this.revision++;
        AuditLog.getInstance().add(AuditEventType.VAULT_UNLOCKED);
        return true;
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'plain vault parse failed: %{public}s', JSON.stringify(e));
        return false;
      }
    }
    for (const slot of f.slots) {
      if (slot.type !== SLOT_TYPE_PASSWORD) {
        continue;
      }
      const key = await unlockSlotAsync(slot, password);
      if (key === null) {
        continue;
      }
      try {
        this.db = parseVaultDb(decryptVaultDb(f, key));
        this.masterKey = key;
        this.revision++;
        AuditLog.getInstance().add(AuditEventType.VAULT_UNLOCKED);
        return true;
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'vault decrypt failed: %{public}s', JSON.stringify(e));
      }
    }
    AuditLog.getInstance().add(AuditEventType.VAULT_UNLOCK_FAILED_PASSWORD);
    return false;
  }

  /** Unlock with the vault's biometric slot, after the system prompt. Returns false when it does not fit. */
  async unlockBiometric(): Promise<boolean> {
    const f = this.file;
    if (f === null || !f.encrypted) {
      return false;
    }
    const slot = f.slots.find((s) => s.type === SLOT_TYPE_BIOMETRIC);
    if (slot === undefined) {
      return false;
    }
    const ok = await Biometric.authenticate('Unlock Aegis');
    if (!ok) {
      AuditLog.getInstance().add(AuditEventType.VAULT_UNLOCK_FAILED_BIOMETRICS);
      return false;
    }
    const key = unlockBiometricSlot(slot, Biometric.deviceKey());
    if (key === null) {
      return false;
    }
    try {
      this.db = parseVaultDb(decryptVaultDb(f, key));
      this.masterKey = key;
      this.revision++;
      AuditLog.getInstance().add(AuditEventType.VAULT_UNLOCKED);
      return true;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'biometric vault decrypt failed: %{public}s', JSON.stringify(e));
      return false;
    }
  }

  /** A biometric credential is enrolled and the vault holds a biometric slot. */
  canUnlockWithBiometrics(): boolean {
    const f = this.file;
    return f !== null && f.encrypted && f.slots.some((s) => s.type === SLOT_TYPE_BIOMETRIC);
  }

  hasBiometricSlot(): boolean {
    const f = this.file;
    return f !== null && f.slots.some((s) => s.type === SLOT_TYPE_BIOMETRIC);
  }

  /** Add a biometric slot that seals the master key under the device key (after the user authenticates). */
  async addBiometricSlot(): Promise<boolean> {
    if (this.masterKey === null || this.file === null) {
      return false;
    }
    const ok = await Biometric.authenticate('Set up biometric unlock');
    if (!ok) {
      return false;
    }
    this.file.slots = this.file.slots.filter((s) => s.type !== SLOT_TYPE_BIOMETRIC);
    this.file.slots.push(createBiometricSlot(Biometric.deviceKey(), this.masterKey, util.generateRandomUUID(true)));
    this.revision++;
    this.writeFile();
    this.afterChange();
    return true;
  }

  /** Remove the biometric slot and the device key it used (the original's "remove the biometric slot"). */
  removeBiometricSlot(): void {
    if (this.file === null) {
      return;
    }
    this.file.slots = this.file.slots.filter((s) => s.type !== SLOT_TYPE_BIOMETRIC);
    Biometric.clearDeviceKey();
    this.revision++;
    this.writeFile();
    this.afterChange();
  }

  // ---- encryption, the password and the backup password ------------------------

  /** `pref_encryption`: the vault on disk is sealed by at least one password slot. */
  isEncryptionEnabled(): boolean {
    return this.isEncrypted();
  }

  /** Turn encryption on: seal the (plain) db under a fresh master key and a password the user chose. */
  async enableEncryption(password: string): Promise<boolean> {
    if (this.db === null || this.file === null || this.file.encrypted) {
      return false;
    }
    const master = randomBytes(KEY_SIZE);
    this.file.slots = [await createPasswordSlotAsync(password, master, util.generateRandomUUID(true))];
    this.file.encrypted = true;
    this.masterKey = master;
    this.revision++;
    this.writeFile();
    this.afterChange();
    return true;
  }

  /** Turn encryption off (the original's `disableEncryption`): the db is written plain again. */
  disableEncryption(): boolean {
    if (this.db === null || this.file === null) {
      return false;
    }
    this.file.slots = [];
    this.file.encrypted = false;
    this.masterKey = null;
    this.revision++;
    this.writeFile();
    this.afterChange();
    return true;
  }

  /** Replace the vault's password (the original's `SetPasswordListener`): only the regular password slot. */
  async changePassword(password: string): Promise<boolean> {
    if (this.masterKey === null || this.file === null) {
      return false;
    }
    const kept = this.file.slots.filter((s) => s.type !== SLOT_TYPE_PASSWORD || s.isBackup);
    kept.push(await createPasswordSlotAsync(password, this.masterKey, util.generateRandomUUID(true)));
    this.file.slots = kept;
    this.file.encrypted = true;
    this.revision++;
    this.writeFile();
    this.afterChange();
    return true;
  }

  /** A separate password for backups and exports is set (the original's `isBackupPasswordSet`). */
  hasBackupPassword(): boolean {
    const f = this.file;
    return f !== null && f.slots.some((s) => s.type === SLOT_TYPE_PASSWORD && s.isBackup);
  }

  /** Set (or replace) the backup password (the original's `SetBackupPasswordListener`). */
  async setBackupPassword(password: string): Promise<boolean> {
    if (this.masterKey === null || this.file === null) {
      return false;
    }
    const kept = this.file.slots.filter((s) => !(s.type === SLOT_TYPE_PASSWORD && s.isBackup));
    kept.push(await createPasswordSlotAsync(password, this.masterKey, util.generateRandomUUID(true), SCRYPT_N, true));
    this.file.slots = kept;
    this.revision++;
    this.writeFile();
    this.afterChange();
    return true;
  }

  /** Remove the backup password (the original's `pref_backup_password` turned off). */
  removeBackupPassword(): void {
    if (this.file === null) {
      return;
    }
    this.file.slots = this.file.slots.filter((s) => !(s.type === SLOT_TYPE_PASSWORD && s.isBackup));
    this.revision++;
    this.writeFile();
    this.afterChange();
  }

  /** The slots a backup or an export keeps (no biometric slot; the backup slots win when set). */
  getExportSlots(): PasswordSlot[] {
    return this.file !== null ? exportableSlots(this.file.slots) : [];
  }

  lock(): void {
    this.masterKey = null;
    this.db = null;
  }

  save(): void {
    if (this.db === null) {
      return;
    }
    this.revision++;
    this.writeFile();
    this.afterChange();
  }

  /**
   * What the original's `saveAndBackupVault` does after every change: an encrypted vault with automatic
   * backups set up is backed up now, and anything else leaves the list's reminder that the change is not
   * backed up. Called by every write, as the original calls it from every edit.
   */
  private afterChange(): void {
    const prefs = Prefs.getInstance();
    if (this.isEncrypted() && prefs.isBackupsEnabled() && prefs.getBackupsLocation().length > 0) {
      BackupManager.run(this.toFileText(true), Date.now());
      const result = prefs.getBuiltInBackupResult();
      if (result !== null && result.isSuccessful()) {
        AuditLog.getInstance().add(AuditEventType.VAULT_BACKUP_CREATED);
      }
    } else {
      prefs.setIsBackupReminderNeeded(true);
    }
  }

  /** The vault was written out (an export): the audit log's "Vault exported". */
  logExported(): void {
    AuditLog.getInstance().add(AuditEventType.VAULT_EXPORTED);
  }

  /** An entry was handed to another device (a transfer): the audit log's "Entry shared". */
  logEntryShared(uuid: string): void {
    AuditLog.getInstance().add(AuditEventType.ENTRY_SHARED, uuid);
  }

  // ---- auto-lock -------------------------------------------------------------

  /**
   * The original only auto-locks a vault that is encrypted, and only for the triggers the user turned
   * on (`VaultManager.isAutoLockEnabled`). `pref_auto_lock_mask`'s default is the back button and the
   * device locking.
   */
  private autoLockOn(type: number): boolean {
    return this.isEncrypted() && this.masterKey !== null && Prefs.getInstance().isAutoLockTypeEnabled(type);
  }

  shouldLockOnBack(): boolean {
    return this.autoLockOn(AUTO_LOCK_ON_BACK_BUTTON);
  }

  shouldLockOnMinimize(): boolean {
    return this.autoLockOn(AUTO_LOCK_ON_MINIMIZE);
  }

  shouldLockOnDeviceLock(): boolean {
    return this.autoLockOn(AUTO_LOCK_ON_DEVICE_LOCK);
  }

  deleteEntries(uuids: string[]): void {
    const db = this.getDb();
    db.entries = db.entries.filter((e) => !uuids.includes(e.uuid));
    this.save();
  }

  /** The original's `wipeContents`: every entry and group goes (the import screen's Wipe vault contents). */
  wipeContents(): void {
    const db = this.getDb();
    db.entries = [];
    db.groups = [];
    this.save();
  }

  /** The same account is already in the vault: the original compares the issuer and the secret. */
  isDuplicate(entry: VaultEntryData): boolean {
    return this.getDb().entries.some((e) => e.issuer === entry.issuer && e.secret === entry.secret);
  }

  /**
   * Add imported entries, and the groups they came with: the original's `ImportEntriesActivity.saveAndFinish`.
   * A group an entry refers to is added unless the vault already knows a group with that name, in which case
   * the entry is rewritten to point at the existing one; a duplicate of an entry the vault holds gets a fresh
   * uuid and is added anyway.
   */
  importEntries(entries: VaultEntryData[], importedGroups: VaultGroupData[]): void {
    const db = this.getDb();
    const selectedGroups: string[] = [];
    for (const entry of entries) {
      for (const g of entry.groups) {
        if (!selectedGroups.includes(g)) {
          selectedGroups.push(g);
        }
      }
    }
    for (const group of importedGroups) {
      if (!selectedGroups.includes(group.uuid)) {
        continue;
      }
      if (db.findGroup(group.uuid) !== null) {
        continue;
      }
      const existing = this.findGroupByName(group.name);
      if (existing === null) {
        db.groups.push(group.copy());
      } else {
        for (const entry of entries) {
          if (entry.groups.includes(group.uuid)) {
            entry.groups = entry.groups.filter((g) => g !== group.uuid).concat([existing.uuid]);
          }
        }
      }
    }
    for (const entry of entries) {
      const e = entry.copy();
      if (this.isDuplicate(e)) {
        e.uuid = util.generateRandomUUID(true);
      }
      if (db.findEntry(e.uuid) !== null) {
        e.uuid = util.generateRandomUUID(true);
      }
      e.groups = e.groups.filter((g) => db.findGroup(g) !== null);
      db.entries.push(e);
    }
    this.save();
  }

  // ---- groups -----------------------------------------------------------------

  findGroupByName(name: string): VaultGroupData | null {
    for (const g of this.getDb().groups) {
      if (g.name === name) {
        return g;
      }
    }
    return null;
  }

  /** The groups at least one entry belongs to, the original's `getUsedGroups`. */
  getUsedGroups(): VaultGroupData[] {
    return this.getDb().groups.filter((g) => this.getDb().entries.some((e) => e.groups.includes(g.uuid)));
  }

  /** The groups no entry belongs to, what the groups screen's "Delete unused groups" removes. */
  getUnusedGroups(): VaultGroupData[] {
    return this.getDb().groups.filter((g) => !this.getDb().entries.some((e) => e.groups.includes(g.uuid)));
  }

  newGroup(name: string): VaultGroupData {
    const group = new VaultGroupData();
    group.uuid = util.generateRandomUUID(true);
    group.name = name;
    return group;
  }

  /** Add a group that no entry refers to yet (the editor's and the assign dialog's "new group"). */
  addGroup(group: VaultGroupData): void {
    this.getDb().groups.push(group);
    this.save();
  }

  /** The groups screen's Save: the whole list, in the order the user arranged it. */
  replaceGroups(groups: VaultGroupData[]): void {
    this.getDb().groups = groups;
    this.save();
  }

  /** Removing a group takes it off every entry, which the original's "Remove group" says it will. */
  removeGroup(uuid: string): void {
    const db = this.getDb();
    db.groups = db.groups.filter((g) => g.uuid !== uuid);
    for (const entry of db.entries) {
      entry.groups = entry.groups.filter((g) => g !== uuid);
    }
    this.save();
  }

  /** The assign dialogs: the selected entries go into `groups` and leave every other group. */
  setEntryGroups(uuids: string[], groups: string[]): void {
    const db = this.getDb();
    for (const uuid of uuids) {
      const entry = db.findEntry(uuid);
      if (entry !== null) {
        entry.groups = groups.slice();
      }
    }
    this.save();
  }

  /** The whole vault as the text a backup or an export writes. */
  toFileText(encrypt: boolean): string {
    const slots = this.getExportSlots();
    const key = encrypt && this.isEncrypted() ? this.masterKey : null;
    return buildVaultFile(serializeVaultDb(this.getDb()), key !== null ? slots : [], key);
  }

  /** The slots of the vault on disk (an export of an encrypted vault keeps them). */
  getSlots(): PasswordSlot[] {
    return this.file !== null ? this.file.slots : [];
  }

  setFavorite(uuid: string, favorite: boolean): void {
    const entry = this.getDb().findEntry(uuid);
    if (entry !== null) {
      entry.favorite = favorite;
      this.save();
    }
  }

  /** Count a use: the plain tap that copies a code. */
  markUsed(uuid: string, nowMs: number): void {
    const entry = this.getDb().findEntry(uuid);
    if (entry !== null) {
      entry.usageCount = entry.usageCount + 1;
      entry.lastUsedTimestamp = nowMs;
      this.save();
    }
  }

  /** The editor's "Reset usage count": the entry's usage count goes back to zero. */
  resetUsageCount(uuid: string): void {
    const entry = this.getDb().findEntry(uuid);
    if (entry !== null) {
      entry.usageCount = 0;
      entry.lastUsedTimestamp = 0;
      this.save();
    }
  }

  newEntry(): VaultEntryData {
    const e = new VaultEntryData();
    e.uuid = util.generateRandomUUID(true);
    return e;
  }

  put(entry: VaultEntryData): void {
    const db = this.getDb();
    const existing = db.findEntry(entry.uuid);
    if (existing === null) {
      db.entries.push(entry);
    } else {
      const i = db.entries.indexOf(existing);
      db.entries[i] = entry;
    }
    this.save();
  }

  private writeFile(): void {
    const slots = this.file !== null ? this.file.slots : [];
    const text = buildVaultFile(serializeVaultDb(this.getDb()), slots, this.isEncrypted() ? this.masterKey : null);
    try {
      const file = fs.openSync(this.path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, text);
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writing the vault failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
    // What is on disk is now the truth: the db's nonce and tag are fresh with every save, so a
    // later unlock must read them from the file's own header and not from the one it replaced.
    this.file = parseVaultFile(text);
  }
}

function randomBytes(length: number): Uint8Array {
  const out = new Uint8Array(length);
  const blob = cryptoFramework.createRandom().generateRandomSync(length);
  out.set(new Uint8Array(blob.data));
  return out;
}
