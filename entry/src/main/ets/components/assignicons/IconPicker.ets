// The icon chooser, the original's IconPickerDialog: a sheet over the screen holding the pack's name
// as a button (its menu switches packs), a search field and a grid of the chosen pack's icons. A tap
// on an icon closes the sheet and hands the icon to the page; a tap on a category's name expands or
// collapses it, as the original's IconAdapter does. This is the sheet's content only: the page owns
// the sheet and the state behind it (the chosen pack, the query, which sections are open).
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';
import { EntryIcon } from '../icons/EntryIcon';
import { IconPack, IconPacks, PackIcon, suggestedIcons } from '../../model/IconPacks';

/** One icon column of the grid, the original's 75dp cell. */
const CELL_SIZE: number = 75;
/** The icons of a cell are drawn at this size. */
const CELL_ICON: number = 48;
/** How tall the grid is: the sheet is as tall as its content, and this keeps it above the keyboard. */
const GRID_HEIGHT: number = 300;
/** The section of the icons the pack suggests for the entry's issuer (the original's "Suggested"). */
export const SUGGESTED_KEY: string = 'suggested';

/** One cell of the grid: a section's header, or one of the pack's icons. */
export class PickerCell {
  /** A section header: `label` is its name and `key` its identity for the expand and collapse. */
  header: boolean = false;
  label: ResourceStr = '';
  key: string = '';
  /** An icon of the pack; its element id is icon_<iconIndex>. */
  icon: PackIcon | null = null;
  iconIndex: number = -1;
  /** A header's state: the original's collapsed categories show their name and a turned arrow. */
  expanded: boolean = false;
}

function headerCell(label: ResourceStr, key: string, expanded: boolean): PickerCell {
  const cell = new PickerCell();
  cell.header = true;
  cell.label = label;
  cell.key = key;
  cell.expanded = expanded;
  return cell;
}

function iconCell(icon: PackIcon, index: number): PickerCell {
  const cell = new PickerCell();
  cell.icon = icon;
  cell.iconIndex = index;
  return cell;
}

/** A category's name; the original calls the icons without one "Uncategorized". */
function categoryLabel(category: string): ResourceStr {
  return category.length > 0 ? category : $r('app.string.assign_icons_uncategorized');
}

/**
 * What the grid shows, as the original's `IconAdapter` builds it: with a query, the pack's icons that
 * match it (its `getSuggestedIcons`, which is also how the original searches); without one, the icons
 * the pack suggests for the entry's issuer first, then the rest grouped by category, each category
 * starting collapsed as the original's do.
 */
export function buildPickerCells(pack: IconPack, issuer: string, query: string,
  expanded: string[]): PickerCell[] {
  const cells: PickerCell[] = [];
  let index = 0;
  if (query.length > 0) {
    for (const icon of suggestedIcons(pack, query)) {
      cells.push(iconCell(icon, index));
      index++;
    }
    return cells;
  }
  const suggested = suggestedIcons(pack, issuer);
  if (suggested.length > 0) {
    const open = expanded.includes(SUGGESTED_KEY);
    cells.push(headerCell($r('app.string.assign_icons_suggested'), SUGGESTED_KEY, open));
    if (open) {
      for (const icon of suggested) {
        cells.push(iconCell(icon, index));
        index++;
      }
    }
  }
  const sorted = pack.icons.slice();
  sorted.sort((a: PackIcon, b: PackIcon) => {
    if (a.category !== b.category) {
      return a.category < b.category ? -1 : 1;
    }
    if (a.name !== b.name) {
      return a.name < b.name ? -1 : 1;
    }
    return 0;
  });
  let category = '';
  let key = '';
  let open = false;
  let started = false;
  for (const icon of sorted) {
    if (!started || icon.category !== category) {
      started = true;
      category = icon.category;
      key = `category:${category}`;
      open = expanded.includes(key);
      cells.push(headerCell(categoryLabel(category), key, open));
    }
    if (open) {
      cells.push(iconCell(icon, index));
      index++;
    }
  }
  return cells;
}

@ComponentV2
export struct IconPicker {
  /** The account whose icon is being picked: the pack's icons for its issuer come first. */
  @Param issuer: string = '';
  /** The pack and the icon the user picked, as the original's dialog reports them. */
  @Event onPick: (pack: IconPack, icon: PackIcon) => void = (pack: IconPack, icon: PackIcon) => {
  };
  /**
   * The chooser's own state. It lives here and not on the page because a sheet's content is built once,
   * when it opens, and is never rebuilt from the page's state: only what this component observes itself
   * (its @Local fields) redraws the grid.
   */
  @Local packs: IconPack[] = [];
  @Local packIndex: number = 0;
  @Local query: string = '';
  @Local expanded: string[] = [SUGGESTED_KEY];
  @Local cells: PickerCell[] = [];
  @Local packMenuShown: boolean = false;

  aboutToAppear(): void {
    this.packs = IconPacks.getPacks();
    this.packIndex = 0;
    this.rebuild();
  }

  private pack(): IconPack | null {
    if (this.packs.length === 0) {
      return null;
    }
    const index = this.packIndex >= 0 && this.packIndex < this.packs.length ? this.packIndex : 0;
    return this.packs[index];
  }

  private rebuild(): void {
    const pack = this.pack();
    if (pack === null) {
      this.cells = [];
      return;
    }
    this.cells = buildPickerCells(pack, this.issuer, this.query, this.expanded);
  }

  private setQuery(value: string): void {
    this.query = value;
    this.rebuild();
  }

  private toggleCategory(key: string): void {
    this.expanded = this.expanded.includes(key)
      ? this.expanded.filter((k) => k !== key)
      : this.expanded.concat([key]);
    this.rebuild();
  }

  private choosePack(index: number): void {
    this.packIndex = index;
    this.rebuild();
  }

  private pathOf(cell: PickerCell): string {
    const pack = this.pack();
    return cell.icon !== null && pack !== null ? pack.iconPath(cell.icon) : '';
  }

  private nameOf(cell: PickerCell): string {
    return cell.icon !== null ? cell.icon.name : '';
  }

  private keyOf(cell: PickerCell): string {
    return `${cell.header}_${cell.key}_${cell.iconIndex}_${cell.icon !== null ? cell.icon.relFilename : ''}_${cell.expanded}`;
  }

  /** The pack's name: a button, and the menu of the installed packs opens from it. */
  @Builder
  packButton() {
    Row({ space: Space.xs }) {
      Text(this.pack() !== null ? (this.pack() as IconPack).name : '')
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      SymbolGlyph(Icons.more)
        .fontSize(Type.secondary)
        .fontColor([AppColors.iconSecondary])
    }
    .id('icon_pack_button')
    .constraintSize({ minHeight: Size.tap })
    .padding({ left: Space.m, right: Space.m })
    .backgroundColor(AppColors.field)
    .borderRadius(Radius.pill)
    .onClick(() => {
      this.packMenuShown = true;
    })
    .bindMenu(this.packMenuShown, this.packMenu, {
      onDisappear: () => {
        this.packMenuShown = false;
      },
    })
  }

  @Builder
  packMenu() {
    Menu() {
      Repeat<IconPack>(this.packs)
        .each((ri: RepeatItem<IconPack>) => {
          MenuItem({ content: ri.item.name })
            .id(`icon_pack_${ri.index}`)
            .onClick(() => {
              this.packMenuShown = false;
              this.choosePack(ri.index);
            })
        })
        .key((item: IconPack) => item.uuid)
    }
  }

  /** The original's TextInputLayout with its "Search" hint and its clear button. */
  @Builder
  searchField() {
    Row({ space: Space.s }) {
      SymbolGlyph(Icons.search)
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
      TextInput({ text: this.query, placeholder: $r('app.string.search') })
        .id('icon_search')
        .placeholderColor(AppColors.textTertiary)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .backgroundColor(Color.Transparent)
        .layoutWeight(1)
        .onChange((value: string) => {
          this.setQuery(value);
        })
      if (this.query.length > 0) {
        IconButton({
          symbol: Icons.closeCircle,
          label: $r('app.string.clear'),
          eid: 'icon_search_clear',
          onTap: () => {
            this.setQuery('');
          },
        })
      }
    }
    .width('100%')
    .height(Size.button)
    .padding({ left: Space.m, right: Space.m })
    .backgroundColor(AppColors.field)
    .borderRadius(Radius.pill)
  }

  @Builder
  grid() {
    Scroll() {
      Flex({ wrap: FlexWrap.Wrap }) {
        Repeat<PickerCell>(this.cells)
          .each((ri: RepeatItem<PickerCell>) => {
            if (ri.item.header) {
              Row({ space: Space.s }) {
                Text(ri.item.label)
                  .fontSize(Type.body)
                  .fontColor(AppColors.textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                SymbolGlyph(ri.item.expanded ? Icons.chevronDown : Icons.chevronRight)
                  .fontSize(Size.icon)
                  .fontColor([AppColors.iconSecondary])
              }
              .id(`icon_category_${ri.index}`)
              .width('100%')
              .constraintSize({ minHeight: Size.tap })
              .padding({ left: Space.xs, right: Space.xs })
              .onClick(() => {
                this.toggleCategory(ri.item.key);
              })
            } else {
              Column({ space: Space.xs }) {
                EntryIcon({
                  path: this.pathOf(ri.item),
                  dim: CELL_ICON,
                  eid: `icon_${ri.item.iconIndex}`,
                })
                Text(this.nameOf(ri.item))
                  .fontSize(Type.caption)
                  .fontColor(AppColors.textSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .constraintSize({ minHeight: 20 })
              }
              .width(CELL_SIZE)
              .padding(Space.xs)
              .onClick(() => {
                const icon = ri.item.icon;
                const pack = this.pack();
                if (icon !== null && pack !== null) {
                  this.onPick(pack, icon);
                }
              })
            }
          })
          .key((item: PickerCell) => this.keyOf(item))
      }
      .width('100%')
    }
    .width('100%')
    .height(GRID_HEIGHT)
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  build() {
    Column({ space: Space.m }) {
      this.packButton()
      this.searchField()
      if (this.packs.length > 0) {
        this.grid()
      } else {
        Text($r('app.string.icon_picker_no_packs'))
          .fontSize(Type.body)
          .fontColor(AppColors.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Center)
          .constraintSize({ minHeight: Size.row })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ left: Space.l, right: Space.l, top: Space.m })
  }
}
