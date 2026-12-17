// Screen "Unlock": "Aegis". Unlock a vault that has a password: type it (later, biometrics too) to reach
// the entry list.
// Keep the root id 'page_Unlock', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Space } from '../theme/Theme';
import { AppBar, IconButton, Icons, PrimaryButton, TextField } from '../kit/Kit';
import { VaultStore } from '../model/VaultStore';
import { Prefs } from '../model/Prefs';
import { Biometric } from '../model/Biometric';

const DOMAIN = 0x0000;
const TAG = 'Unlock';

@ComponentV2
export struct UnlockPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local password: string = '';
  /** The wrong-password line under the field; empty until a submit has failed. */
  @Local error: ResourceStr = '';
  @Local busy: boolean = false;
  /** The vault holds a biometric slot: the lock screen offers the system's biometric prompt. */
  @Local biocan: boolean = false;
  /** `pref_pin_keyboard`: the password is numeric, so the platform's number keyboard is the one to show. */
  @Local pinKeyboard: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    const store = VaultStore.getInstance();
    store.init(context);
    this.biocan = store.canUnlockWithBiometrics() && Biometric.isAvailable();
    this.pinKeyboard = Prefs.getInstance().isPinKeyboardEnabled();
  }

  /**
   * Unlock the vault with what the user typed and go to the list. The scrypt runs on a worker, so this
   * waits. On success the lock screen is *replaced* by the list: Back there must not come back to it.
   * (When the vault was locked from the list the list is not below either: the lock action replaced it.)
   */
  private async submit(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const store = VaultStore.getInstance();
    const ok = await store.unlock(this.password);
    this.busy = false;
    if (!ok) {
      this.error = $r('app.string.invalid_password');
      return;
    }
    this.error = '';
    this.getUIContext().getFocusController().clearFocus();
    if (this.pathStack.getAllPathName().includes('EntryList')) {
      this.pathStack.popToName('EntryList');
    } else {
      this.pathStack.replacePathByName('EntryList', null, false);
    }
  }

  /**
   * Unlock with the system's biometric prompt, then go to the list the same way the password does.
   */
  private async submitBiometric(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const ok = await VaultStore.getInstance().unlockBiometric();
    this.busy = false;
    if (!ok) {
      this.error = $r('app.string.invalid_password');
      return;
    }
    this.error = '';
    this.getUIContext().getFocusController().clearFocus();
    if (this.pathStack.getAllPathName().includes('EntryList')) {
      this.pathStack.popToName('EntryList');
    } else {
      this.pathStack.replacePathByName('EntryList', null, false);
    }
  }

  /**
   * Back on the lock screen leaves the app, as the original's AuthActivity does: the vault is locked and
   * nothing else in it can be reached. (The original's lock screen has no back arrow either.)
   */
  private handleBack(): boolean {
    try {
      (this.getUIContext().getHostContext() as common.UIAbilityContext).terminateSelf();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'leaving the app failed: %{public}s', JSON.stringify(e));
    }
    return true;
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Unlock'), showBack: false })
          Scroll() {
            Column({ space: Space.xl }) {
              TextField({
                text: this.password,
                hint: $r('app.string.set_password'),
                error: this.error,
                errorId: 'unlock_error',
                inputType: this.pinKeyboard ? InputType.Number : InputType.Password,
                eid: 'unlock_password',
                onChange: (value: string) => {
                  this.password = value;
                  this.error = '';
                },
              })
              PrimaryButton({
                label: $r('app.string.unlock'),
                eid: 'unlock_submit',
                busy: this.busy,
                onTap: () => { this.submit(); },
              })
              if (this.biocan) {
                IconButton({
                  symbol: Icons.person,
                  label: $r('app.string.authentication_method_biometrics'),
                  eid: 'unlock_biometrics',
                  onTap: () => { this.submitBiometric(); },
                })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: Space.xxl, right: Space.xxl, top: Space.xxl })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onBackPressed(() => this.handleBack())
    .id('page_Unlock')
  }
}
