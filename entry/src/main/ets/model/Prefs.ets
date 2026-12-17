/**
 * The app's preferences, the original's `Preferences.java`: one key-value file behind every setting the
 * settings screens show and the backup reminder reads. Every key keeps the original's name, so the two
 * apps talk about the same things (pref_backups, pref_backups_location, pref_backups_versions, ...).
 *
 * Open once, through `Prefs.init(context)`, and read and write through the instance: `@kit.ArkData`
 * refuses a second handle on the same file.
 */

import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SEARCH_IN_ISSUER, SEARCH_IN_NAME } from './Sort';

const DOMAIN = 0x0000;
const TAG = 'Prefs';
const STORE_NAME = 'aegis_prefs';

/** How backups are written: a new file per backup, or one file that is overwritten (the original's enum). */
export enum BackupStrategy {
  UNDEFINED = 0,
  MULTIPLE_BACKUPS = 1,
  SINGLE_BACKUP = 2,
}

/** What the last built-in backup did: when, and the error when it failed. */
export class BackupResult {
  time: number = 0;
  error: string = '';

  static fromJson(text: string): BackupResult | null {
    try {
      const o = JSON.parse(text) as Record<string, Object>;
      const r = new BackupResult();
      r.time = typeof o['time'] === 'number' ? o['time'] as number : 0;
      r.error = typeof o['error'] === 'string' ? o['error'] as string : '';
      return r;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'a backup result could not be read: %{public}s', JSON.stringify(e));
      return null;
    }
  }

  toJson(): string {
    return JSON.stringify({ time: this.time, error: this.error });
  }

  isSuccessful(): boolean {
    return this.error.length === 0;
  }
}

export class Prefs {
  private static instance: Prefs | null = null;
  private store: preferences.Preferences | null = null;

  static init(context: common.Context): void {
    const p = Prefs.getInstance();
    if (p.store !== null) {
      return;
    }
    try {
      p.store = preferences.getPreferencesSync(context, { name: STORE_NAME });
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'opening the preferences failed: %{public}s', JSON.stringify(e));
    }
  }

  static getInstance(): Prefs {
    if (Prefs.instance === null) {
      Prefs.instance = new Prefs();
    }
    return Prefs.instance;
  }

  private getBool(key: string, def: boolean): boolean {
    try {
      return this.store !== null ? this.store.getSync(key, def) as boolean : def;
    } catch (e) {
      return def;
    }
  }

  private setBool(key: string, value: boolean): void {
    this.put(key, value);
  }

  private getNum(key: string, def: number): number {
    try {
      return this.store !== null ? this.store.getSync(key, def) as number : def;
    } catch (e) {
      return def;
    }
  }

  private getText(key: string, def: string): string {
    try {
      return this.store !== null ? this.store.getSync(key, def) as string : def;
    } catch (e) {
      return def;
    }
  }

  private put(key: string, value: boolean | number | string): void {
    if (this.store === null) {
      return;
    }
    try {
      this.store.putSync(key, value);
      this.store.flush();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writing %{public}s failed: %{public}s', key, JSON.stringify(e));
    }
  }

  // ---- automatic backups -----------------------------------------------------

  /** `pref_backups`: automatic backups are on. Only encrypted vaults can be backed up. */
  isBackupsEnabled(): boolean {
    return this.getBool('pref_backups', false);
  }

  setBackupsEnabled(enabled: boolean): void {
    this.setBool('pref_backups', enabled);
    this.setBuiltInBackupResult(null);
  }

  /** `pref_backup_reminder`: the list reminds the user that changes are not backed up. On by default. */
  isBackupReminderEnabled(): boolean {
    return this.getBool('pref_backup_reminder', true);
  }

  setIsBackupReminderEnabled(enabled: boolean): void {
    this.setBool('pref_backup_reminder', enabled);
  }

  /** `pref_backups_location`: the folder (many versions) or the file (a single backup) backups go to. */
  getBackupsLocation(): string {
    return this.getText('pref_backups_location', '');
  }

  setBackupsLocation(location: string): void {
    this.put('pref_backups_location', location);
  }

  /** `pref_backups_versions`: how many backups to keep (the original's default is 5). */
  getBackupsVersionCount(): number {
    return this.getNum('pref_backups_versions', 5);
  }

  setBackupsVersionCount(versions: number): void {
    this.put('pref_backups_versions', versions);
  }

  /** The original's -1: keep an infinite number of versions. */
  static readonly BACKUPS_VERSIONS_INFINITE: number = -1;

  /**
   * The strategy is what the user chose in the dialog. The original derives it from the kind of location
   * that was picked (a tree URI is a folder, a document URI is one file), which this platform cannot do:
   * its picker has no folder mode for an app (`DocumentSelectMode.FOLDER` is a 2-in-1 feature and returns
   * nothing on a phone), and a write next to a picked file is refused. So the location is always one file
   * the user picked, and the strategy is the user's own choice.
   */
  getBackupVersioningStrategy(): BackupStrategy {
    const stored = this.getNum('pref_backups_strategy', BackupStrategy.UNDEFINED);
    if (stored === BackupStrategy.MULTIPLE_BACKUPS || stored === BackupStrategy.SINGLE_BACKUP) {
      return stored;
    }
    return BackupStrategy.UNDEFINED;
  }

  setBackupVersioningStrategy(strategy: BackupStrategy): void {
    this.put('pref_backups_strategy', strategy);
  }

  /** `pref_backups_result_builtin`. */
  getBuiltInBackupResult(): BackupResult | null {
    const text = this.getText('pref_backups_result_builtin', '');
    return text.length > 0 ? BackupResult.fromJson(text) : null;
  }

  setBuiltInBackupResult(result: BackupResult | null): void {
    this.put('pref_backups_result_builtin', result === null ? '' : result.toJson());
  }

  /** The last backup that failed, of either kind; what the list's error bar reports. */
  getErroredBackupResult(): BackupResult | null {
    const res = this.getBuiltInBackupResult();
    if (res !== null && !res.isSuccessful()) {
      return res;
    }
    return null;
  }

  /** `pref_backups_reminder_needed`: the vault changed since the last backup or export. */
  isBackupsReminderNeeded(): boolean {
    return this.getBool('pref_backups_reminder_needed', false);
  }

  setIsBackupReminderNeeded(needed: boolean): void {
    this.setBool('pref_backups_reminder_needed', needed);
  }

  /** `pref_export_latest`: an export is a backup as far as the reminder is concerned. */
  setLatestExportTimeNow(): void {
    this.put('pref_export_latest', Date.now());
    this.setIsBackupReminderNeeded(false);
  }

  /** The most recent backup or export, or 0 when there was none. */
  getLatestBackupOrExportTime(): number {
    const exported = this.getNum('pref_export_latest', 0);
    const builtIn = this.getBuiltInBackupResult();
    const backedUp = builtIn !== null ? builtIn.time : 0;
    return Math.max(exported, backedUp);
  }

  /** `pref_plaintext_backup_warning_needed` / `..._disabled`: the warning after a plain export. */
  isPlaintextBackupWarningNeeded(): boolean {
    return !this.getBool('pref_plaintext_backup_warning_disabled', false)
      && this.getBool('pref_plaintext_backup_warning_needed', false);
  }

  setIsPlaintextBackupWarningNeeded(needed: boolean): void {
    this.setBool('pref_plaintext_backup_warning_needed', needed);
  }

  setIsPlaintextBackupWarningDisabled(disabled: boolean): void {
    this.setBool('pref_plaintext_backup_warning_disabled', disabled);
  }

  /** Android's cloud backup system has no equivalent here; the setting stays for the screen's sake. */
  isAndroidBackupsEnabled(): boolean {
    return this.getBool('pref_android_backups', false);
  }

  // ---- the list's own settings -----------------------------------------------

  /** `pref_current_sort_category`: the mode the list's sort menu last chose (the original's ordinal). */
  getCurrentSortCategory(): number {
    return this.getNum('pref_current_sort_category', 0);
  }

  setCurrentSortCategory(category: number): void {
    this.put('pref_current_sort_category', category);
  }

  /** `pref_search_behavior_mask`: the fields the search looks in (issuer and name by default). */
  getSearchBehaviorMask(): number {
    return this.getNum('pref_search_behavior_mask', SEARCH_IN_ISSUER | SEARCH_IN_NAME);
  }

  setSearchBehaviorMask(mask: number): void {
    this.put('pref_search_behavior_mask', mask);
  }

  /** `pref_group_filter`: the group chips the list filters by, as uuids ('' is the "No group" chip). */
  getGroupFilter(): string[] {
    const text = this.getText('pref_group_filter', '');
    if (text.length === 0) {
      return [];
    }
    try {
      const parsed = JSON.parse(text) as Object;
      if (!Array.isArray(parsed)) {
        return [];
      }
      const out: string[] = [];
      for (const v of parsed as Object[]) {
        if (typeof v === 'string') {
          out.push(v);
        }
      }
      return out;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the group filter could not be read: %{public}s', JSON.stringify(e));
      return [];
    }
  }

  setGroupFilter(groups: string[]): void {
    this.put('pref_group_filter', groups.length === 0 ? '' : JSON.stringify(groups));
  }

  /** `pref_groups_multiselect`: the group chips pick more than one group at a time. Off by default. */
  isGroupMultiselectEnabled(): boolean {
    return this.getBool('pref_groups_multiselect', false);
  }
}