// Screen "Settings": the app's settings, the original's PreferencesActivity with its list of categories.
// Each row opens the screen of its category; this pass carries the ones the port has so far (Backups and
// Import & Export), and the rest arrive with their own screens.
import { common } from '@kit.AbilityKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, Icons } from '../kit/Kit';
import { VaultStore } from '../model/VaultStore';

@ComponentV2
export struct SettingsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
  }

  /** One category: its symbol, its name, its whole summary under it, and a chevron (the original's row). */
  @Builder
  categoryRow(eid: string, symbol: Resource, title: ResourceStr, summary: ResourceStr, onTap: () => void) {
    Row({ space: Space.m }) {
      SymbolGlyph(symbol)
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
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
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      SymbolGlyph(Icons.chevronRight)
        .fontSize(Size.icon - 4)
        .fontColor([AppColors.iconSecondary])
    }
    .id(eid)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .onClick(() => {
      onTap();
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_Settings'),
            onBack: () => { this.pathStack.pop(); },
          })
          Scroll() {
            Column() {
              // The original's preference rows show the summary under the title, where the kit's ListRow
              // puts it beside it: these two summaries are a whole sentence, and beside the title they
              // were cut mid-sentence ("enable participation in ...").
              this.categoryRow('settings_appearance', Icons.brush, $r('app.string.title_Appearance'),
                $r('app.string.settings_appearance_summary'), () => {
                  this.pathStack.pushPathByName('Appearance', null);
                })
              Divider().color(AppColors.divider)
              this.categoryRow('settings_behavior', Icons.tune, $r('app.string.pref_section_behavior_title'),
                $r('app.string.pref_section_behavior_summary'), () => {
                  this.pathStack.pushPathByName('Behavior', null);
                })
              Divider().color(AppColors.divider)
              this.categoryRow('settings_icon_packs', Icons.archive, $r('app.string.pref_section_icon_packs'),
                $r('app.string.pref_section_icon_packs_summary'), () => {
                  this.pathStack.pushPathByName('IconPacks', null);
                })
              Divider().color(AppColors.divider)
              this.categoryRow('settings_security', Icons.key, $r('app.string.pref_section_security_title'),
                $r('app.string.pref_section_security_summary'), () => {
                  this.pathStack.pushPathByName('Security', null);
                })
              Divider().color(AppColors.divider)
              this.categoryRow('settings_backups', Icons.upload, $r('app.string.title_Backups'),
                $r('app.string.settings_backups_summary'), () => {
                  this.pathStack.pushPathByName('Backups', '');
                })
              Divider().color(AppColors.divider)
              this.categoryRow('settings_import_export', Icons.document, $r('app.string.title_ImportExport'),
                $r('app.string.settings_import_export_summary'), () => {
                  this.pathStack.pushPathByName('ImportExport', null);
                })
              Divider().color(AppColors.divider)
              this.categoryRow('settings_audit_log', Icons.history, $r('app.string.pref_section_audit_log_title'),
                $r('app.string.pref_section_audit_log_summary'), () => {
                  this.pathStack.pushPathByName('AuditLog', null);
                })
            }
            .width('100%')
            .backgroundColor(AppColors.surface)
            .borderRadius(Radius.l)
            .clip(true)
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
          .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xl })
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
