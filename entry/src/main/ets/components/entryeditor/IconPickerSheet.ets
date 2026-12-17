// The icon chooser, the original's `IconPickerDialog`: a bottom sheet with the pack's name, a search
// field and a grid of the pack's icons. The search behaves as the original's `IconAdapter.setQuery`
// does — it matches the pack's icons by their issuer names — and the grid is flat, so its first cell is
// `icon_0`. A tap on a cell gives the pack and the icon to the page, which reads the icon's bytes.
import { AppColors, Radius, Space, Type } from '../../theme/Theme';
import { TextField } from '../../kit/Kit';
import { EntryIcon } from '../icons/EntryIcon';
import { IconPack, IconPacks, PackIcon, suggestedIcons } from '../../model/IconPacks';

/** The grid: four columns, as tall as the original's list shows before it scrolls. */
const COLUMNS = '1fr 1fr 1fr 1fr';
const GRID_HEIGHT = 340;
const CELL_ICON = 44;

@ComponentV2
export struct IconPickerSheet {
  /** The account's issuer: the pack's icons for it are shown first, as the original's "Suggested". */
  @Param issuer: string = '';
  @Event onPick: (pack: IconPack, icon: PackIcon) => void = (pack: IconPack, icon: PackIcon) => {
  };
  @Local query: string = '';
  @Local pack: IconPack = new IconPack();
  @Local hasPack: boolean = false;

  aboutToAppear(): void {
    const pack = IconPacks.getDefaultPack();
    if (pack !== null) {
      this.pack = pack;
      this.hasPack = true;
    }
  }

  /**
   * What the grid holds: with a search, the pack's icons matching it; without one, the icons the account's
   * issuer suggests and then the rest of the pack. The original shows category headers between them; a flat
   * grid keeps the first cell an icon (the flow taps `icon_0`).
   */
  private icons(): PackIcon[] {
    if (!this.hasPack) {
      return [];
    }
    if (this.query.length > 0) {
      return suggestedIcons(this.pack, this.query);
    }
    const out: PackIcon[] = suggestedIcons(this.pack, this.issuer);
    for (const icon of this.pack.icons) {
      if (!out.some((i) => i.relFilename === icon.relFilename)) {
        out.push(icon);
      }
    }
    return out;
  }

  build() {
    Column({ space: Space.m }) {
      if (!this.hasPack) {
        Text($r('app.string.icon_picker_no_packs'))
          .id('icon_picker_empty')
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .width('100%')
          .constraintSize({ minHeight: 24 })
      } else {
        Text(this.pack.name)
          .fontSize(Type.caption)
          .fontColor(AppColors.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Center)
          .constraintSize({ minHeight: 24 })
        TextField({
          label: $r('app.string.search'),
          text: this.query,
          eid: 'icon_search',
          onChange: (value: string) => {
            this.query = value;
          },
        })
        Grid() {
          Repeat<PackIcon>(this.icons())
            .each((ri: RepeatItem<PackIcon>) => {
              GridItem() {
                Column({ space: Space.xs }) {
                  EntryIcon({
                    path: this.pack.iconPath(ri.item),
                    dim: CELL_ICON,
                  })
                  Text(ri.item.name)
                    .fontSize(Type.caption)
                    .fontColor(AppColors.textSecondary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .textAlign(TextAlign.Center)
                    .width('100%')
                }
                .width('100%')
                .height(CELL_ICON + Space.xl)
                .justifyContent(FlexAlign.Center)
              }
              .id(`icon_${ri.index}`)
              .backgroundColor(AppColors.surface)
              .borderRadius(Radius.m)
              .onClick(() => {
                this.onPick(this.pack, ri.item);
              })
            })
            .key((item: PackIcon) => item.relFilename)
        }
        .id('icon_grid')
        .columnsTemplate(COLUMNS)
        .rowsGap(Space.s)
        .columnsGap(Space.s)
        .width('100%')
        .height(GRID_HEIGHT)
        .scrollBar(BarState.Off)
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: Space.l, right: Space.l })
  }
}
