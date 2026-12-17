// One account on the Assign icons screen: the original's card_assign_icon_entry.xml. Its issuer and
// account name, the icon it has now, an arrow, the icon it would get, and the button that drops the
// pick (the original's btnReset, which clears the pending icon). A tap anywhere on the card opens the
// icon chooser for it. The card is the row's tap target.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';
import { EntryIcon } from '../icons/EntryIcon';

/** The avatar colours of a row without an icon, as the entry list draws them. */
const AVATARS: Resource[] = [
  $r('app.color.avatar_0'), $r('app.color.avatar_1'), $r('app.color.avatar_2'), $r('app.color.avatar_3'),
  $r('app.color.avatar_4'), $r('app.color.avatar_5'), $r('app.color.avatar_6'), $r('app.color.avatar_7'),
];
/** Both icons are drawn at this size. */
const ICON_DIM: number = 40;

@ComponentV2
export struct AssignIconRow {
  @Param index: number = 0;
  @Param issuer: string = '';
  @Param name: string = '';
  /** The entry's own icon: its base64 bytes, its MIME type and its hash (the cache file's name). */
  @Param icon: string = '';
  @Param iconMime: string = '';
  @Param iconHash: string = '';
  /** The file of the icon picked for this entry; '' while it keeps the one it has. */
  @Param pendingPath: string = '';
  @Event onTap: () => void = () => {
  };
  @Event onReset: () => void = () => {
  };

  private initial(): string {
    if (this.issuer.length > 0) {
      return this.issuer.substring(0, 1).toUpperCase();
    }
    if (this.name.length > 0) {
      return this.name.substring(0, 1).toUpperCase();
    }
    return '?';
  }

  private avatarColor(): Resource {
    let hash = 0;
    const text = this.issuer.length > 0 ? this.issuer : this.name;
    for (let i = 0; i < text.length; i++) {
      hash = (hash * 31 + text.charCodeAt(i)) >>> 0;
    }
    return AVATARS[hash % AVATARS.length];
  }

  /** The icon the entry has now: its own picture, or its avatar when it has none. */
  @Builder
  currentIcon() {
    if (this.icon.length > 0) {
      EntryIcon({
        icon: this.icon,
        iconMime: this.iconMime,
        iconHash: this.iconHash,
        dim: ICON_DIM,
        eid: `assign_old_icon_${this.index}`,
      })
    } else {
      Text(this.initial())
        .fontSize(Type.subtitle)
        .fontColor($r('app.color.avatar_text'))
        .width(ICON_DIM)
        .height(ICON_DIM)
        .borderRadius(Radius.pill)
        .backgroundColor(this.avatarColor())
        .textAlign(TextAlign.Center)
    }
  }

  /** The icon it would get; an empty mark while nothing has been picked for it. */
  @Builder
  newIcon() {
    if (this.pendingPath.length > 0) {
      EntryIcon({ path: this.pendingPath, dim: ICON_DIM, eid: `assign_icon_${this.index}` })
    } else {
      Row() {
        SymbolGlyph(Icons.circle)
          .fontSize(ICON_DIM - 12)
          .fontColor([AppColors.iconSecondary])
      }
      .width(ICON_DIM)
      .height(ICON_DIM)
      .justifyContent(FlexAlign.Center)
    }
  }

  build() {
    Column({ space: Space.s }) {
      Text(this.issuer)
        .id(`assign_issuer_${this.index}`)
        .fontSize(Type.subtitle)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .constraintSize({ minHeight: 24 })
      Text(this.name)
        .id(`assign_account_${this.index}`)
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .constraintSize({ minHeight: 24 })

      Row({ space: Space.m }) {
        this.currentIcon()
        SymbolGlyph(Icons.forward)
          .fontSize(Size.icon + 8)
          .fontColor([AppColors.iconSecondary])
        this.newIcon()
        Blank()
        if (this.pendingPath.length > 0) {
          IconButton({
            symbol: Icons.undo,
            label: $r('app.string.assign_icons_reset'),
            eid: `assign_reset_${this.index}`,
            onTap: () => {
              this.onReset();
            },
          })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .id(`assign_row_${this.index}`)
    .width('100%')
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .onClick(() => {
      this.onTap();
    })
  }
}
