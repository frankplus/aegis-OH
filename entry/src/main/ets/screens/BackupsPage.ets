// Screen "Backups": Automatic backups of the vault: the switch that turns them on, the reminder, the
// backup strategy, the location and how many versions to keep, and what the last backup did. The
// original's BackupsPreferencesFragment with preferences_backups.xml: Android's own cloud backups have
// no equivalent on this platform and are left out, and so is the info line about a separate backup
// password, which this port does not have.
// Keep the root id 'page_Backups', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, ConfirmDialog, ContentDialog, ListRow, SectionHeader, Snackbar, ToggleRow } from '../kit/Kit';
import { AutoBackupRow } from '../components/backups/AutoBackupRow';
import { BackupStrategy, Prefs } from '../model/Prefs';
import { BackupFileInfo, BackupManager, FILENAME_PREFIX, FILENAME_SINGLE } from '../model/BackupManager';
import { pickFileToWrite } from '../model/Pickers';
import { VaultStore } from '../model/VaultStore';
import { elapsedText } from '../components/entrylist/BackupBar';
import { BackupStatusRow } from '../components/backups/BackupStatusRow';
import { StrategyChoices } from '../components/backups/StrategyChoices';
import { VersionChoices } from '../components/backups/VersionChoices';

const DOMAIN = 0x0000;
const TAG = 'Backups';

/** The original's `Uri.decode`: a location is shown as the user reads it, not percent-escaped. */
function decoded(uri: string): string {
  try {
    return decodeURIComponent(uri);
  } catch (e) {
    return uri;
  }
}

@ComponentV2
export struct BackupsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** The bar's title: the parameter the screen was pushed with, when it is one. */
  @Local routeTitle: ResourceStr = '';
  @Local routeTitleSet: boolean = false;
  @Local encrypted: boolean = false;
  @Local backupsEnabled: boolean = false;
  @Local reminderEnabled: boolean = true;
  /**
   * The strategy the screen shows: the stored one, or the one the user just picked while no location
   * exists yet (the original keeps the rows on screen from the moment the switch is turned on).
   */
  @Local strategy: number = BackupStrategy.UNDEFINED;
  @Local location: string = '';
  @Local versionCount: number = 5;
  @Local statusText: ResourceStr = '';
  @Local snackbarShown: boolean = false;
  @Local errorShown: boolean = false;
  @Local strategyShown: boolean = false;
  @Local strategyChoice: number = BackupStrategy.MULTIPLE_BACKUPS;
  @Local strategyAccept: boolean = false;
  @Local versionsShown: boolean = false;
  @Local reminderShown: boolean = false;
  @Local reminderAccept: boolean = false;
  /** The strategy dialog came from the switch, so a strategy already chosen is still confirmed by a location. */
  private fromToggle: boolean = false;
  private busy: boolean = false;

  aboutToAppear(): void {
    VaultStore.getInstance().init(this.context());
    this.load();
  }

  private context(): common.Context {
    return this.getUIContext().getHostContext() as common.Context;
  }

  /** The stored settings, once, when the screen opens; what the user picks is kept as it is picked. */
  private load(): void {
    const prefs = Prefs.getInstance();
    this.encrypted = VaultStore.getInstance().isEncrypted();
    this.backupsEnabled = prefs.isBackupsEnabled();
    this.reminderEnabled = prefs.isBackupReminderEnabled();
    this.strategy = prefs.getBackupVersioningStrategy();
    this.location = prefs.getBackupsLocation();
    this.versionCount = prefs.getBackupsVersionCount();
    this.refreshStatus();
  }

  /** The original's `updateBackupStatus`: what the last built-in backup did. */
  private refreshStatus(): void {
    const res = Prefs.getInstance().getBuiltInBackupResult();
    if (res === null) {
      this.statusText = $r('app.string.backup_status_none');
    } else if (res.isSuccessful()) {
      this.statusText = $r('app.string.backup_status_success', elapsedText(res.time));
    } else {
      this.statusText = $r('app.string.backup_status_failed', elapsedText(res.time));
    }
  }

  /** Only an encrypted vault can be backed up; the switch is off without one. */
  private backupsOn(): boolean {
    return this.backupsEnabled && this.encrypted;
  }

  private barTitle(): ResourceStr {
    return this.routeTitleSet ? this.routeTitle : $r('app.string.title_Backups');
  }

  private strategyText(): ResourceStr {
    return this.strategy === BackupStrategy.SINGLE_BACKUP
      ? $r('app.string.pref_backups_versioning_strategy_single_backup')
      : $r('app.string.pref_backups_versioning_strategy_keep_x_versions');
  }

  private locationText(): ResourceStr {
    const label = this.strategy === BackupStrategy.SINGLE_BACKUP
      ? $r('app.string.pref_backup_location_summary')
      : $r('app.string.pref_backups_location_summary');
    return this.location.length === 0
      ? label : $r('app.string.backups_location_at', label, decoded(this.location));
  }

  private versionsText(): ResourceStr {
    const count = this.versionCount;
    if (count === Prefs.BACKUPS_VERSIONS_INFINITE) {
      return $r('app.string.pref_backups_versions_infinite_summary');
    }
    return count === 1
      ? $r('app.string.pref_backups_versions_one', count)
      : $r('app.string.pref_backups_versions_other', count);
  }

  // ---- what the rows do -------------------------------------------------------

  private onAutoToggle(isOn: boolean): void {
    if (!this.encrypted) {
      return;
    }
    if (!isOn) {
      this.backupsEnabled = false;
      Prefs.getInstance().setBackupsEnabled(false);
      this.refreshStatus();
      return;
    }
    // The original asks for the strategy first and then for the location; the rows below the switch
    // follow it from here, whether or not a location is picked in the end.
    this.backupsEnabled = true;
    Prefs.getInstance().setBackupsEnabled(true);
    this.refreshStatus();
    this.strategyChoice = BackupStrategy.MULTIPLE_BACKUPS;
    this.strategyAccept = false;
    this.fromToggle = true;
    this.strategyShown = true;
  }

  private onReminderToggle(isOn: boolean): void {
    if (isOn) {
      Prefs.getInstance().setIsBackupReminderEnabled(true);
      this.reminderEnabled = true;
      return;
    }
    this.reminderAccept = false;
    this.reminderShown = true;
  }

  private disableReminder(): void {
    Prefs.getInstance().setIsBackupReminderEnabled(false);
    this.reminderEnabled = false;
    this.reminderShown = false;
  }

  private openStrategyDialog(): void {
    this.strategyChoice = this.strategy === BackupStrategy.SINGLE_BACKUP
      ? BackupStrategy.SINGLE_BACKUP : BackupStrategy.MULTIPLE_BACKUPS;
    this.strategyAccept = false;
    this.fromToggle = false;
    this.strategyShown = true;
  }

  private confirmStrategy(): void {
    const chosen = this.strategyChoice;
    const unchanged = !this.fromToggle && chosen === this.strategy && this.location.length > 0;
    this.strategyShown = false;
    this.fromToggle = false;
    if (unchanged) {
      return;
    }
    this.chooseLocation(chosen);
  }

  /**
   * Pick the location of `chosen` and turn automatic backups on: a folder for many versions, a file for
   * one. The strategy is the user's from the moment they pick it, so the rows show it even when the
   * picker is left without a choice; only the location waits for one that is picked.
   */
  private async chooseLocation(chosen: number): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.strategy = chosen;
    this.backupsEnabled = true;
    try {
      const uri = await pickFileToWrite(this.context(), chosen === BackupStrategy.SINGLE_BACKUP
        ? FILENAME_SINGLE : new BackupFileInfo(FILENAME_PREFIX, Date.now()).toString());
      const prefs = Prefs.getInstance();
      prefs.setBackupsEnabled(true);
      prefs.setBackupVersioningStrategy(chosen);
      if (uri.length === 0) {
        return;
      }
      prefs.setBackupsLocation(uri);
      BackupManager.persist(uri);
      this.location = uri;
      this.runBackup(false);
    } finally {
      this.busy = false;
    }
  }

  /** The location row's tap: pick it again for the strategy the screen is on. */
  private repickLocation(): void {
    this.chooseLocation(this.strategy === BackupStrategy.SINGLE_BACKUP
      ? BackupStrategy.SINGLE_BACKUP : BackupStrategy.MULTIPLE_BACKUPS);
  }

  private pickVersions(count: number): void {
    Prefs.getInstance().setBackupsVersionCount(count);
    this.versionCount = count;
    this.versionsShown = false;
  }

  /** A backup now, the original's scheduleBackup. `announce` says whether the user is told what it did. */
  private runBackup(announce: boolean): void {
    try {
      BackupManager.run(VaultStore.getInstance().toFileText(true), Date.now());
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the vault text of the backup could not be built: %{public}s', JSON.stringify(e));
      if (announce) {
        this.errorShown = true;
      }
      this.refreshStatus();
      return;
    }
    const res = Prefs.getInstance().getBuiltInBackupResult();
    if (announce) {
      if (res !== null && !res.isSuccessful()) {
        this.errorShown = true;
      } else {
        this.snackbarShown = true;
      }
    }
    this.refreshStatus();
  }

  private triggerBackup(): void {
    // The original throws when there is nowhere to write the backup; the user is told the same way.
    if (this.location.length === 0) {
      this.errorShown = true;
      return;
    }
    this.runBackup(true);
  }

  // ---- the screen's parts -----------------------------------------------------

  @Builder
  rows() {
    Column() {
      AutoBackupRow({ isOn: this.backupsOn(), isEnabled: this.encrypted, onChange: (isOn: boolean) => { this.onAutoToggle(isOn); } })
      Divider().color(AppColors.divider)
      ToggleRow({
        title: $r('app.string.pref_backups_reminder_title'),
        subtitle: $r('app.string.pref_backups_reminder_summary'),
        isOn: this.reminderEnabled,
        eid: 'backup_reminder_toggle',
        onChange: (isOn: boolean) => { this.onReminderToggle(isOn); },
      })

      if (this.backupsOn()) {
        Divider().color(AppColors.divider)
        ListRow({
          title: $r('app.string.pref_backups_versioning_strategy_title'),
          // The original's preference shows the summary under the title, not beside it: the title needs
          // the whole line ("Number of versions to keep" was cut to "Number of versions to ...").
          subtitle: this.strategyText(),
          subtitleId: 'backups_strategy_value',
          chevron: true,
          eid: 'backups_strategy',
          onTap: () => { this.openStrategyDialog(); },
        })
        Divider().color(AppColors.divider)
        ListRow({
          title: $r('app.string.pref_backups_location_title'),
          subtitle: this.locationText(),
          subtitleId: 'backups_location_value',
          chevron: true,
          eid: 'backups_location',
          onTap: () => { this.repickLocation(); },
        })
        Divider().color(AppColors.divider)
        ListRow({
          title: $r('app.string.pref_backups_trigger_title'),
          subtitle: $r('app.string.pref_backups_trigger_summary'),
          chevron: true,
          eid: 'backups_trigger',
          onTap: () => { this.triggerBackup(); },
        })

        if (this.strategy !== BackupStrategy.SINGLE_BACKUP) {
          Divider().color(AppColors.divider)
          ListRow({
            title: $r('app.string.pref_backups_versions_title'),
            subtitle: this.versionsText(),
            subtitleId: 'backups_versions_value',
            chevron: true,
            eid: 'backups_versions',
            onTap: () => { this.versionsShown = true; },
          })
        }

        Divider().color(AppColors.divider)
        BackupStatusRow({ text: this.statusText })
      }
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  @Builder
  reminderContent() {
    Column({ space: Space.m }) {
      Text($r('app.string.pref_backups_reminder_dialog_summary'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
      Row() {
        Text($r('app.string.understand_risk_accept'))
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .layoutWeight(1)
        Checkbox({ name: 'reminder_accept', group: 'reminder' })
          .id('reminder_accept')
          .select(this.reminderAccept)
          .selectedColor(AppColors.brand)
          .onChange((value: boolean) => {
            this.reminderAccept = value;
          })
      }
      .width('100%')
      .constraintSize({ minHeight: Size.row })
      .onClick(() => {
        this.reminderAccept = !this.reminderAccept;
      })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  /** A dialog's content must be a builder of the page: a component called straight from the arrow is
   * compiled as a plain function call and crashes the page ("class constructor cannot called without
   * 'new'"). */
  @Builder
  strategyContent() {
    StrategyChoices({
      strategy: this.strategyChoice,
      accept: this.strategyAccept,
      onChoose: (chosen: number) => {
        this.strategyChoice = chosen;
        this.strategyAccept = false;
      },
      onAccept: (accept: boolean) => { this.strategyAccept = accept; },
    })
  }

  @Builder
  versionsContent() {
    VersionChoices({
      selected: this.versionCount,
      onPick: (count: number) => { this.pickVersions(count); },
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: this.barTitle(), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            Column({ space: Space.s }) {
              SectionHeader({ title: $r('app.string.pref_cat_backups_auto') })
              this.rows()
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.l, bottom: Space.l })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        if (this.snackbarShown) {
          Snackbar({
            message: $r('app.string.backup_successful'),
            eid: 'backup_snackbar',
            messageId: 'backup_message',
            lifted: false,
          })
        }

        ContentDialog({
          shown: this.strategyShown,
          title: $r('app.string.pref_backups_versioning_strategy_dialog_title'),
          confirmLabel: $r('app.string.kit_ok'),
          confirmEnabled: this.strategyChoice === BackupStrategy.MULTIPLE_BACKUPS || this.strategyAccept,
          confirmId: 'strategy_ok',
          cancelId: 'strategy_cancel',
          eid: 'strategy_dialog',
          onConfirm: () => { this.confirmStrategy(); },
          onClose: () => { this.strategyShown = false; },
          content: () => { this.strategyContent(); },
        })

        ContentDialog({
          shown: this.versionsShown,
          title: $r('app.string.pref_backups_versions_title'),
          cancelId: 'versions_cancel',
          eid: 'versions_dialog',
          onClose: () => { this.versionsShown = false; },
          content: () => { this.versionsContent(); },
        })

        ContentDialog({
          shown: this.reminderShown,
          title: $r('app.string.pref_backups_reminder_dialog_title'),
          confirmLabel: $r('app.string.kit_ok'),
          confirmEnabled: this.reminderAccept,
          confirmId: 'reminder_ok',
          cancelId: 'reminder_cancel',
          eid: 'reminder_dialog',
          onConfirm: () => { this.disableReminder(); },
          onClose: () => {
            this.reminderShown = false;
            this.reminderAccept = false;
          },
          content: () => { this.reminderContent(); },
        })

        ConfirmDialog({
          shown: this.errorShown,
          title: $r('app.string.backup_error'),
          confirmLabel: $r('app.string.kit_ok'),
          showCancel: false,
          onConfirm: () => { this.errorShown = false; },
          onCancel: () => { this.errorShown = false; },
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Backups')
    .onReady((ctx: NavDestinationContext) => {
      const param = ctx.pathInfo.param as ResourceStr | undefined;
      if (param !== undefined) {
        if (typeof param === 'string') {
          this.routeTitle = param;
          this.routeTitleSet = param.length > 0;
        } else {
          this.routeTitle = param;
          this.routeTitleSet = true;
        }
      }
    })
  }
}