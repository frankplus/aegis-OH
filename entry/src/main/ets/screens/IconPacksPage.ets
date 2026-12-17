// Screen "IconPacks": The installed icon packs, their removal, and importing a new one from a ZIP.
// Keep the root id 'page_IconPacks', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
//
// The original (com.beemdevelopment.aegis.ui.fragments.preferences.IconPacksManagerFragment): a list of
// installed packs, each with a name, its icon count and a delete button; a message where the list is empty;
// a "+" floating button that picks a ZIP and imports it. Removing one asks first; an import of a pack that
// is already installed asks whether to overwrite it; a failure shows the original's error dialog.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Space } from '../theme/Theme';
import { AppBar, ConfirmDialog, EmptyState, Fab, Icons, Snackbar } from '../kit/Kit';
import { IconPackRow } from '../components/iconpacks/IconPackRow';
import { IconPack, IconPacks } from '../model/IconPacks';
import { copyUriToSandbox, pickArchiveToRead } from '../model/Pickers';
import { VaultStore } from '../model/VaultStore';

const DOMAIN = 0x0000;
const TAG = 'IconPacks';
/** The ZIP the picker returned is copied here, because the ZIP reader does not take the picker's URI. */
const IMPORT_FILE: string = 'icon_pack_import.zip';

@ComponentV2
export struct IconPacksPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local packs: IconPack[] = [];
  @Local removeShown: boolean = false;
  @Local existsShown: boolean = false;
  @Local errorShown: boolean = false;
  @Local errorMessage: ResourceStr = '';
  /** The ZIP is being copied and read: the original shows "Importing icon pack" while its task runs. */
  @Local importing: boolean = false;
  /** The pack the remove dialog is about, and the installed pack the overwrite dialog is about. */
  private pendingRemove: IconPack | null = null;
  private pendingExisting: IconPack | null = null;
  /** The sandbox copy of the picked ZIP, so an overwrite can import the same file again. */
  private importPath: string = '';

  aboutToAppear(): void {
    // The entry ability initialized the stores before the first page; this covers a screen opened without
    // it, and IconPacks.init installs this app's bundled pack on a first launch.
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
    this.reload();
  }

  /** The installed packs, as the store has them (an import or a removal already rescanned it). */
  private reload(): void {
    this.packs = IconPacks.getPacks().slice();
  }

  private showError(message: ResourceStr): void {
    this.errorMessage = message;
    this.errorShown = true;
  }

  // ---- removal -----------------------------------------------------------------

  private askRemove(pack: IconPack): void {
    this.pendingRemove = pack;
    this.removeShown = true;
  }

  private confirmRemove(): void {
    const pack = this.pendingRemove;
    this.pendingRemove = null;
    if (pack === null) {
      return;
    }
    if (IconPacks.removePack(pack)) {
      this.reload();
    } else {
      this.showError($r('app.string.icon_pack_delete_error'));
    }
  }

  // ---- import ------------------------------------------------------------------

  /** The "+" button: pick a ZIP, copy it into the sandbox and import it, as the original's import task does. */
  private async importIconPack(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.Context;
    let uri = '';
    try {
      uri = await pickArchiveToRead(context);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the archive picker failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.icon_pack_import_error'));
      return;
    }
    if (uri.length === 0) {
      return;
    }
    this.importPath = `${context.filesDir}/${IMPORT_FILE}`;
    this.importing = true;
    try {
      copyUriToSandbox(uri, this.importPath);
      await this.importFrom(this.importPath);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'importing an icon pack failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.icon_pack_import_error'));
    } finally {
      this.importing = false;
    }
  }

  /** Import the ZIP at `path`: the pack is added, or the overwrite question is asked, or the error is shown. */
  private async importFrom(path: string): Promise<void> {
    const result = await IconPacks.importPack(path);
    if (result.status === 'ok') {
      this.reload();
      return;
    }
    if (result.status === 'exists' && result.existing !== null) {
      this.pendingExisting = result.existing;
      this.existsShown = true;
      return;
    }
    this.showError($r('app.string.icon_pack_import_error'));
  }

  /** "Yes" on the overwrite question: the installed pack goes and the same ZIP is imported again. */
  private async overwrite(): Promise<void> {
    const existing = this.pendingExisting;
    this.pendingExisting = null;
    if (existing === null) {
      return;
    }
    if (!IconPacks.removePack(existing)) {
      this.showError($r('app.string.icon_pack_delete_error'));
      return;
    }
    this.importing = true;
    try {
      await this.importFrom(this.importPath);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 're-importing an icon pack failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.icon_pack_import_error'));
    } finally {
      this.importing = false;
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_IconPacks'), onBack: () => { this.pathStack.pop(); } })
          if (this.packs.length > 0) {
            List({ space: Space.s }) {
              Repeat<IconPack>(this.packs)
                .each((ri: RepeatItem<IconPack>) => {
                  ListItem() {
                    IconPackRow({
                      index: ri.index,
                      name: ri.item.name,
                      version: ri.item.version,
                      iconCount: ri.item.icons.length,
                      onRemove: () => {
                        this.askRemove(ri.item);
                      },
                    })
                  }
                })
                .key((item: IconPack) => `${item.uuid}_${item.name}_${item.version}_${item.icons.length}`)
            }
            .width('100%')
            .layoutWeight(1)
            .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xxl })
            .scrollBar(BarState.Off)
          } else {
            EmptyState({
              symbol: Icons.archive,
              title: $r('app.string.no_icon_packs_title'),
              message: $r('app.string.no_icon_packs'),
              eid: 'icon_packs_empty',
            })
          }
        }
        .width('100%')
        .height('100%')

        Fab({
          symbol: Icons.add,
          label: $r('app.string.import_action'),
          eid: 'icon_pack_import',
          onTap: () => {
            this.importIconPack();
          },
        })

        if (this.importing) {
          Snackbar({
            message: $r('app.string.importing_icon_pack'),
            eid: 'icon_pack_importing',
            messageId: 'icon_pack_importing_message',
          })
        }

        ConfirmDialog({
          shown: this.removeShown,
          title: $r('app.string.remove_icon_pack'),
          message: $r('app.string.remove_icon_pack_description'),
          confirmLabel: $r('app.string.editor_yes'),
          cancelLabel: $r('app.string.editor_no'),
          destructive: true,
          onConfirm: () => {
            this.removeShown = false;
            this.confirmRemove();
          },
          onCancel: () => {
            this.removeShown = false;
            this.pendingRemove = null;
          },
        })

        ConfirmDialog({
          shown: this.existsShown,
          title: $r('app.string.error_occurred'),
          message: $r('app.string.icon_pack_import_exists_error'),
          confirmLabel: $r('app.string.editor_yes'),
          cancelLabel: $r('app.string.editor_no'),
          onConfirm: () => {
            this.existsShown = false;
            this.overwrite();
          },
          onCancel: () => {
            this.existsShown = false;
            this.pendingExisting = null;
          },
        })

        ConfirmDialog({
          shown: this.errorShown,
          title: $r('app.string.error_occurred'),
          message: this.errorMessage,
          confirmLabel: $r('app.string.kit_ok'),
          showCancel: false,
          onConfirm: () => {
            this.errorShown = false;
          },
          onCancel: () => {
            this.errorShown = false;
          },
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onShown(() => {
      this.reload();
    })
    .id('page_IconPacks')
  }
}
