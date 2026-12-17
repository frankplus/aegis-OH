// One row of the groups screen: the original's `card_group.xml` — the group's name on the left, an edit icon,
// a thin line, and a delete icon in the danger colour on the right. A tap anywhere on the name opens the rename
// dialog (the flow F47 does that), and the icons do the same and ask to remove the group.
import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct GroupManagerRow {
  /** The group's place in the list; the ids of the row and of its texts are built from it. */
  @Param index: number = 0;
  @Param name: string = '';
  @Event onRename: () => void = () => {
  };
  @Event onDelete: () => void = () => {
  };

  build() {
    Row() {
      Text(this.name)
        .id(`group_name_${this.index}`)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .constraintSize({ minHeight: 24 })
        .padding({ left: Space.l, right: Space.m })
      IconButton({
        symbol: Icons.edit,
        label: $r('app.string.rename_group'),
        eid: `group_edit_${this.index}`,
        onTap: () => { this.onRename(); },
      })
      Divider()
        .vertical(true)
        .height(Size.tap)
        .color(AppColors.divider)
      IconButton({
        symbol: Icons.delete,
        label: $r('app.string.remove_group'),
        eid: `group_delete_${this.index}`,
        tint: AppColors.danger,
        onTap: () => { this.onDelete(); },
      })
    }
    .id(`group_row_${this.index}`)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .alignItems(VerticalAlign.Center)
    .padding({ right: Space.s })
    .onClick(() => {
      this.onRename();
    })
  }
}
