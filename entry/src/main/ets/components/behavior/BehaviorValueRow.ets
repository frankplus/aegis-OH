// One row of the Behavior screen whose value is not a switch: a title with its whole summary under it,
// the way the original's preference rows carry their summary. The row is the tap target and opens the
// dialog that changes it; `summaryId` sits on the summary Text because a flow reads it there (the
// walker reads a node's own text, so the id cannot live on the Row).
import { AppColors, Size, Space, Type } from '../../theme/Theme';

@ComponentV2
export struct BehaviorValueRow {
  @Param title: ResourceStr = '';
  @Param summary: ResourceStr = '';
  /** The id a flow reads the row's value by; on the summary Text, not the Row. */
  @Param summaryId: string = '';
  @Event onTap: () => void = () => {
  };

  build() {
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
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .onClick(() => {
      this.onTap();
    })
  }
}
