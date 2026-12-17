// Screen "GroupManager": the vault's groups — rename one, remove one, arrange them and delete the groups no
// entry uses; Save keeps the changes and Back asks first when there are any. It ports
// com.beemdevelopment.aegis.ui.GroupManagerActivity with the rows of card_group.xml (the name, the edit icon,
// the delete icon) and the menu of menu_groups.xml (Delete unused groups, Save).
// Keep the root id 'page_GroupManager' and this frame (Stack > Column > AppBar, then the content).
// The kit's overlay parts (ConfirmDialog, ContentDialog) go last in the Stack.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, ConfirmDialog, ContentDialog, EmptyState, IconButton, Icons, Snackbar, TextField } from '../kit/Kit';
import { GroupManagerRow } from '../components/groupmanager/GroupManagerRow';
import { VaultGroupData } from '../model/VaultEntry';
import { VaultStore } from '../model/VaultStore';

const DOMAIN = 0x0000;
const TAG = 'GroupManager';

@ComponentV2
export struct GroupManagerPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** The groups as the user has them: renamed, removed and arranged. The vault is written on Save only. */
  @Local groups: VaultGroupData[] = [];
  /** The uuids the user removed; the original keeps them aside and applies them on Save. */
  @Local removed: string[] = [];
  /** The screen holds a change the user has not saved (a rename, a removal or another order). */
  @Local changed: boolean = false;
  @Local menuShown: boolean = false;
  @Local renameShown: boolean = false;
  @Local renameIndex: number = -1;
  @Local renameText: string = '';
  @Local removeShown: boolean = false;
  @Local removeIndex: number = -1;
  @Local unusedShown: boolean = false;
  @Local discardShown: boolean = false;
  @Local errorShown: boolean = false;
  /** The name the system draws under the finger while a row is dragged to another place. */
  @Local dragName: string = '';

  aboutToAppear(): void {
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
  }

  /**
   * Load once, from the vault: the screen holds what the user has changed (a renamed or removed group, a new
   * order), so a reload would wipe it. `onShown` is not used for that reason.
   */
  private load(): void {
    this.groups = VaultStore.getInstance().getGroups().map((group: VaultGroupData) => group.copy());
    this.removed = [];
    this.changed = false;
  }

  /** The original's `onEditGroup`: the row and its edit icon open the rename dialog with the group's name. */
  private openRename(index: number): void {
    if (index < 0 || index >= this.groups.length) {
      return;
    }
    this.renameIndex = index;
    this.renameText = this.groups[index].name;
    this.renameShown = true;
  }

  /** The dialog's OK: the trimmed name goes into a copy of the group, as the original clones it. */
  private confirmRename(): void {
    const index = this.renameIndex;
    const name = this.renameText.trim();
    this.getUIContext().getFocusController().clearFocus();
    this.renameShown = false;
    this.renameIndex = -1;
    if (index < 0 || index >= this.groups.length || name.length === 0) {
      return;
    }
    if (this.groups[index].name === name) {
      return;
    }
    const next: VaultGroupData[] = [];
    for (let i = 0; i < this.groups.length; i++) {
      if (i === index) {
        const renamed = this.groups[i].copy();
        renamed.name = name;
        next.push(renamed);
      } else {
        next.push(this.groups[i]);
      }
    }
    this.groups = next;
    this.changed = true;
  }

  /** The row's delete icon: the original asks before the group goes. */
  private askRemove(index: number): void {
    if (index < 0 || index >= this.groups.length) {
      return;
    }
    this.removeIndex = index;
    this.removeShown = true;
  }

  /** The original's `onRemoveGroup`: the group leaves the list and its uuid is kept until Save. */
  private confirmRemove(): void {
    const index = this.removeIndex;
    this.removeShown = false;
    this.removeIndex = -1;
    if (index < 0 || index >= this.groups.length) {
      return;
    }
    const uuid = this.groups[index].uuid;
    this.groups = this.groups.filter((group: VaultGroupData) => group.uuid !== uuid);
    if (!this.removed.includes(uuid)) {
      this.removed = this.removed.concat([uuid]);
    }
    this.changed = true;
  }

  /** The menu's "Delete unused groups": the original asks before the groups no entry uses go. */
  private askRemoveUnused(): void {
    this.unusedShown = true;
  }

  /** The original's `onRemoveUnusedGroups`: every group no entry belongs to leaves the list. */
  private confirmRemoveUnused(): void {
    this.unusedShown = false;
    const unused = VaultStore.getInstance().getUnusedGroups().map((group: VaultGroupData) => group.uuid);
    const kept: VaultGroupData[] = [];
    const gone: string[] = this.removed.slice();
    for (const group of this.groups) {
      if (unused.includes(group.uuid)) {
        if (!gone.includes(group.uuid)) {
          gone.push(group.uuid);
        }
      } else {
        kept.push(group);
      }
    }
    if (kept.length === this.groups.length) {
      return;
    }
    this.groups = kept;
    this.removed = gone;
    this.changed = true;
  }

  /**
   * The original's `saveAndFinish`: the removed groups go off the vault and off the entries that were in them,
   * then the whole list is written back in the order the user arranged it.
   */
  private saveAndFinish(): void {
    const store = VaultStore.getInstance();
    try {
      for (const uuid of this.removed) {
        store.removeGroup(uuid);
      }
      const next: VaultGroupData[] = [];
      for (const group of this.groups) {
        next.push(group.copy());
      }
      store.replaceGroups(next);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'saving the groups failed: %{public}s', JSON.stringify(e));
      this.errorShown = true;
      return;
    }
    this.pathStack.pop();
  }

  /** The original's `discardAndFinish`: Back asks when the screen holds a change, and leaves at once otherwise. */
  private handleBack(): boolean {
    if (this.changed) {
      this.discardShown = true;
      return true;
    }
    return false;
  }

  /** The bar's back arrow: the same question, and the pop the system does for a key Back. */
  private leaveScreen(): void {
    if (this.handleBack()) {
      return;
    }
    this.pathStack.pop();
  }

  /** A row dragged to another place, as the original's `ItemTouchHelper` moves it in the adapter. */
  private moveGroup(from: number, to: number): void {
    if (from === to || from < 0 || from >= this.groups.length || to < 0 || to >= this.groups.length) {
      return;
    }
    const next: VaultGroupData[] = this.groups.slice();
    const moved = next[from];
    next.splice(from, 1);
    next.splice(to, 0, moved);
    this.groups = next;
    this.changed = true;
  }

  /** The bar's overflow: the original's `menu_groups` — Delete unused groups first, then Save. */
  @Builder
  barActions() {
    IconButton({
      symbol: Icons.more,
      label: $r('app.string.more_options'),
      eid: 'groups_menu',
      onTap: () => { this.menuShown = true; },
    })
      .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
  }

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.remove_unused_groups') })
        .id('groups_delete_unused')
        .onClick(() => {
          this.menuShown = false;
          this.askRemoveUnused();
        })
      MenuItem({ content: $r('app.string.save') })
        .id('groups_save')
        .onClick(() => {
          this.menuShown = false;
          this.saveAndFinish();
        })
    }
  }

  /** The rename dialog's field: the group's name, as the original opens the dialog with it. */
  @Builder
  renameContent() {
    TextField({
      label: $r('app.string.group_name_hint'),
      text: this.renameText,
      eid: 'group_rename_input',
      onChange: (value: string) => { this.renameText = value; },
    })
  }

  /** What the system draws under the finger while a row is dragged to another place. */
  @Builder
  draggedRow() {
    Row() {
      Text(this.dragName)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .height(Size.row)
    .padding({ left: Space.l, right: Space.l })
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.m)
  }

  @Builder
  groupList() {
    List() {
      ForEach(this.groups, (group: VaultGroupData, index: number) => {
        ListItem() {
          GroupManagerRow({
            index: index,
            name: group.name,
            onRename: () => { this.openRename(index); },
            onDelete: () => { this.askRemove(index); },
          })
        }
      }, (group: VaultGroupData, index: number) => `${index}_${group.uuid}_${group.name}`)
    }
    .id('groups_list')
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .onItemDragStart((event: ItemDragInfo, itemIndex: number) => {
      this.dragName = itemIndex >= 0 && itemIndex < this.groups.length ? this.groups[itemIndex].name : '';
      return this.draggedRow();
    })
    .onItemDrop((event: ItemDragInfo, itemIndex: number, insertIndex: number, isSuccess: boolean) => {
      this.dragName = '';
      if (isSuccess) {
        this.moveGroup(itemIndex, insertIndex);
      }
    })
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          AppBar({
            title: $r('app.string.title_GroupManager'),
            titleId: 'groups_title',
            onBack: () => { this.leaveScreen(); },
            actions: () => { this.barActions(); },
          })
          if (this.groups.length === 0) {
            EmptyState({
              symbol: Icons.label,
              eid: 'groups_empty',
              title: $r('app.string.empty_group_list_title'),
              message: $r('app.string.empty_group_list'),
            })
          } else {
            this.groupList()
          }
        }
        .width('100%')
        .height('100%')

        if (this.renameShown) {
          ContentDialog({
            shown: this.renameShown,
            title: $r('app.string.rename_group'),
            eid: 'group_rename_dialog',
            confirmLabel: $r('app.string.kit_ok'),
            confirmId: 'group_rename_ok',
            cancelId: 'group_rename_cancel',
            showCancel: false,
            confirmEnabled: this.renameText.trim().length > 0,
            onConfirm: () => { this.confirmRename(); },
            onClose: () => {
              this.renameShown = false;
              this.renameIndex = -1;
            },
            content: () => { this.renameContent(); },
          })
        }

        if (this.removeShown) {
          ConfirmDialog({
            shown: this.removeShown,
            title: $r('app.string.remove_group'),
            message: $r('app.string.remove_group_description'),
            confirmLabel: $r('app.string.groups_yes'),
            cancelLabel: $r('app.string.groups_no'),
            destructive: true,
            onConfirm: () => { this.confirmRemove(); },
            onCancel: () => {
              this.removeShown = false;
              this.removeIndex = -1;
            },
          })
        }

        if (this.unusedShown) {
          ConfirmDialog({
            shown: this.unusedShown,
            title: $r('app.string.remove_unused_groups'),
            message: $r('app.string.remove_unused_groups_description'),
            confirmLabel: $r('app.string.groups_yes'),
            cancelLabel: $r('app.string.groups_no'),
            destructive: true,
            onConfirm: () => { this.confirmRemoveUnused(); },
            onCancel: () => { this.unusedShown = false; },
          })
        }

        if (this.discardShown) {
          ConfirmDialog({
            shown: this.discardShown,
            title: $r('app.string.discard_changes'),
            message: $r('app.string.discard_changes_description'),
            confirmLabel: $r('app.string.save'),
            cancelLabel: $r('app.string.discard'),
            onConfirm: () => {
              this.discardShown = false;
              this.saveAndFinish();
            },
            onCancel: () => {
              this.discardShown = false;
              this.pathStack.pop();
            },
          })
        }

        if (this.errorShown) {
          Snackbar({
            message: $r('app.string.groups_saving_error'),
            eid: 'groups_error',
            messageId: 'groups_error_message',
            lifted: false,
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onReady(() => { this.load(); })
    .onBackPressed(() => this.handleBack())
    .id('page_GroupManager')
  }
}
