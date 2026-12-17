// Screen "Settings": the app's settings, the original's PreferencesActivity with its list of categories.
// Each row opens the screen of its category; this pass carries the ones the port has so far (Backups and
// Import & Export), and the rest arrive with their own screens.
import { common } from '@kit.AbilityKit';
import { AppColors, Radius, Space } from '../theme/Theme';
import { AppBar, ListRow } from '../kit/Kit';
import { VaultStore } from '../model/VaultStore';

@ComponentV2
export struct SettingsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_Settings'),
            onBack: () => { this.pathStack.pop(); },
          })
          Column() {
            Column() {
              ListRow({
                title: $r('app.string.title_Backups'),
                subtitle: $r('app.string.settings_backups_summary'),
                chevron: true,
                eid: 'settings_backups',
                onTap: () => { this.pathStack.pushPathByName('Backups', ''); },
              })
              Divider().color(AppColors.divider)
              ListRow({
                title: $r('app.string.title_ImportExport'),
                subtitle: $r('app.string.settings_import_export_summary'),
                chevron: true,
                eid: 'settings_import_export',
                onTap: () => { this.pathStack.pushPathByName('ImportExport', null); },
              })
            }
            .width('100%')
            .backgroundColor(AppColors.surface)
            .borderRadius(Radius.l)
            .clip(true)
          }
          .width('100%')
          .padding({ left: Space.l, right: Space.l, top: Space.s })
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Settings')
  }
}
