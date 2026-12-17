// Screen "Security": the vault's security settings, the original's SecurityPreferencesFragment. The
// sections are the original's three: the vault's encryption and biometrics, the separate backup
// password, and the screen security / tap to reveal / auto lock / PIN keyboard group.
// Keep the root id 'page_Security', the pathStack consumer and this frame (Stack > Column > AppBar,
// then the content): the factory's walker and the navigation host rely on them.
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Space, Type } from '../theme/Theme';
import {
  AppBar, ChoiceRow, ConfirmDialog, ContentDialog, ListRow, SectionHeader, TextButton, TextField, ToggleRow,
} from '../kit/Kit';
import { Prefs } from '../model/Prefs';
import {
  AUTO_LOCK_ON_BACK_BUTTON, AUTO_LOCK_ON_MINIMIZE, AUTO_LOCK_ON_DEVICE_LOCK, AUTO_LOCK_OFF,
} from '../model/Options';
import { VaultStore } from '../model/VaultStore';
import { Biometric } from '../model/Biometric';

const DOMAIN = 0x0000;
const TAG = 'Security';

/** The timeout choices the original's number picker offers, in seconds. */
const TAP_TIMES: number[] = [5, 10, 30, 60, 120];

@ComponentV2
export struct SecurityPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  private store: VaultStore = VaultStore.getInstance();
  private prefs: Prefs = Prefs.getInstance();

  @Local encrypted: boolean = true;
  @Local biometricsOn: boolean = false;
  @Local biometricsAvailable: boolean = false;
  @Local backupPasswordOn: boolean = false;
  @Local secureScreen: boolean = true;
  @Local tapToReveal: boolean = false;
  @Local tapToRevealTime: number = 30;
  @Local pinKeyboard: boolean = false;
  @Local autoLockMask: number = AUTO_LOCK_ON_BACK_BUTTON | AUTO_LOCK_ON_DEVICE_LOCK;

  // dialogs
  @Local setPasswordShown: boolean = false;
  @Local setPasswordIsEnable: boolean = false;
  @Local setPasswordError: ResourceStr = '';
  @Local newPassword: string = '';
  @Local confirmPassword: string = '';
  @Local pinKeyboardShown: boolean = false;
  @Local pinPassword: string = '';
  @Local pinErrorShown: boolean = false;
  @Local backupPasswordShown: boolean = false;
  @Local backupPasswordError: ResourceStr = '';
  @Local backupNew: string = '';
  @Local backupConfirm: string = '';
  @Local tapTimeShown: boolean = false;
  @Local autoLockShown: boolean = false;
  @Local disableShown: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    this.store.init(context);
    this.reload();
  }

  onShown(): void {
    this.reload();
  }

  private reload(): void {
    this.encrypted = this.store.isEncryptionEnabled();
    this.biometricsAvailable = Biometric.isAvailable();
    this.biometricsOn = this.store.hasBiometricSlot();
    this.backupPasswordOn = this.store.hasBackupPassword();
    this.secureScreen = this.prefs.isSecureScreenEnabled();
    this.tapToReveal = this.prefs.isTapToRevealEnabled();
    this.tapToRevealTime = this.prefs.getTapToRevealTime();
    this.pinKeyboard = this.prefs.isPinKeyboardEnabled();
    this.autoLockMask = this.prefs.getAutoLockMask();
  }

  private isDigitsOnly(text: string): boolean {
    if (text.length === 0) {
      return false;
    }
    for (let i = 0; i < text.length; i++) {
      const c = text.charAt(i);
      if (c < '0' || c > '9') {
        return false;
      }
    }
    return true;
  }

  /** Apply the window's privacy mode (the original's FLAG_SECURE): this is what the switch drives. */
  private applySecureScreen(enabled: boolean): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    window.getLastWindow(context).then((w: window.Window) => {
      try {
        w.setWindowPrivacyMode(enabled);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'setting the privacy mode failed: %{public}s', JSON.stringify(e));
      }
    }).catch((e: Object) => {
      hilog.error(DOMAIN, TAG, 'the window could not be reached: %{public}s', JSON.stringify(e));
    });
  }

  private label(id: number): string {
    const context = this.getUIContext().getHostContext() as common.Context;
    return context.resourceManager.getStringSync(id);
  }

  private autoLockSummary(): ResourceStr {
    const parts: string[] = [];
    if ((this.autoLockMask & AUTO_LOCK_ON_BACK_BUTTON) === AUTO_LOCK_ON_BACK_BUTTON) {
      parts.push(this.label($r('app.string.pref_auto_lock_type_back_button').id).toLowerCase());
    }
    if ((this.autoLockMask & AUTO_LOCK_ON_MINIMIZE) === AUTO_LOCK_ON_MINIMIZE) {
      parts.push(this.label($r('app.string.pref_auto_lock_type_minimize').id).toLowerCase());
    }
    if ((this.autoLockMask & AUTO_LOCK_ON_DEVICE_LOCK) === AUTO_LOCK_ON_DEVICE_LOCK) {
      parts.push(this.label($r('app.string.pref_auto_lock_type_device_lock').id).toLowerCase());
    }
    if (parts.length === 0) {
      return $r('app.string.pref_auto_lock_summary_disabled');
    }
    return $r('app.string.pref_auto_lock_summary', parts.join(', '));
  }

  private openSetPassword(isEnable: boolean): void {
    this.newPassword = '';
    this.confirmPassword = '';
    this.setPasswordError = '';
    this.setPasswordIsEnable = isEnable;
    this.setPasswordShown = true;
  }

  private async onEncryptionToggle(isOn: boolean): Promise<void> {
    if (isOn && !this.encrypted) {
      // The switch follows the user while the dialog is open; cancelled, it goes back.
      this.encrypted = true;
      this.openSetPassword(true);
    } else if (!isOn && this.encrypted) {
      this.encrypted = false;
      this.disableShown = true;
    }
  }

  private async onBiometricsToggle(isOn: boolean): Promise<void> {
    if (!isOn) {
      this.biometricsOn = false;
      this.store.removeBiometricSlot();
      return;
    }
    this.biometricsOn = true;
    if (!this.biometricsAvailable) {
      this.biometricsOn = false;
      return;
    }
    const ok = await this.store.addBiometricSlot();
    this.biometricsOn = this.store.hasBiometricSlot();
    if (!ok) {
      hilog.warn(DOMAIN, TAG, 'the biometric slot could not be added');
    }
  }

  private async savePassword(): Promise<void> {
    if (this.newPassword.length === 0 || this.newPassword !== this.confirmPassword) {
      this.setPasswordError = $r('app.string.password_equality_error');
      return;
    }
    if (this.setPasswordIsEnable) {
      await this.store.enableEncryption(this.newPassword);
    } else {
      await this.store.changePassword(this.newPassword);
    }
    this.setPasswordShown = false;
    this.reload();
  }

  private savePinKeyboard(): void {
    if (!this.isDigitsOnly(this.pinPassword)) {
      this.pinKeyboard = false;
      this.pinKeyboardShown = false;
      this.pinErrorShown = true;
      return;
    }
    this.prefs.setPinKeyboardEnabled(true);
    this.pinKeyboard = true;
    this.pinKeyboardShown = false;
  }

  private async saveBackupPassword(): Promise<void> {
    if (this.backupNew.length === 0 || this.backupNew !== this.backupConfirm) {
      this.backupPasswordError = $r('app.string.password_equality_error');
      return;
    }
    await this.store.setBackupPassword(this.backupNew);
    this.backupPasswordShown = false;
    this.reload();
  }

  // ---- the rows -----------------------------------------------------------------

  @Builder
  sections() {
    Column({ space: Space.m }) {
      SectionHeader({ title: $r('app.string.pref_encryption_title') })
      Column() {
        this.encryptionRows()
      }
      .width('100%')
      .backgroundColor(AppColors.surface)
      .borderRadius(Radius.l)
      .clip(true)
      SectionHeader({ title: $r('app.string.pref_backup_password_category') })
      Column() {
        this.backupRows()
      }
      .width('100%')
      .backgroundColor(AppColors.surface)
      .borderRadius(Radius.l)
      .clip(true)
      SectionHeader({ title: $r('app.string.pref_section_behavior_title') })
      Column() {
        this.behaviorRows()
      }
      .width('100%')
      .backgroundColor(AppColors.surface)
      .borderRadius(Radius.l)
      .clip(true)
    }
    .width('100%')
    .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xl })
  }

  @Builder
  encryptionRows() {
    ToggleRow({
      title: $r('app.string.pref_encryption_title'),
      subtitle: $r('app.string.pref_encryption_summary'),
      isOn: this.encrypted,
      eid: 'security_encryption',
      onChange: (isOn: boolean) => { this.onEncryptionToggle(isOn); },
    })
    if (this.encrypted) {
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ListRow({
        title: $r('app.string.pref_set_password_title'),
        subtitle: $r('app.string.pref_set_password_summary'),
        eid: 'security_password',
        titleId: 'security_password_title',
        valueId: 'security_password_value',
        onTap: () => { this.openSetPassword(false); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_biometrics_title'),
        subtitle: $r('app.string.pref_biometrics_summary'),
        isOn: this.biometricsOn,
        eid: 'security_biometrics',
        onChange: (isOn: boolean) => { this.onBiometricsToggle(isOn); },
      })
      if (this.biometricsOn) {
        Divider().color(AppColors.divider).margin({ left: Space.l })
        ListRow({
          title: $r('app.string.pref_password_reminder_title'),
          subtitle: $r('app.string.pref_password_reminder_summary_disabled'),
          eid: 'security_password_reminder',
          titleId: 'security_password_reminder_title',
          subtitleId: 'security_password_reminder_value',
          onTap: () => {},
        })
      }
    }
  }

  @Builder
  backupRows() {
    ToggleRow({
      title: $r('app.string.pref_backup_password_title'),
      subtitle: $r('app.string.pref_backup_password_summary'),
      isOn: this.backupPasswordOn,
      eid: 'security_backup_password',
      onChange: (isOn: boolean) => {
        if (isOn) {
          this.backupPasswordOn = true;
          this.backupNew = '';
          this.backupConfirm = '';
          this.backupPasswordError = '';
          this.backupPasswordShown = true;
        } else {
          this.backupPasswordOn = false;
          this.store.removeBackupPassword();
        }
      },
    })
    if (this.backupPasswordOn) {
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ListRow({
        title: $r('app.string.pref_backup_password_change_title'),
        subtitle: $r('app.string.pref_backup_password_change_summary'),
        eid: 'security_backup_password_change',
        titleId: 'security_backup_password_change_title',
        valueId: 'security_backup_password_change_value',
        onTap: () => {
          this.backupNew = '';
          this.backupConfirm = '';
          this.backupPasswordError = '';
          this.backupPasswordShown = true;
        },
      })
    }
  }

  @Builder
  behaviorRows() {
    ToggleRow({
      title: $r('app.string.pref_secure_screen_title'),
      subtitle: $r('app.string.pref_secure_screen_summary'),
      isOn: this.secureScreen,
      eid: 'security_secure_screen',
      onChange: (isOn: boolean) => {
        this.secureScreen = isOn;
        this.prefs.setSecureScreenEnabled(isOn);
        this.applySecureScreen(isOn);
      },
    })
    Divider().color(AppColors.divider).margin({ left: Space.l })
    ToggleRow({
      title: $r('app.string.pref_tap_to_reveal_title'),
      subtitle: $r('app.string.pref_tap_to_reveal_summary'),
      isOn: this.tapToReveal,
      eid: 'security_tap_to_reveal',
      onChange: (isOn: boolean) => {
        this.tapToReveal = isOn;
        this.prefs.setTapToRevealEnabled(isOn);
      },
    })
    if (this.tapToReveal) {
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ListRow({
        title: $r('app.string.pref_tap_to_reveal_time_title'),
        subtitle: $r('app.string.seconds_value', this.tapToRevealTime),
        eid: 'security_tap_to_reveal_time',
        titleId: 'security_tap_to_reveal_time_title',
        subtitleId: 'security_tap_to_reveal_value',
        onTap: () => { this.tapTimeShown = true; },
      })
    }
    Divider().color(AppColors.divider).margin({ left: Space.l })
    ListRow({
      title: $r('app.string.pref_auto_lock_title'),
      subtitle: this.autoLockSummary(),
      eid: 'security_auto_lock',
      titleId: 'security_auto_lock_title',
      subtitleId: 'security_auto_lock_value',
      onTap: () => { this.autoLockShown = true; },
    })
    Divider().color(AppColors.divider).margin({ left: Space.l })
    ToggleRow({
      title: $r('app.string.pref_pin_keyboard_title'),
      subtitle: $r('app.string.pref_pin_keyboard_summary'),
      isOn: this.pinKeyboard,
      eid: 'security_pin_keyboard',
      onChange: (isOn: boolean) => {
        if (isOn) {
          this.pinPassword = '';
          this.pinKeyboard = true;
          this.pinKeyboardShown = true;
        } else {
          this.pinKeyboard = false;
          this.prefs.setPinKeyboardEnabled(false);
        }
      },
    })
  }

  // ---- the dialogs ---------------------------------------------------------------

  @Builder
  passwordContent() {
    Column({ space: Space.m }) {
      TextField({
        text: this.newPassword,
        hint: $r('app.string.set_password'),
        error: this.setPasswordError,
        inputType: InputType.Password,
        eid: 'security_password_new',
        onChange: (value: string) => {
          this.newPassword = value;
          this.setPasswordError = '';
        },
      })
      TextField({
        text: this.confirmPassword,
        hint: $r('app.string.set_password_confirm'),
        inputType: InputType.Password,
        eid: 'security_password_confirm',
        onChange: (value: string) => {
          this.confirmPassword = value;
        },
      })
    }
    .width('100%')
  }

  @Builder
  backupContent() {
    Column({ space: Space.m }) {
      TextField({
        text: this.backupNew,
        hint: $r('app.string.set_password'),
        error: this.backupPasswordError,
        inputType: InputType.Password,
        eid: 'backup_password_new',
        onChange: (value: string) => {
          this.backupNew = value;
          this.backupPasswordError = '';
        },
      })
      TextField({
        text: this.backupConfirm,
        hint: $r('app.string.set_password_confirm'),
        inputType: InputType.Password,
        eid: 'backup_password_confirm',
        onChange: (value: string) => {
          this.backupConfirm = value;
        },
      })
    }
    .width('100%')
  }

  @Builder
  pinContent() {
    Column({ space: Space.m }) {
      Text($r('app.string.pin_keyboard_description'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
      TextField({
        text: this.pinPassword,
        hint: $r('app.string.set_password_confirm'),
        inputType: InputType.Password,
        eid: 'pin_keyboard_password',
        onChange: (value: string) => {
          this.pinPassword = value;
        },
      })
    }
    .width('100%')
  }

  @Builder
  tapTimeContent() {
    Column() {
      ForEach(TAP_TIMES, (seconds: number) => {
        ChoiceRow({
          title: $r('app.string.seconds_value', seconds),
          selected: this.tapToRevealTime === seconds,
          eid: `tap_to_reveal_${seconds}`,
          onTap: () => {
            this.prefs.setTapToRevealTime(seconds);
            this.tapToRevealTime = seconds;
            this.tapTimeShown = false;
          },
        })
      })
    }
    .width('100%')
  }

  @Builder
  autoLockContent() {
    Column({ space: Space.xs }) {
      ToggleRow({
        title: $r('app.string.pref_auto_lock_type_back_button'),
        isOn: (this.autoLockMask & AUTO_LOCK_ON_BACK_BUTTON) === AUTO_LOCK_ON_BACK_BUTTON,
        eid: 'auto_lock_back',
        onChange: (isOn: boolean) => {
          this.autoLockMask = isOn ? (this.autoLockMask | AUTO_LOCK_ON_BACK_BUTTON)
            : (this.autoLockMask & ~AUTO_LOCK_ON_BACK_BUTTON);
        },
      })
      ToggleRow({
        title: $r('app.string.pref_auto_lock_type_minimize'),
        isOn: (this.autoLockMask & AUTO_LOCK_ON_MINIMIZE) === AUTO_LOCK_ON_MINIMIZE,
        eid: 'auto_lock_minimize',
        onChange: (isOn: boolean) => {
          this.autoLockMask = isOn ? (this.autoLockMask | AUTO_LOCK_ON_MINIMIZE)
            : (this.autoLockMask & ~AUTO_LOCK_ON_MINIMIZE);
        },
      })
      ToggleRow({
        title: $r('app.string.pref_auto_lock_type_device_lock'),
        isOn: (this.autoLockMask & AUTO_LOCK_ON_DEVICE_LOCK) === AUTO_LOCK_ON_DEVICE_LOCK,
        eid: 'auto_lock_device',
        onChange: (isOn: boolean) => {
          this.autoLockMask = isOn ? (this.autoLockMask | AUTO_LOCK_ON_DEVICE_LOCK)
            : (this.autoLockMask & ~AUTO_LOCK_ON_DEVICE_LOCK);
        },
      })
      TextButton({
        label: $r('app.string.kit_ok'),
        eid: 'auto_lock_ok',
        onTap: () => {
          this.prefs.setAutoLockMask(this.autoLockMask === 0 ? AUTO_LOCK_OFF : this.autoLockMask);
          this.autoLockMask = this.prefs.getAutoLockMask();
          this.autoLockShown = false;
        },
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  dialogs() {
    ContentDialog({
      shown: this.setPasswordShown,
      title: this.setPasswordIsEnable ? $r('app.string.pref_encryption_title') : $r('app.string.pref_set_password_title'),
      confirmLabel: $r('app.string.save'),
      onConfirm: () => { this.savePassword(); },
      onClose: () => {
        this.setPasswordShown = false;
        if (this.setPasswordIsEnable && !this.store.isEncryptionEnabled()) {
          this.encrypted = false;
        }
      },
      content: () => { this.passwordContent(); },
    })
    ContentDialog({
      shown: this.backupPasswordShown,
      title: $r('app.string.pref_backup_password_title'),
      eid: 'backup_password_dialog',
      confirmLabel: $r('app.string.save'),
      onConfirm: () => { this.saveBackupPassword(); },
      onClose: () => {
        this.backupPasswordShown = false;
        if (!this.store.hasBackupPassword()) {
          this.backupPasswordOn = false;
        }
      },
      content: () => { this.backupContent(); },
    })
    ContentDialog({
      shown: this.pinKeyboardShown,
      title: $r('app.string.pref_pin_keyboard_title'),
      eid: 'pin_keyboard_dialog',
      confirmLabel: $r('app.string.save'),
      onConfirm: () => { this.savePinKeyboard(); },
      onClose: () => {
        this.pinKeyboardShown = false;
        if (!this.prefs.isPinKeyboardEnabled()) {
          this.pinKeyboard = false;
        }
      },
      content: () => { this.pinContent(); },
    })
    ContentDialog({
      shown: this.tapTimeShown,
      title: $r('app.string.pref_tap_to_reveal_time_title'),
      eid: 'tap_to_reveal_dialog',
      onClose: () => { this.tapTimeShown = false; },
      content: () => { this.tapTimeContent(); },
    })
    ContentDialog({
      shown: this.autoLockShown,
      title: $r('app.string.pref_auto_lock_prompt'),
      eid: 'auto_lock_dialog',
      onClose: () => { this.autoLockShown = false; },
      content: () => { this.autoLockContent(); },
    })
    ConfirmDialog({
      shown: this.disableShown,
      title: $r('app.string.disable_encryption'),
      message: $r('app.string.disable_encryption_description'),
      confirmLabel: $r('app.string.editor_yes'),
      cancelLabel: $r('app.string.editor_no'),
      destructive: true,
      onConfirm: () => {
        this.store.disableEncryption();
        this.prefs.setBackupsEnabled(false);
        this.disableShown = false;
        this.encrypted = false;
      },
      onCancel: () => {
        this.disableShown = false;
        if (this.store.isEncryptionEnabled()) {
          this.encrypted = true;
        }
      },
    })
    ConfirmDialog({
      shown: this.pinErrorShown,
      title: $r('app.string.pin_keyboard_error'),
      message: $r('app.string.pin_keyboard_error_description'),
      showCancel: false,
      onConfirm: () => { this.pinErrorShown = false; },
      onCancel: () => { this.pinErrorShown = false; },
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Security'), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            this.sections()
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        this.dialogs()
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onBackPressed(() => {
      // Back returns to the settings screen; there is no unsaved state to keep.
      this.pathStack.pop();
      return true;
    })
    .id('page_Security')
  }
}
