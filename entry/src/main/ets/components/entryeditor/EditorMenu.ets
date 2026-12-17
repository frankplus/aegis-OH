// The editor's overflow button and its menu, the original's `menu_edit` minus Save (which is the bar's
// own button): the icon, the usage count, the default icon and Delete. It holds only whether the menu is
// open; every action is the page's, which knows the entry.
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct EditorMenu {
  /** The original hides Delete while the entry is new, and the default icon when it has no icon of its own. */
  @Param canDelete: boolean = true;
  @Param canUseDefaultIcon: boolean = true;
  @Event onEditIcon: () => void = () => {
  };
  @Event onResetUsage: () => void = () => {
  };
  @Event onDefaultIcon: () => void = () => {
  };
  @Event onDelete: () => void = () => {
  };
  @Local menuShown: boolean = false;

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.action_edit_icon') })
        .id('action_edit_icon')
        .onClick(() => {
          this.menuShown = false;
          this.onEditIcon();
        })
      MenuItem({ content: $r('app.string.editor_reset_usage_count') })
        .id('reset_usage_count')
        .onClick(() => {
          this.menuShown = false;
          this.onResetUsage();
        })
      if (this.canUseDefaultIcon) {
        MenuItem({ content: $r('app.string.action_default_icon') })
          .id('action_default_icon')
          .onClick(() => {
            this.menuShown = false;
            this.onDefaultIcon();
          })
      }
      if (this.canDelete) {
        MenuItem({ content: $r('app.string.delete_entry') })
          .id('delete_entry')
          .onClick(() => {
            this.menuShown = false;
            this.onDelete();
          })
      }
    }
  }

  build() {
    IconButton({
      symbol: Icons.more,
      label: $r('app.string.more_options'),
      eid: 'editor_menu',
      onTap: () => {
        this.menuShown = true;
      },
    })
      .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
  }
}
