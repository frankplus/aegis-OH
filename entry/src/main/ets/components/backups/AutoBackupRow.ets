// The original's "Automatically back up the vault" row: a cloud-upload icon, the title with its whole
// summary under it, and the switch. The kit's ToggleRow has no leading icon, and this row is the only
// one of the backups screen that carries one.
import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct AutoBackupRow {
  @Param isOn: boolean = false;
  /** Only an encrypted vault can be backed up, as the original's summary says. */
  @Param isEnabled: boolean = true;
  @Event onChange: (isOn: boolean) => void = (isOn: boolean) => {
  };

  build() {
    Row({ space: Space.m }) {
      SymbolGlyph(Icons.upload)
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
      Column({ space: Space.xs }) {
        Text($r('app.string.pref_backups_title'))
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
        Text($r('app.string.pref_backups_summary'))
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .id('backups_auto_toggle')
        .size({ width: Size.switchWidth, height: Size.switchHeight })
        .selectedColor(AppColors.brand)
        .enabled(this.isEnabled)
        .responseRegion({ x: -Space.s, y: -Space.m, width: Size.switchWidth + 2 * Space.s, height: Size.switchHeight + 2 * Space.m })
        .onChange((isOn: boolean) => {
          if (isOn !== this.isOn) {
            this.onChange(isOn);
          }
        })
    }
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.s })
    .onClick(() => {
      if (this.isEnabled) {
        this.onChange(!this.isOn);
      }
    })
  }
}
