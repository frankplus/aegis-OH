// One account in the entry list: its avatar, issuer and account name, its current one-time code,
// the time left in the code's window, and its favourite mark. A tap copies the code; a longer press
// starts or extends a selection. The row ticks itself (the list must not be rebuilt every second:
// a row rebuilt under a finger loses its touch).
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';
import { EntryIcon } from '../icons/EntryIcon';
import { VaultEntryData, entryCode, formatCode } from '../../model/VaultEntry';
import { millisTillRotation } from '../../model/Otp';

/** The original's `card_entry`: the code at 34sp, the issuer and the account name at 16sp. */
const CODE_SIZE: number = 34;

const AVATARS: Resource[] = [
  $r('app.color.avatar_0'), $r('app.color.avatar_1'), $r('app.color.avatar_2'), $r('app.color.avatar_3'),
  $r('app.color.avatar_4'), $r('app.color.avatar_5'), $r('app.color.avatar_6'), $r('app.color.avatar_7'),
];

@ComponentV2
export struct EntryRow {
  @Param entry: VaultEntryData = new VaultEntryData();
  @Param index: number = 0;
  /** Passed apart from `entry`: the row keeps its object, so a mutated field it draws needs its own primitive. */
  @Param favorite: boolean = false;
  @Param selecting: boolean = false;
  @Param selected: boolean = false;
  /** `pref_show_icons`: draw the account's icon or letter avatar. On by default. */
  @Param showIcons: boolean = true;
  /** `pref_code_group_size_string`: the digits' group size (0 = no grouping; Steam has none of its own). */
  @Param codeGroup: number = 3;
  @Event onTap: () => void = () => {
  };
  @Event onLongPress: () => void = () => {
  };
  /** The refresh button of a counter-based code: it advances the counter. */
  @Event onRefresh: () => void = () => {
  };
  @Local now: number = Date.now();
  private timer: number = -1;
  private pressStart: number = 0;
  private pressMoved: boolean = false;

  aboutToAppear(): void {
    this.timer = setInterval(() => {
      this.now = Date.now();
    }, 1000);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private initial(): string {
    if (this.entry.issuer.length > 0) {
      return this.entry.issuer.substring(0, 1).toUpperCase();
    }
    if (this.entry.name.length > 0) {
      return this.entry.name.substring(0, 1).toUpperCase();
    }
    return '?';
  }

  private avatarColor(): Resource {
    let hash = 0;
    const text = this.entry.issuer.length > 0 ? this.entry.issuer : this.entry.name;
    for (let i = 0; i < text.length; i++) {
      hash = (hash * 31 + text.charCodeAt(i)) >>> 0;
    }
    return AVATARS[hash % AVATARS.length];
  }

  private progress(): number {
    if (this.entry.type === 'hotp') {
      return 1;
    }
    return millisTillRotation(this.entry.period, this.now) / (this.entry.period * 1000);
  }

  /** The group size for a code of `length` digits: HALVES (`pref_code_group_size_string`) splits it in two. */
  private effectiveGroup(length: number): number {
    if (this.codeGroup === -1) {
      return Math.ceil(length / 2);
    }
    return this.codeGroup;
  }

  build() {
    Column({ space: Space.s }) {
      // The original's countdown bar is the card's top edge (the last child of its MaterialCardView, which
      // draws it above the content): a thin line, empty for a counter-based code.
      if (this.entry.type !== 'hotp') {
        Stack({ alignContent: Alignment.Start }) {
          Row().width('100%').height(3).backgroundColor(AppColors.divider).borderRadius(Radius.s)
          Row()
            .width(`${Math.round(this.progress() * 100)}%`)
            .height(3)
            .backgroundColor(AppColors.brand)
            .borderRadius(Radius.s)
        }
        .width('100%')
        .height(3)
      }
      Row({ space: Space.m }) {
        if (this.selecting) {
          // Small and display-only: the row's own touch decides, so the box never fights the row's
          // state and it leaves the title its room (a full Checkbox cost 20 vp of the row's width).
          SymbolGlyph(this.selected ? Icons.checkCircleFilled : Icons.circle)
            .id(`entry_check_${this.index}`)
            .fontSize(Size.icon - 4)
            .fontColor([this.selected ? AppColors.brand : AppColors.iconSecondary])
            .hitTestBehavior(HitTestMode.None)
        }
        if (this.showIcons) {
          if (this.entry.icon.length > 0) {
            // The account has an icon of its own (assigned from an icon pack): it takes the avatar's place.
            EntryIcon({
              icon: this.entry.icon,
              iconMime: this.entry.iconMime,
              iconHash: this.entry.iconHash,
              dim: 44,
              eid: `entry_icon_${this.index}`,
            })
          } else {
            Text(this.initial())
              .fontSize(Type.subtitle)
              .fontColor($r('app.color.avatar_text'))
              .width(44)
              .height(44)
              .borderRadius(Radius.pill)
              .backgroundColor(this.avatarColor())
              .textAlign(TextAlign.Center)
          }
        }
        Column({ space: Space.xs }) {
          // The original's card reads "Issuer (Account name)" on one line, the code below it.
          Row({ space: Space.xs }) {
            Text(this.entry.issuer.length > 0 ? this.entry.issuer : this.entry.name)
              .id(`entry_title_${this.index}`)
              .fontSize(Type.body)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: '70%' })
            if (this.entry.issuer.length > 0 && this.entry.name.length > 0) {
              Text(`(${this.entry.name})`)
                .id(`entry_subtitle_${this.index}`)
                .fontSize(Type.body)
                .fontColor(AppColors.textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
          }
          .width('100%')

          Text(formatCode(entryCode(this.entry, this.now), this.entry.type === 'steam' ? 0 : this.effectiveGroup(this.entry.digits)))
            .id(`entry_code_${this.index}`)
            .fontSize(CODE_SIZE)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.brand)
            .maxLines(1)
            .letterSpacing(1)
            .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.entry.type === 'hotp' && !this.selecting) {
          IconButton({
            symbol: Icons.refresh,
            label: $r('app.string.refresh_code'),
            eid: `entry_refresh_${this.index}`,
            onTap: () => {
              this.onRefresh();
            },
          })
        }
        if (this.favorite) {
          SymbolGlyph(Icons.starFilled)
            .id(`entry_fav_${this.index}`)
            .fontSize(Size.icon - 4)
            .fontColor([AppColors.brand])
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

    }
    .id(`entry_row_${this.index}`)
    .width('100%')
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .backgroundColor(this.selected ? AppColors.brandSoft : AppColors.surface)
    .borderRadius(Radius.m)
    // A tap copies or toggles; a longer press (450 ms) starts or extends the selection. Read from the
    // touch itself: a LongPressGesture beside onClick fires too late and the lift lands as a click.
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressStart = Date.now();
        this.pressMoved = false;
      } else if (event.type === TouchType.Move) {
        this.pressMoved = true;
      } else if (event.type === TouchType.Up) {
        if (!this.pressMoved) {
          if (Date.now() - this.pressStart >= 450) {
            this.onLongPress();
          } else {
            this.onTap();
          }
        }
      }
    })
  }
}
