// The editor's Group row, the original's `text_group` in `text_group_layout`: it reads the groups the
// account is in (their names joined with ', ', or "No group"), and a tap anywhere on it opens the group
// dialog. The original's field is read-only — `setShowSoftInputOnFocus(false)` — so this is not a
// TextField: the dialog is the only way to change it.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct GroupRow {
  /** The groups' names joined with ', ', or the "No group" text; the page builds it. */
  @Param value: ResourceStr = '';
  @Event onTap: () => void = () => {
  };

  build() {
    Column({ space: Space.xs }) {
      Text($r('app.string.group'))
        .fontSize(Type.caption)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColors.textSecondary)
      Row({ space: Space.m }) {
        SymbolGlyph($r('sys.symbol.person_2'))
          .fontSize(Size.icon)
          .fontColor([AppColors.iconSecondary])
        Text(this.value)
          .id('entry_group_value')
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .constraintSize({ minHeight: 24 })
        SymbolGlyph(Icons.chevronRight)
          .fontSize(Size.icon - 4)
          .fontColor([AppColors.iconSecondary])
      }
      .id('entry_group')
      .width('100%')
      .height(Size.button)
      .padding({ left: Space.m, right: Space.m })
      .backgroundColor(AppColors.field)
      .borderRadius(Radius.m)
      .onClick(() => {
        this.onTap();
      })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }
}
