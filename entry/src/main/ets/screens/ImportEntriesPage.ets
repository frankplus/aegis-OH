// Screen "ImportEntries": the accounts a file or a scan decoded, each with a checkbox, the menu that
// toggles the checkboxes and can wipe the vault first, and the check button that imports what is selected.
// What the file decoded is in ImportSession (a vault's db is far too big for a route's param), and the
// screen drops it when it goes.
// Keep the root id 'page_ImportEntries', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Size, Space, Type } from '../theme/Theme';
import { AppBar, ContentDialog, DataRow, EmptyState, Fab, IconButton, Icons, Snackbar, TextButton } from '../kit/Kit';
import { ImportSession } from '../model/ImportSession';
import { VaultStore } from '../model/VaultStore';
import { VaultEntryData } from '../model/VaultEntry';

const DOMAIN = 0x0000;
const TAG = 'ImportEntries';
/**
 * The count of what was imported stays on screen for a moment before the list comes back: the original shows
 * its toast over the list, and a message shown in the same frame as the pop would never be drawn.
 */
const LEAVE_MS = 1200;
/** The list is the bottom of the vault; an import leaves the settings path and lands back on it. */
const LIST_SCREEN = 'EntryList';

/** One decoded account as the screen shows it: the session's own objects are plain and not observable. */
class ImportRowData {
  issuer: string = '';
  name: string = '';
  checked: boolean = true;
}

@ComponentV2
export struct ImportEntriesPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local rows: ImportRowData[] = [];
  @Local menuShown: boolean = false;
  /** The menu's "Wipe vault contents": the vault is emptied before the import. */
  @Local wipeVault: boolean = false;
  @Local wipeShown: boolean = false;
  /** The wipe dialog's own checkbox: the original's starts unchecked, and Yes waits for it. */
  @Local wipeChecked: boolean = false;
  @Local duplicateShown: boolean = false;
  @Local importedShown: boolean = false;
  @Local importedText: ResourceStr = '';
  @Local errorShown: boolean = false;
  /** The entries the vault already holds, unchecked when the screen opens; Undo checks them again. */
  private duplicates: number[] = [];
  /** The import runs once: a second tap while the count is on screen does nothing. */
  private importing: boolean = false;
  private leaveTimer: number = -1;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
    this.reload();
  }

  aboutToDisappear(): void {
    if (this.leaveTimer >= 0) {
      clearTimeout(this.leaveTimer);
      this.leaveTimer = -1;
    }
  }

  /**
   * What the decoded source holds, with the entries the vault already has unchecked: the original unchecks
   * them and says how many with a message whose Undo checks them again.
   */
  private reload(): void {
    this.duplicates = ImportSession.duplicates(VaultStore.getInstance().getEntries());
    for (const index of this.duplicates) {
      ImportSession.setChecked(index, false);
    }
    this.duplicateShown = this.duplicates.length > 0;
    this.syncRows();
  }

  /** The session's state is not observable, so the list is rebuilt from it on every change. */
  private syncRows(): void {
    const decoded = ImportSession.getEntries();
    const next: ImportRowData[] = [];
    for (const decodedEntry of decoded) {
      const row = new ImportRowData();
      row.issuer = decodedEntry.entry.issuer;
      row.name = decodedEntry.entry.name;
      row.checked = decodedEntry.checked;
      next.push(row);
    }
    this.rows = next;
  }

  private titleOf(row: ImportRowData): ResourceStr {
    if (row.issuer.length > 0) {
      return row.issuer;
    }
    return row.name.length > 0 ? row.name : $r('app.string.unknown_issuer');
  }

  private subtitleOf(row: ImportRowData): ResourceStr {
    return row.issuer.length > 0 ? row.name : '';
  }

  private toggle(index: number): void {
    const decoded = ImportSession.getEntries();
    if (index < 0 || index >= decoded.length) {
      return;
    }
    ImportSession.setChecked(index, !decoded[index].checked);
    this.syncRows();
  }

  /** The menu's Toggle checkboxes: none or some checked means all, all checked means none (the original). */
  private toggleCheckboxes(): void {
    ImportSession.toggleCheckboxes();
    this.syncRows();
  }

  private duplicateMessage(): ResourceStr {
    const count = this.duplicates.length;
    return count === 1
      ? $r('app.string.import_duplicate_toast_one', count)
      : $r('app.string.import_duplicate_toast_other', count);
  }

  private undoDuplicates(): void {
    for (const index of this.duplicates) {
      ImportSession.setChecked(index, true);
    }
    this.duplicateShown = false;
    this.syncRows();
  }

  /** The bar's X: what the file decoded is dropped and nothing is imported. */
  private close(): void {
    ImportSession.clear();
    this.pathStack.pop();
  }

  /** The check button: the vault is wiped first when the menu asked for it and it holds something. */
  private onImport(): void {
    if (this.importing) {
      return;
    }
    if (VaultStore.getInstance().getEntries().length > 0 && this.wipeVault) {
      this.wipeChecked = false;
      this.wipeShown = true;
      return;
    }
    this.importNow(false);
  }

  /** Wipe (when the dialog confirmed it), then add what is selected. */
  private importNow(wipe: boolean): void {
    const store = VaultStore.getInstance();
    this.importing = true;
    this.errorShown = false;
    // The message about the entries the vault already holds has done its job once the import runs, and two
    // bars in the same place would be drawn over each other.
    this.duplicateShown = false;
    let picked: VaultEntryData[] = [];
    try {
      if (wipe) {
        store.wipeContents();
      }
      picked = ImportSession.checkedEntries();
      store.importEntries(picked, ImportSession.getGroups());
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the import failed: %{public}s', JSON.stringify(e));
      this.importing = false;
      this.errorShown = true;
      return;
    }
    const count = picked.length;
    this.importedText = count === 1
      ? $r('app.string.imported_entries_count_one', count)
      : $r('app.string.imported_entries_count_other', count);
    this.importedShown = true;
    ImportSession.clear();
    this.leaveTimer = setTimeout(() => {
      this.leave();
    }, LEAVE_MS);
  }

  private leave(): void {
    this.leaveTimer = -1;
    // The import screen is opened from Import & Export, under which the list sits: the import leaves the
    // settings path, as the spec's flow has it, instead of stopping on the settings screen.
    if (this.pathStack.popToName(LIST_SCREEN) < 0) {
      this.pathStack.pop();
    }
  }

  @Builder
  barActions() {
    IconButton({ symbol: Icons.more, label: $r('app.string.more_options'), eid: 'import_menu', onTap: () => { this.menuShown = true; } })
      .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
  }

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.toggle_checkboxes') })
        .id('menu_toggle_checkboxes')
        .onClick(() => {
          this.menuShown = false;
          this.toggleCheckboxes();
        })
      MenuItem({ content: $r('app.string.dialog_wipe_entries_checkbox') })
        .id('menu_wipe_vault')
        .selected(this.wipeVault)
        .selectIcon(true)
        .onClick(() => {
          this.menuShown = false;
          this.wipeVault = !this.wipeVault;
        })
    }
  }

  /** The original's No/Yes, with Yes waiting for the checkbox (the kit's dialog buttons cannot be live). */
  @Builder
  wipeButtons() {
    Row() {
      Column() {
        TextButton({
          label: $r('app.string.import_no'),
          eid: 'wipe_cancel',
          onTap: () => { this.wipeShown = false; },
        })
      }
      .layoutWeight(1)
      Divider()
        .vertical(true)
        .height(Space.xl)
        .color(AppColors.divider)
      Column() {
        TextButton({
          label: $r('app.string.import_yes'),
          eid: 'wipe_confirm',
          isEnabled: this.wipeChecked,
          onTap: () => {
            if (!this.wipeChecked) {
              return;
            }
            this.wipeShown = false;
            this.importNow(true);
          },
        })
      }
      .layoutWeight(1)
    }
    .width('100%')
  }

  @Builder
  wipeBody() {
    Column({ space: Space.m }) {
      this.wipeContent()
      this.wipeButtons()
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  wipeContent() {
    Column({ space: Space.m }) {
      Text($r('app.string.dialog_wipe_entries_message'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
      Row() {
        Text($r('app.string.dialog_wipe_entries_checkbox'))
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .layoutWeight(1)
        Checkbox({ name: 'wipe_vault', group: 'wipe_vault' })
          .id('wipe_wipe')
          .select(this.wipeChecked)
          .selectedColor(AppColors.brand)
          .onChange((value: boolean) => {
            this.wipeChecked = value;
          })
      }
      .width('100%')
      .constraintSize({ minHeight: Size.row })
      .onClick(() => {
        this.wipeChecked = !this.wipeChecked;
      })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_ImportEntries'),
            leading: 'close',
            backId: 'import_close',
            onBack: () => { this.close(); },
            actions: () => { this.barActions(); },
          })
          if (this.rows.length === 0) {
            EmptyState({
              eid: 'import_empty',
              title: $r('app.string.no_import_entries'),
            })
          } else {
            List({ space: Space.s }) {
              Repeat<ImportRowData>(this.rows)
                .each((ri: RepeatItem<ImportRowData>) => {
                  ListItem() {
                    DataRow({
                      title: this.titleOf(ri.item),
                      subtitle: this.subtitleOf(ri.item),
                      check: ri.item.checked ? 'done' : 'open',
                      checkLabel: $r('app.string.import_check_entry'),
                      eid: `import_row_${ri.index}`,
                      titleId: `import_issuer_${ri.index}`,
                      subtitleId: `import_name_${ri.index}`,
                      checkId: `import_check_${ri.index}`,
                      onTap: () => { this.toggle(ri.index); },
                      onCheck: () => { this.toggle(ri.index); },
                    })
                  }
                })
                .key((item: ImportRowData, index: number) => `${index}_${item.issuer}_${item.name}_${item.checked}`)
            }
            .id('import_list')
            .width('100%')
            .layoutWeight(1)
            .padding({ left: Space.l, right: Space.l, bottom: Size.button + Size.row })
            .scrollBar(BarState.Off)
          }
        }
        .width('100%')
        .height('100%')

        Fab({ symbol: Icons.check, label: $r('app.string.title_ImportEntries'), eid: 'import_fab', onTap: () => { this.onImport(); } })

        if (this.duplicateShown) {
          Snackbar({
            message: this.duplicateMessage(),
            actionLabel: $r('app.string.undo'),
            eid: 'import_duplicate_snackbar',
            messageId: 'import_duplicate_message',
            actionId: 'import_duplicate_undo',
            onAction: () => { this.undoDuplicates(); },
          })
        }

        if (this.importedShown) {
          Snackbar({ message: this.importedText, eid: 'imported_snackbar', messageId: 'imported_message' })
        }

        if (this.errorShown) {
          Snackbar({ message: $r('app.string.import_save_error'), eid: 'import_error_snackbar', messageId: 'import_error_message' })
        }

        if (this.wipeShown) {
          ContentDialog({
            shown: this.wipeShown,
            title: $r('app.string.dialog_wipe_entries_title'),
            confirmLabel: '',
            showCancel: false,
            eid: 'wipe_dialog',
            onClose: () => { this.wipeShown = false; },
            content: () => { this.wipeBody(); },
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_ImportEntries')
  }
}
