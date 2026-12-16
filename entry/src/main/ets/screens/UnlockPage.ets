// Screen "Unlock": "Aegis". Unlock a vault that has a password: type it (later, biometrics too) to reach
// the entry list.
// Keep the root id 'page_Unlock', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { AppColors, Space } from '../theme/Theme';
import { AppBar, PrimaryButton, TextField } from '../kit/Kit';
import { VaultStore } from '../model/VaultStore';

@ComponentV2
export struct UnlockPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local password: string = '';
  /** The wrong-password line under the field; empty until a submit has failed. */
  @Local error: ResourceStr = '';
  @Local busy: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
  }

  /**
   * Unlock the vault with what the user typed and go to the list. The scrypt runs on a worker, so this
   * waits. On success: back to the list that is already below this screen, or on top of it when the app
   * opened on Unlock.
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
      this.pathStack.pushPathByName('EntryList', null);
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Unlock'), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            Column({ space: Space.xl }) {
              TextField({
                text: this.password,
                hint: $r('app.string.set_password'),
                error: this.error,
                errorId: 'unlock_error',
                inputType: InputType.Password,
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
    .id('page_Unlock')
  }
}
