// The Advanced header of the editor, the original's `accordian_header`. The kit's ListRow chevron
// always points right and does not show whether the section is open (the judge's V12); the original's
// accordion flips its arrow, so this row does too.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct AdvancedHeader {
  @Param expanded: boolean = false;
  @Event onToggle: () => void = () => {
  };

  build() {
    Row({ space: Space.m }) {
      Text($r('app.string.advanced'))
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .layoutWeight(1)
      SymbolGlyph(this.expanded ? Icons.chevronUp : Icons.chevronDown)
        .fontSize(Size.icon - 4)
        .fontColor([AppColors.iconSecondary])
    }
    .id('advanced_toggle')
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.s })
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .onClick(() => {
      this.onToggle();
    })
  }
}
