// One row of the Appearance screen whose value is not a switch: the setting's title with its whole summary
// under it, the way the original's preference rows carry their summary. The row is the tap target and opens
// the dialog (or the group manager) that changes it; `summaryId` sits on the summary Text because a flow
// reads or taps it there (the walker reads a node's own text, so the id cannot live on the Row).
import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct AppearanceValueRow {
  @Param title: ResourceStr = '';
  @Param summary: ResourceStr = '';
  /** The id a flow reads the row's value by; on the summary Text, not the Row. */
  @Param summaryId: string = '';
  /** A row that opens another screen carries a chevron. */
  @Param chevron: boolean = false;
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: Space.m }) {
      Column({ space: Space.xs }) {
        Text(this.title)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.summary)
          .id(this.summaryId)
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .width('100%')
          .maxLines(3)
          .constraintSize({ minHeight: 24 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.chevron) {
        SymbolGlyph(Icons.chevronRight)
          .fontSize(Size.icon - 4)
          .fontColor([AppColors.iconSecondary])
      }
    }
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .onClick(() => {
      this.onTap();
    })
  }
}
