// Screen "Intro": The first launch: a short wizard that explains the app, lets an Aegis vault be imported, chooses how the vault is protected and sets a password, and finishes into the entry list.
// Keep the root id 'page_Intro', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
// Back on this (home) screen leaves the app unless a handler consumes it: import { BackBridge } from '../common/BackBridge'
// and BackBridge.set(() => boolean) in aboutToAppear (return true when you left a mode, such as a selection; the kit's overlay parts close on Back by themselves), BackBridge.set(null) in aboutToDisappear.
// This screen is not inside a NavDestination, so it has no onShown. To reload when the user comes back from a pushed screen:
// import { HomeShown } from '../common/BackBridge', HomeShown.set(() => { this.reload(); }) in aboutToAppear, HomeShown.set(null) in aboutToDisappear.
//
// The original (com.beemdevelopment.aegis.ui.IntroActivity) has no title bar: its four slides carry their
// own headings, so this port leaves the AppBar out and keeps the shell's Stack > Column frame.
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { picker } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { ChoiceRow, Icons, SecondaryButton, Snackbar, ToggleRow } from '../kit/Kit';
import { PasswordField } from '../components/intro/PasswordField';
import { IntroNavButton } from '../components/intro/IntroNavButton';
import { StepIndicator } from '../components/intro/StepIndicator';
import { BackBridge, HomeShown } from '../common/BackBridge';
import { VaultStore } from '../model/VaultStore';

const DOMAIN = 0x0000;
const TAG = 'Intro';
/** The welcome slide's logo: the app icon, at the 210 dp the original's layout gives it. */
const LOGO_SIZE: number = 210;
/** The wizard's steps: 0 Welcome, 1 how the vault is protected, 2 the password. */
const STEP_WELCOME: number = 0;
const STEP_SECURITY: number = 1;
const STEP_PASSWORD: number = 2;
/** How the vault is protected, as SecurityPickerSlide's cryptType names them. */
const METHOD_NONE: string = 'none';
const METHOD_PASSWORD: string = 'password';
const METHOD_BIOMETRIC: string = 'biometric';
/** How long a message stays at the bottom. */
const ERROR_MILLIS: number = 4000;

@ComponentV2
export struct IntroPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local step: number = STEP_WELCOME;
  @Local method: string = METHOD_PASSWORD;
  @Local password: string = '';
  @Local confirm: string = '';
  @Local showPassword: boolean = false;
  /** The two password fields do not hold the same text: the confirm field says so. */
  @Local mismatch: boolean = false;
  @Local errorMessage: ResourceStr = '';
  /** The page was left. */
  private disposed: boolean = false;
  /** The wizard is over: a vault it found was opened, so it must not set another one up. */
  private vaultOpened: boolean = false;
  private errorTimer: number = -1;

  aboutToAppear(): void {
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
    BackBridge.set(() => this.handleBack());
    HomeShown.set(() => { this.openVault(); });
    // The host tells the home screen it is in front again when its navigation bar is shown; this second
    // call covers the case where that notification came before aboutToAppear registered the listener.
    setTimeout(() => { this.openVault(); }, 0);
  }

  aboutToDisappear(): void {
    this.disposed = true;
    BackBridge.set(null);
    HomeShown.set(null);
    this.clearErrorTimer();
  }

  private clearErrorTimer(): void {
    if (this.errorTimer >= 0) {
      clearTimeout(this.errorTimer);
      this.errorTimer = -1;
    }
  }

  private showError(message: ResourceStr): void {
    this.errorMessage = message;
    this.clearErrorTimer();
    this.errorTimer = setTimeout(() => {
      this.errorMessage = '';
      this.errorTimer = -1;
    }, ERROR_MILLIS);
  }

  /**
   * The wizard is the first launch only (the intro sets a vault up). An Aegis vault that exists means the
   * user is past it: the vault opens, on the unlock screen when it has a password, as the original does
   * when it finds a vault (and as the walker expects of a launch on the seeded app).
   */
  private async openVault(): Promise<void> {
    if (this.disposed || this.vaultOpened) {
      return;
    }
    const store = VaultStore.getInstance();
    if (!store.isSetUp()) {
      return;
    }
    this.vaultOpened = true;
    if (store.isEncrypted()) {
      this.pathStack.pushPathByName('Unlock', null);
      return;
    }
    await store.unlock('');
    this.pathStack.pushPathByName('EntryList', '');
  }

  /** Back leaves a step of the wizard before it leaves the app. */
  private handleBack(): boolean {
    if (this.step > STEP_WELCOME) {
      this.step = this.step - 1;
      return true;
    }
    return false;
  }

  private previous(): void {
    if (this.step > STEP_WELCOME) {
      this.step = this.step - 1;
    }
  }

  private async next(): Promise<void> {
    if (this.step === STEP_WELCOME) {
      this.step = STEP_SECURITY;
      return;
    }
    if (this.step === STEP_SECURITY) {
      if (this.method === METHOD_NONE) {
        await this.startVault('');
        return;
      }
      this.step = STEP_PASSWORD;
      return;
    }
    if (this.password.length === 0 || this.password !== this.confirm) {
      this.mismatch = true;
      return;
    }
    this.mismatch = false;
    this.getUIContext().getFocusController().clearFocus();
    await this.startVault(this.password);
  }

  /** Start the vault under `password` (empty: not encrypted) and go on to the entries. */
  private async startVault(password: string): Promise<void> {
    try {
      await VaultStore.getInstance().create(password);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'creating the vault failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.intro_vault_init_error'));
      return;
    }
    this.pathStack.pushPathByName('EntryList', '');
  }

  /**
   * "Import Aegis vault": the user picks the file with the platform's picker, as the original does. The
   * data layer has no way to install a vault file (VaultStore keeps the vault it wrote only), so a file
   * that comes back cannot be imported and the wizard says so instead of pretending to have imported it.
   */
  private onImport(): void {
    try {
      const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      const context = this.getUIContext().getHostContext() as common.Context;
      new picker.DocumentViewPicker(context).select(options).then((uris: string[]) => {
        if (uris.length === 0) {
          return;
        }
        this.showError($r('app.string.intro_import_error'));
      }).catch((e: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'picking the vault file failed: %{public}s', JSON.stringify(e));
        this.showError($r('app.string.intro_import_error'));
      });
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the file picker is unavailable: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.intro_import_error'));
    }
  }

  @Builder
  slideTitle(title: ResourceStr) {
    Text(title)
      .fontSize(Type.title)
      .fontWeight(FontWeight.Bold)
      .fontColor(AppColors.textPrimary)
      .width('100%')
      .textAlign(TextAlign.Center)
      .margin({ top: Space.xxl, bottom: Space.m })
  }

  @Builder
  welcomeStep() {
    Column() {
      Text($r('app.string.welcome'))
        .id('intro_welcome')
        .fontSize(Type.title)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.textPrimary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: Space.xxl })
      Text($r('app.string.app_description'))
        .fontSize(Type.body)
        .fontColor(AppColors.textSecondary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: Space.m })
      Image($r('app.media.foreground'))
        .width(LOGO_SIZE)
        .height(LOGO_SIZE)
        .objectFit(ImageFit.Contain)
        .margin({ top: Space.xxl })
      Blank()
      SecondaryButton({
        label: $r('app.string.import_vault'),
        eid: 'intro_import',
        fill: false,
        onTap: () => { this.onImport(); },
      })
      Text($r('app.string.import_vault_hint'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: Space.s })
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .padding({ left: Space.xxl, right: Space.xxl, top: Space.s, bottom: Space.l })
  }

  @Builder
  securityStep() {
    Scroll() {
      Column({ space: Space.m }) {
        this.slideTitle($r('app.string.choose_authentication_method'))
        Text($r('app.string.authentication_method_explanation'))
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .width('100%')
        Column() {
          ChoiceRow({
            title: $r('app.string.authentication_method_none'),
            subtitle: $r('app.string.authentication_method_none_description'),
            selected: this.method === METHOD_NONE,
            eid: 'security_none',
            onTap: () => { this.method = METHOD_NONE; },
          })
          Divider().color(AppColors.divider).margin({ left: Space.l })
          ChoiceRow({
            title: $r('app.string.authentication_method_password'),
            subtitle: $r('app.string.authentication_method_password_description'),
            selected: this.method === METHOD_PASSWORD,
            eid: 'security_password',
            onTap: () => { this.method = METHOD_PASSWORD; },
          })
          Divider().color(AppColors.divider).margin({ left: Space.l })
          ChoiceRow({
            title: $r('app.string.authentication_method_biometrics'),
            subtitle: $r('app.string.authentication_method_biometrics_description'),
            selected: this.method === METHOD_BIOMETRIC,
            eid: 'security_biometric',
            onTap: () => { this.method = METHOD_BIOMETRIC; },
          })
        }
        .width('100%')
        .backgroundColor(AppColors.surface)
        .borderRadius(Radius.l)
        .margin({ top: Space.m })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Space.xl)
    }
    .width('100%')
    .layoutWeight(1)
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  passwordStep() {
    Scroll() {
      Column({ space: Space.m }) {
        this.slideTitle($r('app.string.choose_authentication_method'))
        Text($r('app.string.authentication_method_password_explanation'))
          .fontSize(Type.body)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.danger)
          .width('100%')
        PasswordField({
          text: this.password,
          placeholder: $r('app.string.set_password'),
          eid: 'intro_password',
          revealed: this.showPassword,
          onChange: (value: string) => {
            this.password = value;
            this.mismatch = false;
          },
        })
        PasswordField({
          text: this.confirm,
          placeholder: $r('app.string.set_password_confirm'),
          eid: 'intro_password_confirm',
          revealed: this.showPassword,
          error: this.mismatch ? $r('app.string.password_equality_error') : '',
          onChange: (value: string) => {
            this.confirm = value;
            this.mismatch = false;
          },
        })
        ToggleRow({
          title: $r('app.string.show_password'),
          isOn: this.showPassword,
          eid: 'show_password',
          onChange: (isOn: boolean) => { this.showPassword = isOn; },
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(Space.xl)
    }
    .width('100%')
    .layoutWeight(1)
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  bottomBar() {
    Row() {
      IntroNavButton({
        symbol: Icons.back,
        label: $r('app.string.kit_back'),
        eid: 'intro_back',
        shown: this.step > STEP_WELCOME,
        onTap: () => { this.previous(); },
      })
      StepIndicator({ current: this.step })
      IntroNavButton({
        symbol: Icons.forward,
        label: $r('app.string.next'),
        eid: 'intro_next',
        onTap: () => { this.next(); },
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.l })
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        if (this.step === STEP_WELCOME) {
          this.welcomeStep()
        } else if (this.step === STEP_SECURITY) {
          this.securityStep()
        } else {
          this.passwordStep()
        }
        this.bottomBar()
      }
      .width('100%')
      .height('100%')

      if (this.errorMessage !== '') {
        Snackbar({
          message: this.errorMessage,
          eid: 'intro_error',
          messageId: 'intro_error_message',
          lifted: false,
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.background)
    // A third call, once the page is on the screen: whichever of these comes first, the wizard opens an
    // existing vault (the push above is guarded, so the others are no-ops).
    .onAppear(() => { this.openVault(); })
    .id('page_Intro')
  }
}
