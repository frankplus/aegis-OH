// The group dialog's content, the original's `dialog_select_groups`: a line saying where an account with
// no group is found, the "New group…" row, one checkable chip per group, and Clear/Save. The checks are
// the page's (`checked`): this only reports a tap, so Cancel leaves the account's groups as they were.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Icons, TextButton } from '../../kit/Kit';
import { VaultGroupData } from '../../model/VaultEntry';

/** One checkable group chip, the original's `chip_group_filter`. */
@ComponentV2
struct GroupChoice {
  @Param label: ResourceStr = '';
  @Param checked: boolean = false;
  @Param eid: string = '';
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: Space.xs }) {
      if (this.checked) {
        SymbolGlyph(Icons.check)
          .fontSize(Size.icon - 8)
          .fontColor([$r('app.color.avatar_text')])
      }
      Text(this.label)
        .fontSize(Type.secondary)
        .fontColor(this.checked ? $r('app.color.avatar_text') : AppColors.textPrimary)
        .maxLines(1)
    }
    .id(this.eid)
    .constraintSize({ minHeight: Size.tap })
    .padding({ left: Space.m, right: Space.m })
    .backgroundColor(this.checked ? AppColors.brand : AppColors.field)
    .borderRadius(Radius.pill)
    .margin({ right: Space.s, bottom: Space.s })
    .onClick(() => {
      this.onTap();
    })
  }
}

@ComponentV2
export struct GroupSheet {
  /** Every group the vault holds, as the dialog lists them. */
  @Param groups: VaultGroupData[] = [];
  /** The group uuids the user has checked. */
  @Param checked: string[] = [];
  @Event onToggle: (uuid: string) => void = (uuid: string) => {
  };
  @Event onAdd: () => void = () => {
  };
  @Event onClear: () => void = () => {
  };
  @Event onSave: () => void = () => {
  };

  build() {
    Column({ space: Space.m }) {
      Text($r('app.string.no_group_selection'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')

      Row({ space: Space.s }) {
        SymbolGlyph(Icons.add)
          .fontSize(Size.icon)
          .fontColor([AppColors.icon])
        Text($r('app.string.new_group'))
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .layoutWeight(1)
      }
      .id('group_add')
      .width('100%')
      .constraintSize({ minHeight: Size.row })
      .padding({ left: Space.m, right: Space.m })
      .backgroundColor(AppColors.surface)
      .borderRadius(Radius.m)
      .onClick(() => {
        this.onAdd();
      })

      if (this.groups.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          Repeat<VaultGroupData>(this.groups)
            .each((ri: RepeatItem<VaultGroupData>) => {
              GroupChoice({
                label: ri.item.name,
                checked: this.checked.includes(ri.item.uuid),
                eid: `group_option_${ri.index}`,
                onTap: () => {
                  this.onToggle(ri.item.uuid);
                },
              })
            })
            .key((item: VaultGroupData) => item.uuid)
        }
        .width('100%')
      }

      Row() {
        TextButton({
          label: $r('app.string.clear'),
          eid: 'group_clear',
          onTap: () => {
            this.onClear();
          },
        })
        Blank()
        TextButton({
          label: $r('app.string.save'),
          eid: 'group_save',
          onTap: () => {
            this.onSave();
          },
        })
      }
      .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: Space.l, right: Space.l })
  }
}
