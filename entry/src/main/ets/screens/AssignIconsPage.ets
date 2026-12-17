// Screen "AssignIcons": the accounts picked on the list, each with the icon it would get. A tap on a
// card opens the icon chooser (the original's IconPickerDialog) for it; the bar's menu holds Save, and
// Save gives every account with a picked icon that icon. Back asks before dropping the picks.
// Keep the root id 'page_AssignIcons', the pathStack consumer and this frame (Stack > Column > AppBar,
// then the content): the factory's walker and the navigation host rely on them. The kit's overlay parts
// (ConfirmDialog, BottomSheet) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Space } from '../theme/Theme';
import { AppBar, BottomSheet, ConfirmDialog, IconButton, Icons, Snackbar } from '../kit/Kit';
import { AssignIconRow } from '../components/assignicons/AssignIconRow';
import { IconPicker } from '../components/assignicons/IconPicker';
import { VaultStore } from '../model/VaultStore';
import { IconPack, IconPacks, PackIcon, assignIcon } from '../model/IconPacks';

const DOMAIN = 0x0000;
const TAG = 'AssignIcons';
/**
 * The menu is dismissed by the system with its own animation; a tap on an item that leaves the screen
 * in the same frame leaves the dismissing popup's shadow over the list for a moment. Save waits for the
 * menu to be gone, and this is the longest it waits for the framework's onDisappear.
 */
const MENU_DISMISS_MS = 250;
/** How long the message at the bottom stays. */
const ERROR_MILLIS = 4000;

/**
 * One account of the screen: the entry as it is stored, and the icon picked for it (not yet saved).
 * Observed, so that giving a row a picked icon redraws that row: a sheet's content is built once, and the
 * pick runs from inside it, where only what the framework observes reaches the page's own rows.
 */
@ObservedV2
class AssignRow {
  uuid: string = '';
  issuer: string = '';
  name: string = '';
  icon: string = '';
  iconMime: string = '';
  iconHash: string = '';
  /** The icon picked for it and the pack it comes from; null while it keeps the one it has. */
  pending: PackIcon | null = null;
  pack: IconPack | null = null;
  /** The picked icon's file, so the row draws it without asking the pack again. */
  @Trace pendingPath: string = '';
}

@ComponentV2
export struct AssignIconsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local rows: AssignRow[] = [];
  @Local pickerShown: boolean = false;
  /** The account whose chooser is open: the picker asks the pack for its icons. */
  @Local pickerIssuer: string = '';
  @Local menuShown: boolean = false;
  @Local discardShown: boolean = false;
  @Local errorMessage: ResourceStr = '';
  /** The row whose icon is being picked. */
  private pickerRow: number = -1;
  private savePending: boolean = false;
  private saveTimer: number = -1;
  private errorTimer: number = -1;

  aboutToAppear(): void {
    // The entry ability initialized the stores before the first page; this covers a screen opened
    // without it (and the icon packs, which the chooser reads).
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
  }

  aboutToDisappear(): void {
    if (this.saveTimer >= 0) {
      clearTimeout(this.saveTimer);
      this.saveTimer = -1;
    }
    if (this.errorTimer >= 0) {
      clearTimeout(this.errorTimer);
      this.errorTimer = -1;
    }
  }

  private showError(message: ResourceStr): void {
    this.errorMessage = message;
    if (this.errorTimer >= 0) {
      clearTimeout(this.errorTimer);
    }
    this.errorTimer = setTimeout(() => {
      this.errorMessage = '';
      this.errorTimer = -1;
    }, ERROR_MILLIS);
  }

  /** The uuids the list pushed, as the JSON array it builds. */
  private parseUuids(param: string): string[] {
    const uuids: string[] = [];
    if (param.length === 0) {
      return uuids;
    }
    try {
      const parsed: Object = JSON.parse(param);
      if (Array.isArray(parsed)) {
        for (const raw of parsed as Object[]) {
          if (typeof raw === 'string') {
            uuids.push(raw);
          }
        }
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the entries to assign icons to could not be read: %{public}s', JSON.stringify(e));
    }
    return uuids;
  }

  /**
   * The accounts to assign icons to, read once from the parameter: what the user picks here is held
   * until Save, so the screen never reloads (an onShown reload would drop it).
   */
  private load(param: string): void {
    const store = VaultStore.getInstance();
    const rows: AssignRow[] = [];
    for (const uuid of this.parseUuids(param)) {
      const entry = store.getEntry(uuid);
      if (entry === null) {
        continue;
      }
      const row = new AssignRow();
      row.uuid = entry.uuid;
      row.issuer = entry.issuer;
      row.name = entry.name;
      row.icon = entry.icon;
      row.iconMime = entry.iconMime;
      row.iconHash = entry.iconHash;
      rows.push(row);
    }
    this.rows = rows;
  }

  // ---- the icon chooser ---------------------------------------------------------





  /** A card was tapped: the chooser opens on the default pack (the first by name), with no query. */
  private openPicker(index: number): void {
    this.pickerRow = index;
    this.pickerIssuer = index >= 0 && index < this.rows.length ? this.rows[index].issuer : '';
    this.pickerShown = true;
  }



  /** An icon was picked: the card shows it and the sheet closes, as the original's dialog does. */
  private pickIcon(pack: IconPack, icon: PackIcon): void {
    const index = this.pickerRow;
    if (index < 0 || index >= this.rows.length) {
      this.pickerShown = false;
      return;
    }
    const row = this.rows[index];
    row.pending = icon;
    row.pack = pack;
    row.pendingPath = pack.iconPath(icon);
    this.pickerShown = false;
  }

  /** The card's reset button: the account keeps the icon it has, as the original's btnReset leaves it. */
  private resetPending(index: number): void {
    if (index < 0 || index >= this.rows.length) {
      return;
    }
    const row = this.rows[index];
    row.pending = null;
    row.pack = null;
    row.pendingPath = '';
  }

  // ---- Save and Back ------------------------------------------------------------

  /** Every account with a picked icon gets it, as the original's `saveAndFinish`. */
  private save(): void {
    const store = VaultStore.getInstance();
    try {
      for (const row of this.rows) {
        const pending = row.pending;
        const pack = row.pack;
        if (pending === null || pack === null) {
          continue;
        }
        const entry = store.getEntry(row.uuid);
        if (entry === null) {
          continue;
        }
        const next = entry.copy();
        if (!assignIcon(next, pack, pending)) {
          this.showError($r('app.string.saving_assign_icons_error'));
          return;
        }
        store.put(next);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'assigning the icons failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.saving_assign_icons_error'));
      return;
    }
    this.pathStack.pop();
  }

  /** The menu's Save is run once the menu is gone (see MENU_DISMISS_MS). */
  private applyPendingMenuAction(): void {
    if (this.saveTimer >= 0) {
      clearTimeout(this.saveTimer);
      this.saveTimer = -1;
    }
    if (!this.savePending) {
      return;
    }
    this.savePending = false;
    this.save();
  }

  /** Back, and the bar's arrow, ask first: the original's "Discard changes?" before it leaves. */
  private handleBack(): boolean {
    this.discardShown = true;
    return true;
  }

  @Builder
  barActions() {
    IconButton({
      symbol: Icons.more,
      label: $r('app.string.more_options'),
      eid: 'assign_icons_menu',
      onTap: () => {
        this.menuShown = true;
      },
    })
      .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; this.applyPendingMenuAction(); } })
  }

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.save') })
        .id('assign_icons_save')
        .onClick(() => {
          this.menuShown = false;
          this.savePending = true;
          // The framework's onDisappear runs as the menu finishes closing; this covers the case where
          // it does not come, so the tap is never swallowed.
          this.saveTimer = setTimeout(() => {
            this.applyPendingMenuAction();
          }, MENU_DISMISS_MS);
        })
    }
  }

  @Builder
  pickerBody() {
    IconPicker({
      issuer: this.pickerIssuer,
      onPick: (pack: IconPack, icon: PackIcon) => {
        this.pickIcon(pack, icon);
      },
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_AssignIcons'),
            onBack: () => {
              this.handleBack();
            },
            actions: () => {
              this.barActions();
            },
          })
          List({ space: Space.s }) {
            Repeat<AssignRow>(this.rows)
              .each((ri: RepeatItem<AssignRow>) => {
                ListItem() {
                  AssignIconRow({
                    index: ri.index,
                    issuer: ri.item.issuer,
                    name: ri.item.name,
                    icon: ri.item.icon,
                    iconMime: ri.item.iconMime,
                    iconHash: ri.item.iconHash,
                    pendingPath: ri.item.pendingPath,
                    onTap: () => {
                      this.openPicker(ri.index);
                    },
                    onReset: () => {
                      this.resetPending(ri.index);
                    },
                  })
                }
              })
              .key((item: AssignRow) => `${item.uuid}_${item.pendingPath}`)
          }
          .id('assign_icons_list')
          .width('100%')
          .layoutWeight(1)
          .padding({ left: Space.l, right: Space.l, bottom: Space.l })
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        BottomSheet({
          shown: this.pickerShown,
          title: $r('app.string.pick_icon'),
          eid: 'icon_picker',
          onClose: () => {
            this.pickerShown = false;
          },
          content: () => {
            this.pickerBody();
          },
        })

        ConfirmDialog({
          shown: this.discardShown,
          title: $r('app.string.discard_changes'),
          message: $r('app.string.discard_changes_description'),
          confirmLabel: $r('app.string.save'),
          cancelLabel: $r('app.string.discard'),
          onConfirm: () => {
            this.discardShown = false;
            this.save();
          },
          onCancel: () => {
            this.discardShown = false;
            this.pathStack.pop();
          },
        })

        if (this.errorMessage !== '') {
          Snackbar({
            message: this.errorMessage,
            eid: 'assign_icons_error',
            messageId: 'assign_icons_error_message',
            lifted: false,
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      const param = ctx.pathInfo.param as string | undefined;
      this.load(typeof param === 'string' ? param : '');
    })
    .onBackPressed(() => this.handleBack())
    .id('page_AssignIcons')
  }
}
