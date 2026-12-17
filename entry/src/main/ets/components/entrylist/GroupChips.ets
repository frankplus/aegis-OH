// The group chips under the entry list's app bar, the original's `groupChipGroup`: one chip per group an
// account uses, the "No group" chip, and the Save chip that persists what is checked
// (`pref_group_filter`). They are the list's own filter: tapping one filters the list to it, and the
// checked one goes unchecked again when it is tapped a second time.
import { AppColors, Radius, Space, Type } from '../../theme/Theme';
import { VaultGroupData } from '../../model/VaultEntry';

/** One chip. A component (not a @Builder) so the checked state follows the page's own state. */
@ComponentV2
export struct GroupChip {
  @Param label: ResourceStr = '';
  @Param checked: boolean = false;
  @Param eid: string = '';
  @Event onTap: () => void = () => {
  };

  build() {
    Text(this.label)
      .id(this.eid)
      .fontSize(Type.secondary)
      .fontColor(this.checked ? $r('app.color.avatar_text') : AppColors.textPrimary)
      .backgroundColor(this.checked ? AppColors.brand : AppColors.field)
      .borderRadius(Radius.pill)
      .padding({ left: Space.m, right: Space.m, top: Space.xs, bottom: Space.xs })
      .maxLines(1)
      .onClick(() => {
        this.onTap();
      })
  }
}

@ComponentV2
export struct GroupChips {
  @Param groups: VaultGroupData[] = [];
  /** The picked group uuids; '' is the "No group" chip. */
  @Param filter: string[] = [];
  @Param saveShown: boolean = false;
  @Event onToggle: (uuid: string) => void = (uuid: string) => {
  };
  @Event onSave: () => void = () => {
  };

  build() {
    Scroll() {
      Row({ space: Space.s }) {
        Repeat<VaultGroupData>(this.groups)
          .each((ri: RepeatItem<VaultGroupData>) => {
            GroupChip({
              label: ri.item.name,
              checked: this.filter.includes(ri.item.uuid),
              eid: `group_chip_${ri.index}`,
              onTap: () => { this.onToggle(ri.item.uuid); },
            })
          })
          .key((item: VaultGroupData) => item.uuid)
        GroupChip({
          label: $r('app.string.no_group'),
          checked: this.filter.includes(''),
          eid: 'group_chip_no_group',
          onTap: () => { this.onToggle(''); },
        })
        if (this.saveShown) {
          GroupChip({
            label: $r('app.string.save'),
            checked: false,
            eid: 'group_chip_save',
            onTap: () => { this.onSave(); },
          })
        }
      }
      .padding({ left: Space.l, right: Space.l })
    }
    .id('group_chips')
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
    .padding({ bottom: Space.s })
  }
}
