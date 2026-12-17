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
import {
  AUTO_LOCK_OFF, AUTO_LOCK_ON_BACK_BUTTON, AUTO_LOCK_ON_DEVICE_LOCK, ACCOUNT_NAME_END, COPY_NEVER,
  PASS_REMINDER_BIWEEKLY, THEME_SYSTEM, VIEW_NORMAL,
} from './Options';
import { BackupResult } from './BackupResult';

export { BackupResult } from './BackupResult';

const DOMAIN = 0x0000;
const TAG = 'Prefs';
const STORE_NAME = 'aegis_prefs';

/** How backups are written: a new file per backup, or one file that is overwritten (the original's enum). */
export enum BackupStrategy {
  UNDEFINED = 0,
  MULTIPLE_BACKUPS = 1,
  SINGLE_BACKUP = 2,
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

  setGroupMultiselectEnabled(enabled: boolean): void {
    this.setBool('pref_groups_multiselect', enabled);
  }

  // ---- security --------------------------------------------------------------

  /**
   * `pref_secure_screen`: screenshots and the recents thumbnail are blocked. The original's release
   * build defaults it on (`!BuildConfig.DEBUG`), which is why a recording of the APK is black.
   */
  isSecureScreenEnabled(): boolean {
    return this.getBool('pref_secure_screen', true);
  }

  setSecureScreenEnabled(enabled: boolean): void {
    this.setBool('pref_secure_screen', enabled);
  }

  /** `pref_tap_to_reveal`: a code is hidden until the row is tapped. Off by default. */
  isTapToRevealEnabled(): boolean {
    return this.getBool('pref_tap_to_reveal', false);
  }

  setTapToRevealEnabled(enabled: boolean): void {
    this.setBool('pref_tap_to_reveal', enabled);
  }

  /** `pref_tap_to_reveal_time`: how long a revealed code stays visible, in seconds (30 by default). */
  getTapToRevealTime(): number {
    return this.getNum('pref_tap_to_reveal_time', 30);
  }

  setTapToRevealTime(seconds: number): void {
    this.put('pref_tap_to_reveal_time', seconds);
  }

  /** `pref_pin_keyboard`: the lock screen shows the platform's PIN keyboard. Off by default. */
  isPinKeyboardEnabled(): boolean {
    return this.getBool('pref_pin_keyboard', false);
  }

  setPinKeyboardEnabled(enabled: boolean): void {
    this.setBool('pref_pin_keyboard', enabled);
  }

  /**
   * `pref_auto_lock_mask`: the triggers that lock the vault (`AUTO_LOCK_*`). The original's default is
   * the back button and the device locking, and it only applies while the vault is encrypted.
   */
  getAutoLockMask(): number {
    return this.getNum('pref_auto_lock_mask', AUTO_LOCK_ON_BACK_BUTTON | AUTO_LOCK_ON_DEVICE_LOCK);
  }

  setAutoLockMask(mask: number): void {
    this.put('pref_auto_lock_mask', mask);
  }

  isAutoLockEnabled(): boolean {
    return this.getAutoLockMask() !== AUTO_LOCK_OFF;
  }

  isAutoLockTypeEnabled(type: number): boolean {
    return (this.getAutoLockMask() & type) === type;
  }

  /** `pref_password_reminder_freq`: how often the lock screen asks for the password (biweekly default). */
  getPasswordReminderFrequency(): number {
    return this.getNum('pref_password_reminder_freq', PASS_REMINDER_BIWEEKLY);
  }

  setPasswordReminderFrequency(freq: number): void {
    this.put('pref_password_reminder_freq', freq);
  }

  // ---- behavior --------------------------------------------------------------

  /** `pref_focus_search`: the list focuses its search field as soon as the app opens. Off by default. */
  isFocusSearchEnabled(): boolean {
    return this.getBool('pref_focus_search', false);
  }

  setFocusSearchEnabled(enabled: boolean): void {
    this.setBool('pref_focus_search', enabled);
  }

  /** `pref_current_copy_behavior` (the original's CopyBehavior: never / single tap / double tap). */
  getCopyBehavior(): number {
    return this.getNum('pref_current_copy_behavior', COPY_NEVER);
  }

  setCopyBehavior(behavior: number): void {
    this.put('pref_current_copy_behavior', behavior);
  }

  /** `pref_minimize_on_copy`: the app goes to the background after a code is copied. Off by default. */
  isMinimizeOnCopyEnabled(): boolean {
    return this.getBool('pref_minimize_on_copy', false);
  }

  setMinimizeOnCopyEnabled(enabled: boolean): void {
    this.setBool('pref_minimize_on_copy', enabled);
  }

  /** `pref_haptic_feedback`: the device vibrates when the codes refresh. On by default. */
  isHapticFeedbackEnabled(): boolean {
    return this.getBool('pref_haptic_feedback', true);
  }

  setHapticFeedbackEnabled(enabled: boolean): void {
    this.setBool('pref_haptic_feedback', enabled);
  }

  /** `pref_highlight_entry`: the tapped row is highlighted for as long as it is paused. Off by default. */
  isEntryHighlightEnabled(): boolean {
    return this.getBool('pref_highlight_entry', false);
  }

  setEntryHighlightEnabled(enabled: boolean): void {
    this.setBool('pref_highlight_entry', enabled);
  }

  /** `pref_pause_entry`: a tapped row stops refreshing. Only meaningful with tap-to-reveal or highlight. */
  isPauseFocusedEnabled(): boolean {
    if (!this.isTapToRevealEnabled() && !this.isEntryHighlightEnabled()) {
      return false;
    }
    return this.getBool('pref_pause_entry', false);
  }

  setPauseFocusedEnabled(enabled: boolean): void {
    this.setBool('pref_pause_entry', enabled);
  }

  // ---- appearance ------------------------------------------------------------

  /** `pref_current_theme` (the original's Theme: light / dark / amoled / system / system-amoled). */
  getCurrentTheme(): number {
    return this.getNum('pref_current_theme', THEME_SYSTEM);
  }

  setCurrentTheme(theme: number): void {
    this.put('pref_current_theme', theme);
  }

  /** `pref_dynamic_colors`: Material You. The platform has no wallpaper-derived palette. */
  isDynamicColorsEnabled(): boolean {
    return this.getBool('pref_dynamic_colors', false);
  }

  setDynamicColorsEnabled(enabled: boolean): void {
    this.setBool('pref_dynamic_colors', enabled);
  }

  /** `pref_lang`: the app's language ('system' by default). */
  getLanguage(): string {
    return this.getText('pref_lang', 'system');
  }

  setLanguage(lang: string): void {
    this.put('pref_lang', lang);
  }

  /** `pref_current_view_mode` (the original's ViewMode: normal / compact / small / tiles). */
  getCurrentViewMode(): number {
    return this.getNum('pref_current_view_mode', VIEW_NORMAL);
  }

  setCurrentViewMode(mode: number): void {
    this.put('pref_current_view_mode', mode);
  }

  /** `pref_show_icons`: the account's icon or letter is drawn beside it. On by default. */
  isIconVisible(): boolean {
    return this.getBool('pref_show_icons', true);
  }

  setIconVisible(visible: boolean): void {
    this.setBool('pref_show_icons', visible);
  }

  /** `pref_show_next_code`: the next code of every account is drawn under the current one. Off by default. */
  getShowNextCode(): boolean {
    return this.getBool('pref_show_next_code', false);
  }

  setShowNextCode(show: boolean): void {
    this.setBool('pref_show_next_code', show);
  }

  /** `pref_expiration_state`: the code changes colour and blinks as its window runs out. On by default. */
  getShowExpirationState(): boolean {
    return this.getBool('pref_expiration_state', true);
  }

  setShowExpirationState(show: boolean): void {
    this.setBool('pref_expiration_state', show);
  }

  /** `pref_code_group_size_string`: how the code's digits are grouped (the original's CodeGrouping name). */
  getCodeGroupSize(): string {
    return this.getText('pref_code_group_size_string', 'GROUPING_THREES');
  }

  setCodeGroupSize(name: string): void {
    this.put('pref_code_group_size_string', name);
  }

  /** `pref_account_name_position` (the original's AccountNamePosition: hidden / next to / below). */
  getAccountNamePosition(): number {
    return this.getNum('pref_account_name_position', ACCOUNT_NAME_END);
  }

  setAccountNamePosition(position: number): void {
    this.put('pref_account_name_position', position);
  }

  /** `pref_shared_issuer_account_name`: account names that share an issuer are hidden. Off by default. */
  onlyShowNecessaryAccountNames(): boolean {
    return this.getBool('pref_shared_issuer_account_name', false);
  }

  setOnlyShowNecessaryAccountNames(only: boolean): void {
    this.setBool('pref_shared_issuer_account_name', only);
  }
}

// The enum values the settings screens choose between live in Options.ets; re-exported here so
// every screen that already reads them from Prefs keeps working.
export * from './Options';
