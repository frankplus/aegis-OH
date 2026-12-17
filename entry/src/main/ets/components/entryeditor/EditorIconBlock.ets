// The account's picture at the head of the editor, the original's `profile_drawable`: the icon the user
// gave it, or the letter avatar the original draws from the issuer (its name when there is no issuer).
// A tap on it opens the icon chooser, as the original's ImageView does.
import { Radius, Space, Type } from '../../theme/Theme';
import { EntryIcon } from '../icons/EntryIcon';

/** The avatars' colours, the original's TextDrawableHelper list. */
const AVATARS: Resource[] = [
  $r('app.color.avatar_0'), $r('app.color.avatar_1'), $r('app.color.avatar_2'), $r('app.color.avatar_3'),
  $r('app.color.avatar_4'), $r('app.color.avatar_5'), $r('app.color.avatar_6'), $r('app.color.avatar_7'),
];
/** The original's profile_drawable is 100dp square. */
const PICTURE = 100;

@ComponentV2
export struct EditorIconBlock {
  /** The entry's icon, as the vault stores it. Empty while the account has none. */
  @Param icon: string = '';
  @Param iconMime: string = '';
  @Param iconHash: string = '';
  @Param issuer: string = '';
  @Param name: string = '';
  @Event onTap: () => void = () => {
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

  build() {
    Row() {
      if (this.icon.length > 0) {
        EntryIcon({
          icon: this.icon,
          iconMime: this.iconMime,
          iconHash: this.iconHash,
          dim: PICTURE,
          eid: 'editor_icon',
        })
      } else {
        Text(this.initial())
          .id('editor_avatar')
          .fontSize(Type.display)
          .fontColor($r('app.color.avatar_text'))
          .width(PICTURE)
          .height(PICTURE)
          .borderRadius(Radius.pill)
          .backgroundColor(this.avatarColor())
          .textAlign(TextAlign.Center)
      }
    }
    .width('100%')
    .height(PICTURE)
    .justifyContent(FlexAlign.Center)
    .margin({ top: Space.l, bottom: Space.l })
    .onClick(() => {
      this.onTap();
    })
  }
}
