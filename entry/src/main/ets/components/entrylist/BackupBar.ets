// The list's bar about the vault's backups, the original's error card in MainActivity.updateErrorCard:
// a failed backup, changes that are not backed up yet, or a plain-text export. Tapping it opens the
// dialog of whichever reason it is there for, and the reminder's dialog leads to the backups settings.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { ConfirmDialog, ContentDialog, Icons } from '../../kit/Kit';
import { Prefs } from '../../model/Prefs';

@ComponentV2
export struct BackupBar {
  /** Bump this when the vault changed: the bar reads the preferences again. */
  @Param revision: number = 0;
  @Event onOpenSettings: () => void = () => {
  };
  @Local failed: boolean = false;
  @Local plaintext: boolean = false;
  @Local latest: number = 0;
  /** Whether the bar is there at all. A @Local, so that the build re-runs when it goes: reading the
   * preferences straight in the build would leave the bar on screen after the last reason for it went. */
  @Local visible: boolean = false;
  @Local reminderShown: boolean = false;
  @Local failedShown: boolean = false;
  @Local plaintextShown: boolean = false;
  @Local disableWarning: boolean = false;

  aboutToAppear(): void {
    this.refresh();
  }

  @Monitor('revision')
  onRevision(): void {
    this.refresh();
  }

  private refresh(): void {
    const prefs = Prefs.getInstance();
    const failed = prefs.getErroredBackupResult();
    this.failed = failed !== null;
    if (this.failed) {
      this.plaintext = false;
      this.latest = failed !== null ? failed.time : 0;
      this.visible = true;
      return;
    }
    if (prefs.isBackupsReminderNeeded() && prefs.isBackupReminderEnabled()) {
      this.plaintext = false;
      this.latest = prefs.getLatestBackupOrExportTime();
      this.visible = true;
      return;
    }
    this.latest = 0;
    this.plaintext = prefs.isPlaintextBackupWarningNeeded();
    this.visible = this.plaintext;
  }

  private text(): ResourceStr {
    if (this.failed) {
      return $r('app.string.backup_error_bar_message');
    }
    if (this.plaintext) {
      return $r('app.string.backup_plaintext_export_warning');
    }
    if (this.latest > 0) {
      return $r('app.string.backup_reminder_bar_message_with_latest', elapsedText(this.latest));
    }
    return $r('app.string.backup_reminder_bar_message');
  }

  private openDialog(): void {
    if (this.failed) {
      this.failedShown = true;
    } else if (this.plaintext) {
      this.plaintextShown = true;
    } else {
      this.reminderShown = true;
    }
  }

  /** The plain-export warning was acknowledged: it goes, and stays away when that was asked for. */
  private dismissPlaintext(): void {
    const prefs = Prefs.getInstance();
    prefs.setIsPlaintextBackupWarningNeeded(false);
    if (this.disableWarning) {
      prefs.setIsPlaintextBackupWarningDisabled(true);
    }
    this.disableWarning = false;
    this.refresh();
  }

  @Builder
  plaintextContent() {
    Column({ space: Space.m }) {
      Text($r('app.string.backup_plaintext_warning_explanation'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
      Row() {
        Text($r('app.string.pref_show_plaintext_warning_hint'))
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.disableWarning })
          .id('plaintext_disable')
          .size({ width: Size.switchWidth, height: Size.switchHeight })
          .selectedColor(AppColors.brand)
          .onChange((isOn: boolean) => {
            this.disableWarning = isOn;
          })
      }
      .width('100%')
      .constraintSize({ minHeight: Size.row })
      .onClick(() => {
        this.disableWarning = !this.disableWarning;
      })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  build() {
    Column() {
      if (this.visible) {
        Column() {
          Row({ space: Space.m }) {
            SymbolGlyph(Icons.warning)
              .fontSize(Size.icon)
              .fontColor([AppColors.danger])
            Text(this.text())
              .id('text_error_bar')
              .fontSize(Type.body)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .id('card_error')
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
          .backgroundColor($r('app.color.warning_soft'))
          .borderRadius(Radius.m)
          .onClick(() => { this.openDialog(); })
        }
        .width('100%')
        .padding({ left: Space.l, right: Space.l, bottom: Space.s })
      }

      if (this.reminderShown) {
        ConfirmDialog({
          shown: this.reminderShown,
          title: $r('app.string.backup_reminder_bar_dialog_title'),
          message: $r('app.string.backup_reminder_bar_dialog_summary'),
          confirmLabel: $r('app.string.backup_reminder_bar_dialog_accept'),
          onConfirm: () => {
            this.reminderShown = false;
            this.onOpenSettings();
          },
          onCancel: () => { this.reminderShown = false; },
        })
      }

      if (this.failedShown) {
        ConfirmDialog({
          shown: this.failedShown,
          title: $r('app.string.backup_error_bar_message'),
          message: $r('app.string.backup_error_dialog_details', $r('app.string.backup_system_builtin'),
            elapsedText(this.latest)),
          confirmLabel: $r('app.string.kit_ok'),
          onConfirm: () => {
            this.failedShown = false;
            this.onOpenSettings();
          },
          onCancel: () => { this.failedShown = false; },
        })
      }

      if (this.plaintextShown) {
        ContentDialog({
          shown: this.plaintextShown,
          title: $r('app.string.backup_plaintext_export_warning'),
          confirmLabel: $r('app.string.kit_ok'),
          confirmId: 'plaintext_ok',
          cancelId: 'plaintext_cancel',
          eid: 'plaintext_dialog',
          onConfirm: () => {
            this.plaintextShown = false;
            this.dismissPlaintext();
          },
          onClose: () => { this.plaintextShown = false; },
          content: () => { this.plaintextContent(); },
        })
      }
    }
    .width('100%')
  }
}

/** The original's TimeUtils.getElapsedSince, in words. */
export function elapsedText(since: number): string {
  const seconds = Math.max(0, Math.floor((Date.now() - since) / 1000));
  if (seconds < 60) {
    return seconds === 1 ? '1 second ago' : `${seconds} seconds ago`;
  }
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) {
    return minutes === 1 ? '1 minute ago' : `${minutes} minutes ago`;
  }
  const hours = Math.floor(minutes / 60);
  if (hours < 24) {
    return hours === 1 ? '1 hour ago' : `${hours} hours ago`;
  }
  const days = Math.floor(hours / 24);
  return days === 1 ? '1 day ago' : `${days} days ago`;
}
