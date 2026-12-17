// Screen "Appearance": the app's look, the original's AppearancePreferencesFragment. This pass carries the
// row that opens the group manager (the original's "Edit groups"); the theme, the language and the rest of
// the appearance settings come with this screen's own slice.
// Keep the root id 'page_Appearance' and this frame (Stack > Column > AppBar, then the content).
import { common } from '@kit.AbilityKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, Icons } from '../kit/Kit';
import { VaultStore } from '../model/VaultStore';

@ComponentV2
export struct AppearancePage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
  }

  /** One setting: its name and its whole summary under it, as the settings screen's categories are drawn. */
  @Builder
  settingRow(eid: string, title: ResourceStr, summary: ResourceStr, onTap: () => void) {
    Column({ space: Space.xs }) {
      Text(title)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(summary)
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .maxLines(3)
    }
    .id(eid)
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .onClick(() => {
      onTap();
    })
  }

  build() {
    NavDestination() {
      Column() {
        AppBar({
          title: $r('app.string.title_Appearance'),
          titleId: 'appearance_title',
          onBack: () => { this.pathStack.pop(); },
        })
        Column() {
          Column() {
            this.settingRow('appearance_edit_groups', $r('app.string.preference_manage_groups'),
              $r('app.string.preference_manage_groups_summary'), () => {
                this.pathStack.pushPathByName('GroupManager', null);
              })
          }
          .width('100%')
          .backgroundColor(AppColors.surface)
          .borderRadius(Radius.l)
          .clip(true)
        }
        .width('100%')
        .padding({ left: Space.l, right: Space.l, top: Space.s })
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Appearance')
  }
}
