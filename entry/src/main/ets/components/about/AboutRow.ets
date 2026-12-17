// One row of the About screen: a leading symbol, then the row's title and an optional second line under
// it, as the original's `content_about.xml` builds every row (an icon on the left and a title with a
// caption under it). The whole row is the tap target; `eid` is the row and `titleId` / `subtitleId` are
// its two texts, for a flow that reads one.
import { AppColors, Space, Size, Type } from '../../theme/Theme';

@ComponentV2
export struct AboutRow {
  /** The leading symbol (the original's row icon). */
  @Param @Require symbol: Resource;
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  /** The row's id (the tap target). */
  @Param eid: string = '';
  /** The title text's id. */
  @Param titleId: string = '';
  /** The second line's id (the value a flow reads, e.g. `about_version`). */
  @Param subtitleId: string = '';
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: Space.l }) {
      SymbolGlyph(this.symbol)
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
      Column({ space: Space.xs }) {
        Text(this.title)
          .id(this.titleId)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
        if (this.subtitle !== '') {
          Text(this.subtitle)
            .id(this.subtitleId)
            .fontSize(Type.secondary)
            .fontColor(AppColors.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .constraintSize({ minHeight: 24 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .id(this.eid)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .onClick(() => {
      this.onTap();
    })
  }
}
