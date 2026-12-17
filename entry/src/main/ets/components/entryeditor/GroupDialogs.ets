// The group dialog and the name dialog behind it: the original's `dialog_select_groups` (a bottom sheet
// with a checkable chip per group, "New group…", Clear and Save) and its `showTextInputDialog`
// (`set_group`/`group_name_hint`). The chosen groups are handed back only when Save is pressed, as the
// original's Save is what writes `_selectedGroups`. A name the vault already holds reuses that group
// (`findGroupByName`); a new one goes into the vault at once (`addGroup`).
import { BottomSheet, ContentDialog, TextField } from '../../kit/Kit';
import { GroupSheet } from './GroupSheet';
import { VaultGroupData } from '../../model/VaultEntry';
import { VaultStore } from '../../model/VaultStore';

@ComponentV2
export struct GroupDialogs {
  @Param shown: boolean = false;
  /** The groups the account is in now: the dialog opens with them checked. */
  @Param selected: string[] = [];
  /** Save was pressed: the groups the account is in from then on (empty: no group). */
  @Event onSaved: (uuids: string[]) => void = (uuids: string[]) => {
  };
  @Event onClose: () => void = () => {
  };
  @Local groups: VaultGroupData[] = [];
  @Local checked: string[] = [];
  @Local nameShown: boolean = false;
  @Local name: string = '';
  @Local nameError: ResourceStr = '';

  /** Opening the dialog starts from what the account has now and from the vault's own groups. */
  @Monitor('shown')
  onShown(): void {
    if (!this.shown) {
      return;
    }
    const store = VaultStore.getInstance();
    this.groups = store.isUnlocked() ? store.getGroups().slice() : [];
    this.checked = this.selected.slice();
    this.nameShown = false;
    this.name = '';
    this.nameError = '';
  }

  private toggle(uuid: string): void {
    this.checked = this.checked.includes(uuid)
      ? this.checked.filter((g) => g !== uuid)
      : this.checked.concat([uuid]);
  }

  private openName(): void {
    this.name = '';
    this.nameError = '';
    this.nameShown = true;
  }

  /** The name dialog's OK: a new group joins the vault and is checked; an empty name is refused. */
  private confirmName(): void {
    const name = this.name.trim();
    if (name.length === 0) {
      this.nameError = $r('app.string.error_required_field');
      return;
    }
    const store = VaultStore.getInstance();
    let group = store.findGroupByName(name);
    if (group === null) {
      group = store.newGroup(name);
      store.addGroup(group);
    }
    this.groups = store.getGroups().slice();
    if (!this.checked.includes(group.uuid)) {
      this.checked = this.checked.concat([group.uuid]);
    }
    this.nameShown = false;
  }

  private save(): void {
    this.onSaved(this.checked.slice());
    this.onClose();
  }

  @Builder
  sheetBody() {
    GroupSheet({
      groups: this.groups,
      checked: this.checked,
      onToggle: (uuid: string) => {
        this.toggle(uuid);
      },
      onAdd: () => {
        this.openName();
      },
      onClear: () => {
        this.checked = [];
      },
      onSave: () => {
        this.save();
      },
    })
  }

  @Builder
  nameBody() {
    TextField({
      label: $r('app.string.group_name_hint'),
      text: this.name,
      eid: 'group_name_input',
      error: this.nameError,
      errorId: 'group_name_error',
      onChange: (value: string) => {
        this.name = value;
        this.nameError = '';
      },
    })
  }

  build() {
    Column() {
      BottomSheet({
        shown: this.shown,
        title: $r('app.string.groups'),
        eid: 'group_dialog',
        onClose: () => {
          this.onClose();
        },
        content: () => {
          this.sheetBody();
        },
      })
      ContentDialog({
        shown: this.nameShown,
        title: $r('app.string.set_group'),
        confirmLabel: $r('app.string.kit_ok'),
        confirmId: 'group_name_ok',
        cancelId: 'group_name_cancel',
        eid: 'group_name_dialog',
        onConfirm: () => {
          this.confirmName();
        },
        onClose: () => {
          this.nameShown = false;
        },
        content: () => {
          this.nameBody();
        },
      })
    }
    .width(0)
    .height(0)
  }
}
