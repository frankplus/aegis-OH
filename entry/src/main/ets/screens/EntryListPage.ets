// Screen "EntryList": the accounts and their one-time codes. Tap a row to copy its code, long-press
// to select rows and act on them, + adds an account; the bar searches, locks and opens the menu.
// Keep the root id 'page_EntryList', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, BottomSheet, ConfirmDialog, EmptyState, Fab, IconButton, Icons, ListRow, Snackbar } from '../kit/Kit';
import { EntryRow } from '../components/entrylist/EntryRow';
import { VaultStore } from '../model/VaultStore';
import { VaultEntryData, entryCode } from '../model/VaultEntry';

const DOMAIN = 0x0000;
const TAG = 'EntryList';

@ComponentV2
export struct EntryListPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local entries: VaultEntryData[] = [];
  @Local selected: string[] = [];
  @Local searchShown: boolean = false;
  @Local query: string = '';
  @Local copiedShown: boolean = false;
  @Local menuShown: boolean = false;
  @Local addShown: boolean = false;
  @Local deleteShown: boolean = false;
  private copiedTimer: number = -1;
  /** A long press also lands as a click when the finger lifts; taps just after one are ignored. */
  private suppressTapUntil: number = 0;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
    this.reload();
  }

  aboutToDisappear(): void {
    if (this.copiedTimer >= 0) {
      clearTimeout(this.copiedTimer);
      this.copiedTimer = -1;
    }
  }

  private reload(): void {
    const store = VaultStore.getInstance();
    const all = store.isUnlocked() ? store.getEntries() : [];
    const q = this.query.trim().toLowerCase();
    if (q.length === 0) {
      this.entries = all;
    } else {
      this.entries = all.filter((e) =>
      e.issuer.toLowerCase().includes(q) || e.name.toLowerCase().includes(q));
    }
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
    IconButton({ symbol: Icons.selectAll, label: $r('app.string.select_all'), eid: 'action_select_all', onTap: () => {
      this.selected = this.entries.map((e) => e.uuid);
    } })
    IconButton({ symbol: Icons.delete, label: $r('app.string.action_delete'), eid: 'action_delete', onTap: () => { this.deleteShown = true; } })
  }

  @Builder
  barActions() {
    IconButton({ symbol: Icons.search, label: $r('app.string.search'), eid: 'search_button', onTap: () => { this.searchShown = !this.searchShown; } })
    IconButton({ symbol: Icons.more, label: $r('app.string.more_options'), eid: 'menu_button', onTap: () => { this.menuShown = true; } })
      .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
  }

  @Builder
  addSheet() {
    Column() {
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
          VaultStore.getInstance().lock();
          this.pathStack.pushPathByName('Unlock', null);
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
                .key((item: VaultEntryData) => `${item.uuid}_${this.isSelected(item.uuid)}_${item.favorite}`)
            }
            .id('entry_list')
            .width('100%')
            .layoutWeight(1)
            .padding({ left: Space.l, right: Space.l, bottom: Size.row + Space.xl })
            .scrollBar(BarState.Off)
          }
        }
        .width('100%')
        .height('100%')

        Fab({ eid: 'add_entry', label: $r('app.string.add_entry'), onTap: () => { this.addShown = true; } })

        if (this.copiedShown) {
          Snackbar({ message: $r('app.string.copied'), eid: 'copied_snackbar', messageId: 'copied_message' })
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
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onShown(() => { this.reload(); })
    .id('page_EntryList')
  }
}
