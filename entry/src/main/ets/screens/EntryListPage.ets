// Screen "EntryList": the accounts and their one-time codes. Tap a row to copy its code, long-press
// to select rows and act on them, + adds an account (by hand, by scanning a QR code or from an image);
// the bar searches, sorts, locks and opens the menu; the chips under the bar filter by group.
// Keep the root id 'page_EntryList', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, BottomSheet, ConfirmDialog, ContentDialog, EmptyState, Fab, IconButton, Icons, ListRow, Snackbar, TextField } from '../kit/Kit';
import { EntryRow } from '../components/entrylist/EntryRow';
import { GroupChips } from '../components/entrylist/GroupChips';
import { VaultStore } from '../model/VaultStore';
import { Prefs } from '../model/Prefs';
import { codeGroupSize } from '../model/Options';
import { BackupBar } from '../components/entrylist/BackupBar';
import { VaultEntryData, VaultGroupData, entryCode } from '../model/VaultEntry';
import { SortCategory, sortCategoryFromOrdinal, visibleEntries } from '../model/Sort';
import { parseQrText, isMigrationUri, GoogleAuthError } from '../model/Otpauth';
import { decodeQrFromImageUri } from '../model/qr/QrImage';
import { pickImageToRead } from '../model/Pickers';
import { EntryDraft } from '../model/EntryDraft';

const DOMAIN = 0x0000;
const TAG = 'EntryList';
/**
 * The menu is dismissed by the system with its own animation; a tap on an item that changes the screen
 * in the same frame leaves the dismissing popup's shadow over the new screen for a moment. The action
 * waits for the menu to be gone, and this is the longest it waits for the framework's onDisappear.
 */
const MENU_DISMISS_MS = 250;

@ComponentV2
export struct EntryListPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local entries: VaultEntryData[] = [];
  @Local groups: VaultGroupData[] = [];
  @Local selected: string[] = [];
  /** `pref_show_icons` and `pref_code_group_size_string`, read when the list reloads. */
  @Local showIcons: boolean = true;
  @Local codeGroup: number = 3;
  @Local searchShown: boolean = false;
  @Local query: string = '';
  @Local copiedShown: boolean = false;
  @Local menuShown: boolean = false;
  @Local sortShown: boolean = false;
  @Local selectionMenuShown: boolean = false;
  /** The original's sort modes, in its menu's order. */
  @Local sortMode: number = 0;
  @Local addShown: boolean = false;
  @Local deleteShown: boolean = false;
  /** The group chips the list filters by; '' is the original's "No group" chip. */
  @Local groupFilter: string[] = [];
  @Local groupSaveShown: boolean = false;
  /** The "Assign to group" dialog of the selection. */
  @Local assignShown: boolean = false;
  @Local assignPicked: string = '';
  @Local assignNewShown: boolean = false;
  @Local assignNewName: string = '';
  @Local assignErrorShown: boolean = false;
  @Local assignNewErrorShown: boolean = false;
  /** What reading a QR code out of an image reported. */
  @Local scanErrorShown: boolean = false;
  @Local scanErrorTitle: string = '';
  @Local scanErrorMessage: string = '';
  @Local addedShown: boolean = false;
  @Local addedMessage: string = '';
  /** Bumped whenever the vault changed, so the backup bar reads the preferences again. */
  @Local revision: number = 0;
  /** The menu's Lock was picked: run it once the menu has closed (see MENU_DISMISS_MS). */
  private lockPending: boolean = false;
  private lockTimer: number = -1;
  private copiedTimer: number = -1;
  private addedTimer: number = -1;
  /** A long press also lands as a click when the finger lifts; taps just after one are ignored. */
  private suppressTapUntil: number = 0;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
    const prefs = Prefs.getInstance();
    this.sortMode = sortCategoryFromOrdinal(prefs.getCurrentSortCategory());
    this.groupFilter = prefs.getGroupFilter();
    this.reload();
  }

  aboutToDisappear(): void {
    if (this.copiedTimer >= 0) {
      clearTimeout(this.copiedTimer);
      this.copiedTimer = -1;
    }
    if (this.addedTimer >= 0) {
      clearTimeout(this.addedTimer);
      this.addedTimer = -1;
    }
    if (this.lockTimer >= 0) {
      clearTimeout(this.lockTimer);
      this.lockTimer = -1;
    }
  }

  /**
   * Back on the list: a selection is left first; the list is the bottom screen of the vault, so Back
   * on it leaves the app, as the original's MainActivity does. A screen pushed over the list (the
   * editor) never reaches here: its own Back pops it.
   */
  private handleBack(): boolean {
    if (this.selected.length > 0) {
      this.selected = [];
      return true;
    }
    if (this.pathStack.size() > 1) {
      return false;
    }
    // Auto lock on the back button (on by default for an encrypted vault): Back locks the vault.
    if (VaultStore.getInstance().shouldLockOnBack()) {
      this.lockNow();
      return true;
    }
    this.exitApp();
    return true;
  }

  /** Leave the app (the original's MainActivity finishing): the system returns to the launcher. */
  private exitApp(): void {
    try {
      (this.getUIContext().getHostContext() as common.UIAbilityContext).terminateSelf();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'leaving the app failed: %{public}s', JSON.stringify(e));
    }
  }

  /** Lock the vault and show the lock screen: the list is replaced, so Back cannot return to it. */
  private lockNow(): void {
    VaultStore.getInstance().lock();
    this.pathStack.replacePathByName('Unlock', null, false);
  }

  /**
   * The bar's dialog leads here. The original opens the backups preferences directly and its toolbar
   * keeps the word "Settings" on that path (it never sets the category's own title), so the screen is
   * pushed with that title.
   */
  private openBackupsSettings(): void {
    this.pathStack.pushPathByName('Backups', $r('app.string.action_settings'));
  }

  /** The menu is gone: run what its Lock was picked for, once. */
  private applyPendingMenuAction(): void {
    if (this.lockTimer >= 0) {
      clearTimeout(this.lockTimer);
      this.lockTimer = -1;
    }
    if (!this.lockPending) {
      return;
    }
    this.lockPending = false;
    this.lockNow();
  }

  /**
   * What the list shows: the vault's accounts through the search and the group chips, in the sort mode's
   * order (the original's `EntryAdapter`). The group chips hold only the groups an account uses.
   */
  private reload(): void {
    const store = VaultStore.getInstance();
    const prefs = Prefs.getInstance();
    const all = store.isUnlocked() ? store.getEntries() : [];
    this.groups = store.isUnlocked() ? store.getUsedGroups() : [];
    this.entries = visibleEntries(all, this.query, prefs.getSearchBehaviorMask(),
      store.isUnlocked() ? store.getGroups() : [], this.groupFilter, this.sortMode as SortCategory);
    this.showIcons = prefs.isIconVisible();
    this.codeGroup = codeGroupSize(prefs.getCodeGroupSize());
    this.revision = this.revision + 1;
  }

  private isSelected(uuid: string): boolean {
    return this.selected.includes(uuid);
  }

  private toggleRow(entry: VaultEntryData): void {
    if (this.selected.includes(entry.uuid)) {
      this.selected = this.selected.filter((u) => u !== entry.uuid);
    } else {
      this.selected = this.selected.concat([entry.uuid]);
    }
  }

  private startSelection(entry: VaultEntryData): void {
    if (!this.selected.includes(entry.uuid)) {
      this.selected = this.selected.concat([entry.uuid]);
    }
  }

  private copyCode(entry: VaultEntryData): void {
    const code = entryCode(entry, Date.now());
    if (code.length === 0) {
      return;
    }
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, code);
      pasteboard.getSystemPasteboard().setDataSync(data);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'clipboard failed: %{public}s', JSON.stringify(e));
    }
    if (entry.type === 'hotp') {
      entry.counter = entry.counter + 1;
    }
    VaultStore.getInstance().markUsed(entry.uuid, Date.now());
    this.reload();
    this.copiedShown = true;
    if (this.copiedTimer >= 0) {
      clearTimeout(this.copiedTimer);
    }
    this.copiedTimer = setTimeout(() => {
      this.copiedShown = false;
    }, 2000);
  }

  private selectedEntries(): VaultEntryData[] {
    const store = VaultStore.getInstance();
    const out: VaultEntryData[] = [];
    for (const uuid of this.selected) {
      const e = store.getEntry(uuid);
      if (e !== null) {
        out.push(e);
      }
    }
    return out;
  }

  private deleteSelected(): void {
    VaultStore.getInstance().deleteEntries(this.selected);
    this.selected = [];
    this.deleteShown = false;
    this.reload();
  }

  private toggleFavoriteSelected(): void {
    const store = VaultStore.getInstance();
    const picked = this.selectedEntries();
    const allFav = picked.length > 0 && picked.every((e) => e.favorite);
    for (const e of picked) {
      store.setFavorite(e.uuid, !allFav);
    }
    this.selected = [];
    this.reload();
  }

  private editSelected(): void {
    const picked = this.selectedEntries();
    if (picked.length === 1) {
      const uuid = picked[0].uuid;
      this.selected = [];
      this.pathStack.pushPathByName('EntryEditor', uuid);
    }
  }

  /** The selection menu's Transfer: the transfer screen shows one QR per account. */
  private transferSelected(): void {
    const uuids = this.selected.slice();
    this.selected = [];
    this.pathStack.pushPathByName('TransferEntries', JSON.stringify({ uuids: uuids, google: false }));
  }

  /** The selection menu's Assign icons. */
  private assignIconsSelected(): void {
    const uuids = this.selected.slice();
    this.selected = [];
    this.pathStack.pushPathByName('AssignIcons', JSON.stringify(uuids));
  }

  /** The selection menu's Assign to group: the original's dialog with the used groups and a new one. */
  private openAssignGroups(): void {
    this.assignPicked = '';
    this.assignNewShown = false;
    this.assignNewName = '';
    this.assignErrorShown = false;
    this.assignNewErrorShown = false;
    this.assignShown = true;
  }

  private confirmAssignGroups(): void {
    const store = VaultStore.getInstance();
    if (this.assignPicked.length === 0) {
      this.assignErrorShown = true;
      return;
    }
    let uuid = this.assignPicked;
    if (uuid === 'new') {
      const name = this.assignNewName.trim();
      if (name.length === 0) {
        this.assignNewErrorShown = true;
        return;
      }
      const existing = store.findGroupByName(name);
      if (existing === null) {
        const group = store.newGroup(name);
        store.addGroup(group);
        uuid = group.uuid;
      } else {
        uuid = existing.uuid;
      }
    }
    store.setEntryGroups(this.selected.slice(), [uuid]);
    this.selected = [];
    this.assignShown = false;
    this.reload();
  }

  /** A group chip was tapped: one group at a time unless the user allows several. */
  private toggleGroupChip(uuid: string): void {
    if (Prefs.getInstance().isGroupMultiselectEnabled()) {
      this.groupFilter = this.groupFilter.includes(uuid)
        ? this.groupFilter.filter((g) => g !== uuid)
        : this.groupFilter.concat([uuid]);
    } else {
      this.groupFilter = this.groupFilter.length === 1 && this.groupFilter[0] === uuid ? [] : [uuid];
    }
    this.groupSaveShown = true;
    this.selected = [];
    this.reload();
  }

  private saveGroupFilter(): void {
    Prefs.getInstance().setGroupFilter(this.groupFilter);
    this.groupSaveShown = false;
  }

  /**
   * The + menu's "Scan from image": read an otpauth QR code out of a picture the user picks, as the
   * original's `startScanImageActivity` does. One account opens the editor for it; several are added
   * at once. What cannot be read is reported with the original's message.
   */
  private async scanImage(): Promise<void> {
    this.addShown = false;
    const context = this.getUIContext().getHostContext() as common.Context;
    const uri = await pickImageToRead(context);
    if (uri.length === 0) {
      return;
    }
    const slash = uri.lastIndexOf('/');
    const fileName = slash >= 0 ? uri.substring(slash + 1) : uri;
    let text: string | null = null;
    try {
      text = await decodeQrFromImageUri(uri);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reading the image failed: %{public}s', JSON.stringify(e));
    }
    if (text === null) {
      this.reportScanError(context, fileName, 'No QR code was found in the image');
      return;
    }
    try {
      const scanned = parseQrText(text);
      if (scanned.length === 1) {
        EntryDraft.put(scanned[0]);
        this.pathStack.pushPathByName('EntryEditor', '');
      } else {
        VaultStore.getInstance().importEntries(scanned, []);
        this.reload();
        this.addedMessage = context.resourceManager.getIntPluralStringByNameSync('added_new_entries',
          scanned.length, scanned.length);
        this.addedShown = true;
        if (this.addedTimer >= 0) {
          clearTimeout(this.addedTimer);
        }
        this.addedTimer = setTimeout(() => {
          this.addedShown = false;
        }, 3000);
      }
    } catch (e) {
      const message = (e as Error).message;
      this.reportScanError(context, fileName, message);
    }
  }

  private reportScanError(context: common.Context, fileName: string, message: string): void {
    this.scanErrorTitle = context.resourceManager.getStringByNameSync('unable_to_read_qrcode_file', fileName);
    this.scanErrorMessage = message;
    this.scanErrorShown = true;
  }

  /** The actions the original keeps in the bar while rows are selected. */
  @Builder
  selectionActions() {
    IconButton({ symbol: Icons.star, label: $r('app.string.favorite'), eid: 'action_favorite', onTap: () => { this.toggleFavoriteSelected(); } })
    IconButton({ symbol: Icons.copy, label: $r('app.string.copy'), eid: 'action_copy', onTap: () => {
      const picked = this.selectedEntries();
      if (picked.length > 0) {
        this.copyCode(picked[0]);
      }
      this.selected = [];
    } })
    IconButton({ symbol: Icons.edit, label: $r('app.string.edit'), eid: 'action_edit', onTap: () => { this.editSelected(); } })
    IconButton({ symbol: $r('sys.symbol.qrcode'), label: $r('app.string.action_transfer'), eid: 'action_transfer', onTap: () => { this.transferSelected(); } })
    IconButton({ symbol: Icons.delete, label: $r('app.string.action_delete'), eid: 'action_delete', onTap: () => { this.deleteShown = true; } })
    // The original's overflow of the selection: Select all, Assign icons and Assign to group.
    IconButton({ symbol: Icons.more, label: $r('app.string.more_options'), eid: 'selection_menu', onTap: () => { this.selectionMenuShown = true; } })
      .bindMenu(this.selectionMenuShown, this.selectionMenu, { onDisappear: () => { this.selectionMenuShown = false; } })
  }

  @Builder
  selectionMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.select_all') })
        .id('action_select_all')
        .onClick(() => {
          this.selectionMenuShown = false;
          this.selected = this.entries.map((e) => e.uuid);
        })
      MenuItem({ content: $r('app.string.assign_icons') })
        .id('action_assign_icons')
        .onClick(() => {
          this.selectionMenuShown = false;
          this.assignIconsSelected();
        })
      MenuItem({ content: $r('app.string.assign_groups') })
        .id('action_assign_groups')
        .onClick(() => {
          this.selectionMenuShown = false;
          this.openAssignGroups();
        })
    }
  }

  @Builder
  sortMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.sort_custom') }).id('menu_sort_custom').onClick(() => { this.chooseSort(0); })
      MenuItem({ content: $r('app.string.sort_alphabetically_name') }).id('menu_sort_alphabetically_name').onClick(() => { this.chooseSort(1); })
      MenuItem({ content: $r('app.string.sort_alphabetically_name_reverse') }).id('menu_sort_alphabetically_name_reverse').onClick(() => { this.chooseSort(2); })
      MenuItem({ content: $r('app.string.sort_alphabetically') }).id('menu_sort_alphabetically').onClick(() => { this.chooseSort(3); })
      MenuItem({ content: $r('app.string.sort_alphabetically_reverse') }).id('menu_sort_alphabetically_reverse').onClick(() => { this.chooseSort(4); })
      MenuItem({ content: $r('app.string.sort_usage_count') }).id('menu_sort_usage_count').onClick(() => { this.chooseSort(5); })
      MenuItem({ content: $r('app.string.sort_last_used') }).id('menu_sort_last_used').onClick(() => { this.chooseSort(6); })
    }
  }

  /** The chosen mode is the vault's from then on, as the original's `pref_current_sort_category` is. */
  private chooseSort(mode: number): void {
    this.sortShown = false;
    this.sortMode = mode;
    Prefs.getInstance().setCurrentSortCategory(mode);
    this.reload();
  }

  @Builder
  barActions() {
    IconButton({ symbol: Icons.search, label: $r('app.string.search'), eid: 'search_button', onTap: () => { this.toggleSearch(); } })
    IconButton({ symbol: Icons.sort, label: $r('app.string.sort'), eid: 'action_sort', onTap: () => { this.sortShown = true; } })
      .bindMenu(this.sortShown, this.sortMenu, { onDisappear: () => { this.sortShown = false; } })
    IconButton({ symbol: Icons.more, label: $r('app.string.more_options'), eid: 'menu_button', onTap: () => { this.menuShown = true; } })
      .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; this.applyPendingMenuAction(); } })
  }

  /** The search field of the original's SearchView: closing it lets the filter go with it. */
  private toggleSearch(): void {
    if (this.searchShown) {
      this.searchShown = false;
      this.query = '';
      this.reload();
    } else {
      this.searchShown = true;
    }
  }

  @Builder
  addSheet() {
    Column() {
      ListRow({
        title: $r('app.string.scan'),
        eid: 'add_scan',
        onTap: () => {
          this.addShown = false;
          this.pathStack.pushPathByName('Scanner', null);
        },
      })
      Divider().color(AppColors.divider)
      ListRow({
        title: $r('app.string.scan_image'),
        eid: 'add_scan_image',
        onTap: () => { this.scanImage(); },
      })
      Divider().color(AppColors.divider)
      ListRow({
        title: $r('app.string.enter_manually'),
        eid: 'add_manual',
        onTap: () => {
          this.addShown = false;
          this.pathStack.pushPathByName('EntryEditor', '');
        },
      })
    }
    .width('100%')
  }

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.lock') })
        .id('lock_action')
        .onClick(() => {
          this.menuShown = false;
          this.lockPending = true;
          // The framework's onDisappear runs as the menu finishes closing; this covers the case where
          // it does not come, so the tap is never swallowed.
          this.lockTimer = setTimeout(() => { this.applyPendingMenuAction(); }, MENU_DISMISS_MS);
        })
      MenuItem({ content: $r('app.string.action_settings') })
        .id('settings_action')
        .onClick(() => {
          this.menuShown = false;
          this.pathStack.pushPathByName('Settings', null);
        })
      MenuItem({ content: $r('app.string.action_about') })
        .id('menu_about')
        .onClick(() => {
          this.menuShown = false;
          this.pathStack.pushPathByName('About', null);
        })
    }
  }

  @Builder
  searchBar() {
    Column() {
      Row({ space: Space.s }) {
        SymbolGlyph(Icons.search).fontSize(Size.icon).fontColor([AppColors.iconSecondary])
        TextInput({ text: this.query, placeholder: $r('app.string.search') })
          .id('search_input')
          .placeholderColor(AppColors.textTertiary)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .backgroundColor(Color.Transparent)
          .layoutWeight(1)
          .onChange((value: string) => {
            this.query = value;
            this.reload();
          })
      }
      .width('100%')
      .height(Size.button)
      .padding({ left: Space.m, right: Space.m })
      .backgroundColor(AppColors.field)
      .borderRadius(Radius.pill)
    }
    .width('100%')
    .padding({ left: Space.l, right: Space.l, bottom: Space.s })
  }

  /** One chip of the original's group filter: checkable, and the Save chip persists what is checked. */
  @Builder
  assignGroupsBody() {
    Column({ space: Space.m }) {
      Text($r('app.string.assign_groups_dialog_summary'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
      Column() {
        Row() {
          Text($r('app.string.new_group'))
            .fontSize(Type.body)
            .fontColor(AppColors.textPrimary)
            .layoutWeight(1)
        }
        .id('assign_group_new')
        .width('100%')
        .height(Size.row)
        .padding({ left: Space.m, right: Space.m })
        .backgroundColor(this.assignPicked === 'new' ? AppColors.brandSoft : AppColors.surface)
        .onClick(() => {
          this.assignPicked = 'new';
          this.assignNewShown = true;
          this.assignErrorShown = false;
        })
        Repeat<VaultGroupData>(this.groups)
          .each((ri: RepeatItem<VaultGroupData>) => {
            Row() {
              Text(ri.item.name)
                .fontSize(Type.body)
                .fontColor(AppColors.textPrimary)
                .layoutWeight(1)
            }
            .id(`assign_group_choice_${ri.index}`)
            .width('100%')
            .height(Size.row)
            .padding({ left: Space.m, right: Space.m })
            .backgroundColor(this.assignPicked === ri.item.uuid ? AppColors.brandSoft : AppColors.surface)
            .onClick(() => {
              this.assignPicked = ri.item.uuid;
              this.assignNewShown = false;
              this.assignErrorShown = false;
            })
          })
          .key((item: VaultGroupData) => item.uuid)
      }
      .width('100%')
      .backgroundColor(AppColors.surface)
      .borderRadius(Radius.m)
      .clip(true)

      if (this.assignNewShown) {
        TextField({
          label: $r('app.string.group_name_hint'),
          text: this.assignNewName,
          eid: 'assign_group_new_input',
          error: this.assignNewErrorShown ? $r('app.string.error_required_field') : '',
          errorId: 'assign_group_new_error',
          onChange: (value: string) => {
            this.assignNewName = value;
            this.assignNewErrorShown = false;
          },
        })
      }
      if (this.assignErrorShown) {
        Text($r('app.string.error_required_field'))
          .id('assign_groups_error')
          .fontSize(Type.caption)
          .fontColor(AppColors.danger)
      }
    }
    .width('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_EntryList'),
            showBack: false,
            titleId: 'list_title',
            selectionCount: this.selected.length,
            onCloseSelection: () => { this.selected = []; },
            actions: () => { this.barActions(); },
            selectionActions: () => { this.selectionActions(); },
          })
          if (this.searchShown) {
            this.searchBar()
          }
          if (this.groups.length > 0) {
            GroupChips({
              groups: this.groups,
              filter: this.groupFilter,
              saveShown: this.groupSaveShown,
              onToggle: (uuid: string) => { this.toggleGroupChip(uuid); },
              onSave: () => { this.saveGroupFilter(); },
            })
          }
          // The original's bar about the vault's backups (a failed one, changes not backed up, a
          // plain-text export); tapping it opens the backups settings.
          BackupBar({ revision: this.revision, onOpenSettings: () => { this.openBackupsSettings(); } })
          if (this.entries.length === 0) {
            EmptyState({
              eid: 'empty_state',
              title: $r('app.string.empty_list_title'),
              message: $r('app.string.empty_list'),
            })
          } else {
            List({ space: Space.s }) {
              Repeat<VaultEntryData>(this.entries)
                .each((ri: RepeatItem<VaultEntryData>) => {
                  ListItem() {
                    EntryRow({
                      entry: ri.item,
                      index: ri.index,
                      favorite: ri.item.favorite,
                      selecting: this.selected.length > 0,
                      selected: this.isSelected(ri.item.uuid),
                      showIcons: this.showIcons,
                      codeGroup: this.codeGroup,
                      onTap: () => {
                        if (Date.now() < this.suppressTapUntil) {
                          return;
                        }
                        if (this.selected.length > 0) {
                          this.toggleRow(ri.item);
                        } else {
                          this.copyCode(ri.item);
                        }
                      },
                      onLongPress: () => {
                        this.suppressTapUntil = Date.now() + 600;
                        this.startSelection(ri.item);
                      },
                      onRefresh: () => {
                        ri.item.counter = ri.item.counter + 1;
                        VaultStore.getInstance().save();
                        this.reload();
                      },
                    })
                  }
                })
                .key((item: VaultEntryData) => `${item.uuid}_${this.isSelected(item.uuid)}_${item.favorite}_${item.iconHash}_${this.showIcons}_${this.codeGroup}`)
            }
            .id('entry_list')
            .width('100%')
            .layoutWeight(1)
            .padding({ left: Space.l, right: Space.l, bottom: Size.button + Size.row })
            .scrollBar(BarState.Off)
          }
        }
        .width('100%')
        .height('100%')

        Fab({ eid: 'add_entry', label: $r('app.string.add_entry'), onTap: () => { this.addShown = true; } })

        if (this.copiedShown) {
          Snackbar({ message: $r('app.string.copied'), eid: 'copied_snackbar', messageId: 'copied_message' })
        }

        if (this.addedShown) {
          Snackbar({ message: this.addedMessage, eid: 'added_snackbar', messageId: 'added_message' })
        }

        if (this.addShown) {
          BottomSheet({
            shown: this.addShown,
            title: $r('app.string.add_new_entry'),
            eid: 'add_sheet',
            onClose: () => { this.addShown = false; },
            content: () => { this.addSheet(); },
          })
        }

        if (this.assignShown) {
          ContentDialog({
            shown: this.assignShown,
            title: $r('app.string.assign_groups'),
            eid: 'assign_groups_dialog',
            confirmLabel: $r('app.string.kit_ok'),
            confirmId: 'assign_groups_ok',
            cancelId: 'assign_groups_cancel',
            onConfirm: () => { this.confirmAssignGroups(); },
            onClose: () => { this.assignShown = false; },
            content: () => { this.assignGroupsBody(); },
          })
        }

        if (this.deleteShown) {
          ConfirmDialog({
            shown: this.deleteShown,
            title: $r('app.string.delete_entries'),
            message: $r('app.string.delete_entries_description'),
            confirmLabel: $r('app.string.action_delete'),
            destructive: true,
            onConfirm: () => { this.deleteSelected(); },
            onCancel: () => { this.deleteShown = false; },
          })
        }

        if (this.scanErrorShown) {
          ConfirmDialog({
            shown: this.scanErrorShown,
            title: this.scanErrorTitle,
            message: this.scanErrorMessage,
            confirmLabel: $r('app.string.kit_ok'),
            showCancel: false,
            onConfirm: () => { this.scanErrorShown = false; },
            onCancel: () => { this.scanErrorShown = false; },
          })
        }

      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onShown(() => {
      // Auto lock (minimize or the device locking) may have locked the vault while the list was on top:
      // the lock screen takes its place, as the original's MainActivity returns to AuthActivity.
      if (VaultStore.getInstance().isLocked()) {
        this.lockNow();
        return;
      }
      this.reload();
    })
    .onBackPressed(() => this.handleBack())
    .id('page_EntryList')
  }
}
