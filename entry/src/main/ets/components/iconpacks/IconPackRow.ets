// One installed icon pack on the Icon packs screen: the original's card_icon_pack.xml. Its name and
// version ("Name (vN)"), how many icons it holds, a divider, and the button that removes it (the
// original's button_delete). A tap on the row itself does nothing in the original; the row's id is
// what the spec's flow waits for, and the remove button carries its own id.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct IconPackRow {
  @Param index: number = 0;
  @Param name: string = '';
  @Param version: number = 0;
  /** How many icons the pack ships; the original's card_icon_pack.xml shows the plural "N icons". */
  @Param iconCount: number = 0;
  @Event onRemove: () => void = () => {
  };

  build() {
    Row({ space: Space.m }) {
      Column({ space: Space.xs }) {
        Text(`${this.name} (v${this.version})`)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
        Text(this.iconCount === 1 ? $r('app.string.icon_pack_info_one', this.iconCount)
          : $r('app.string.icon_pack_info_other', this.iconCount))
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Divider()
        .vertical(true)
        .height(Size.tap)
        .color(AppColors.divider)
        .margin({ left: Space.s, right: Space.s })

      IconButton({
        symbol: Icons.delete,
        label: $r('app.string.remove_icon_pack'),
        eid: `icon_pack_remove_${this.index}`,
        tint: AppColors.icon,
        onTap: () => {
          this.onRemove();
        },
      })
    }
    .id(`icon_pack_row_${this.index}`)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.s, top: Space.s, bottom: Space.s })
    .alignItems(VerticalAlign.Center)
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
  }
}
