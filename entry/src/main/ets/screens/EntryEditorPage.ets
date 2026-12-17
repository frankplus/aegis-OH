// Screen "EntryEditor": one account — its icon, name, issuer, group, note and secret, and under Advanced
// its type, algorithm, digits and period or counter. Save keeps it; Delete (in the overflow menu) removes it.
// Keep the root id 'page_EntryEditor', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Space } from '../theme/Theme';
import { AppBar, BottomSheet, ConfirmDialog, TextButton } from '../kit/Kit';
import { AdvancedFields } from '../components/entryeditor/AdvancedFields';
import { AdvancedHeader } from '../components/entryeditor/AdvancedHeader';
import { EditorFields } from '../components/entryeditor/EditorFields';
import { EditorIconBlock } from '../components/entryeditor/EditorIconBlock';
import { EditorMenu } from '../components/entryeditor/EditorMenu';
import { GroupDialogs } from '../components/entryeditor/GroupDialogs';
import { IconPickerSheet } from '../components/entryeditor/IconPickerSheet';
import { TypeChoices } from '../components/entryeditor/TypeChoices';
import { AlgoChoices } from '../components/entryeditor/AlgoChoices';
import { cleanSecret, isBase32Secret, numberField } from '../components/entryeditor/EntryForm';
import { VaultEntryData } from '../model/VaultEntry';
import { EntryDraft } from '../model/EntryDraft';
import { IconPack, PackIcon, assignIcon, clearIcon } from '../model/IconPacks';
import { VaultStore } from '../model/VaultStore';

const DOMAIN = 0x0000;
const TAG = 'EntryEditor';
const TYPES: string[] = ['totp', 'hotp', 'steam'];
const ALGOS: string[] = ['SHA1', 'SHA256', 'SHA512', 'MD5'];
/** The counter is a 64-bit value in the original; anything above this is not representable. */
const MAX_COUNTER = 9007199254740991;
/** Give the advanced section a frame to lay out before bringing it into view. */
const REVEAL_DELAY_MS = 100;

@ComponentV2
export struct EntryEditorPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** '' for a new entry, an entry's uuid to edit it. */
  @Local uuid: string = '';
  @Local name: string = '';
  @Local issuer: string = '';
  @Local secret: string = '';
  @Local note: string = '';
  @Local type: string = 'totp';
  @Local algo: string = 'SHA1';
  @Local digits: string = '6';
  @Local period: string = '30';
  @Local counter: string = '0';
  /** The entry's usage count, as the advanced section's disabled field shows it. */
  @Local usageCount: string = '0';
  /** The groups the entry is in; the group dialog hands the chosen ones back on Save. */
  @Local entryGroups: string[] = [];
  @Local groupShown: boolean = false;
  /** The icon the entry holds now: the one it came with, or the one the chooser gave it. */
  @Local icon: string = '';
  @Local iconMime: string = '';
  @Local iconHash: string = '';
  @Local iconPickerShown: boolean = false;
  @Local advancedShown: boolean = false;
  @Local typeSheetShown: boolean = false;
  @Local algoSheetShown: boolean = false;
  @Local deleteShown: boolean = false;
  @Local resetShown: boolean = false;
  @Local errorShown: boolean = false;
  /** What the failure dialog is about; each failing action sets its own. */
  @Local errorTitle: ResourceStr = $r('app.string.editor_save_error');
  /** The entry as it is stored; the form's values are copied out of it and back into it on Save. */
  private entry: VaultEntryData = new VaultEntryData();
  private scroller: Scroller = new Scroller();
  private revealTimer: number = -1;

  aboutToAppear(): void {
    this.initStore();
  }

  aboutToDisappear(): void {
    if (this.revealTimer >= 0) {
      clearTimeout(this.revealTimer);
      this.revealTimer = -1;
    }
  }

  private initStore(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
  }

  /** Load once, on the parameter: a screen that holds what the user is entering never reloads in onShown. */
  private load(): void {
    this.initStore();
    const store = VaultStore.getInstance();
    if (this.uuid.length > 0) {
      const found = store.getEntry(this.uuid);
      if (found === null) {
        this.pathStack.pop();
        return;
      }
      this.entry = found.copy();
    } else {
      this.entry = store.newEntry();
      // A scanned QR code arrives as a new account, for the user to check before it enters the vault.
      const draft = EntryDraft.take();
      if (draft !== null) {
        this.entry.issuer = draft.issuer;
        this.entry.name = draft.name;
        this.entry.secret = draft.secret;
        this.entry.type = draft.type;
        this.entry.algo = draft.algo;
        this.entry.digits = draft.digits;
        this.entry.period = draft.period;
        this.entry.counter = draft.counter;
      }
    }
    this.name = this.entry.name;
    this.issuer = this.entry.issuer;
    this.secret = this.entry.secret;
    this.note = this.entry.note;
    this.type = TYPES.includes(this.entry.type) ? this.entry.type : 'totp';
    this.algo = ALGOS.includes(this.entry.algo) ? this.entry.algo : 'SHA1';
    this.digits = `${this.entry.digits}`;
    this.period = `${this.entry.period}`;
    this.counter = `${this.entry.counter}`;
    this.usageCount = `${this.entry.usageCount}`;
    this.entryGroups = this.entry.groups.slice();
    this.icon = this.entry.icon;
    this.iconMime = this.entry.iconMime;
    this.iconHash = this.entry.iconHash;
  }

  private secretError(): ResourceStr {
    if (this.secret.length > 0 && !isBase32Secret(this.secret)) {
      return $r('app.string.editor_secret_invalid');
    }
    return '';
  }

  /** Save is offered only for an entry the original would accept: an issuer, a name and a base32 secret. */
  private canSave(): boolean {
    return this.name.trim().length > 0 && this.issuer.trim().length > 0 && isBase32Secret(this.secret);
  }

  /** The groups the entry is in, as the Group row reads them: their names, or "No group" when it has none. */
  private groupText(): ResourceStr {
    const store = VaultStore.getInstance();
    if (this.entryGroups.length === 0 || !store.isUnlocked()) {
      return $r('app.string.no_group');
    }
    const names: string[] = [];
    for (const uuid of this.entryGroups) {
      const group = store.getDb().findGroup(uuid);
      if (group !== null) {
        names.push(group.name);
      }
    }
    if (names.length === 0) {
      return $r('app.string.no_group');
    }
    return names.join(', ');
  }

  private showError(title: ResourceStr): void {
    this.errorTitle = title;
    this.errorShown = true;
  }

  /** Selecting a type resets what depends on it and swaps the period/counter field, as the original does. */
  private chooseType(next: string): void {
    this.typeSheetShown = false;
    this.type = next;
    this.algo = 'SHA1';
    if (next === 'hotp') {
      this.counter = '0';
      this.digits = '6';
    } else if (next === 'steam') {
      this.period = '30';
      this.digits = '5';
    } else {
      this.period = '30';
      this.digits = '6';
    }
  }

  private chooseAlgo(next: string): void {
    this.algoSheetShown = false;
    this.algo = next;
  }

  private openSheet(type: boolean): void {
    this.getUIContext().getFocusController().clearFocus();
    if (type) {
      this.typeSheetShown = true;
    } else {
      this.algoSheetShown = true;
    }
  }

  private openGroupSheet(): void {
    this.getUIContext().getFocusController().clearFocus();
    this.groupShown = true;
  }

  private openIconPicker(): void {
    this.getUIContext().getFocusController().clearFocus();
    this.iconPickerShown = true;
  }

  /** The chooser gave an icon: it shows on the account at once, and Save writes it into the vault. */
  private pickIcon(pack: IconPack, icon: PackIcon): void {
    this.errorShown = false;
    this.iconPickerShown = false;
    const chosen = new VaultEntryData();
    if (!assignIcon(chosen, pack, icon)) {
      hilog.error(DOMAIN, TAG, 'the icon of the pack could not be read');
      this.showError($r('app.string.saving_assign_icons_error'));
      return;
    }
    this.icon = chosen.icon;
    this.iconMime = chosen.iconMime;
    this.iconHash = chosen.iconHash;
  }

  /** The original's "Restore default icon": the account goes back to having no icon of its own. */
  private useDefaultIcon(): void {
    clearIcon(this.entry);
    this.icon = this.entry.icon;
    this.iconMime = this.entry.iconMime;
    this.iconHash = this.entry.iconHash;
  }

  private toggleAdvanced(): void {
    this.advancedShown = !this.advancedShown;
    if (!this.advancedShown) {
      return;
    }
    this.getUIContext().getFocusController().clearFocus();
    if (this.revealTimer >= 0) {
      clearTimeout(this.revealTimer);
    }
    this.revealTimer = setTimeout(() => {
      this.revealTimer = -1;
      this.scroller.scrollEdge(Edge.Bottom);
    }, REVEAL_DELAY_MS);
  }

  private saveEntry(): void {
    this.errorShown = false;
    if (!this.canSave()) {
      return;
    }
    const entry = this.entry.copy();
    entry.name = this.name.trim();
    entry.issuer = this.issuer.trim();
    entry.note = this.note;
    entry.secret = cleanSecret(this.secret);
    entry.type = this.type;
    entry.algo = this.algo;
    entry.digits = numberField(this.digits, this.type === 'steam' ? 5 : 6, 1, 10);
    entry.period = numberField(this.period, 30, 1, 86400);
    entry.counter = numberField(this.counter, 0, 0, MAX_COUNTER);
    // What the group dialog and the icon chooser left on the screen goes into the vault with the rest.
    entry.groups = this.entryGroups.slice();
    entry.icon = this.icon;
    entry.iconMime = this.iconMime;
    entry.iconHash = this.iconHash;
    try {
      VaultStore.getInstance().put(entry);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'save failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.editor_save_error'));
      return;
    }
    this.leave();
  }

  private resetUsage(): void {
    this.errorShown = false;
    try {
      VaultStore.getInstance().resetUsageCount(this.uuid);
      this.usageCount = '0';
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'resetting the usage count failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.editor_save_error'));
    }
  }

  private deleteEntry(): void {
    this.errorShown = false;
    try {
      VaultStore.getInstance().deleteEntries([this.uuid]);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'delete failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.editor_save_error'));
      return;
    }
    this.leave();
  }

  private leave(): void {
    this.getUIContext().getFocusController().clearFocus();
    this.pathStack.pop();
  }

  @Builder
  fields() {
    EditorFields({
      name: this.name,
      issuer: this.issuer,
      group: this.groupText(),
      note: this.note,
      secret: this.secret,
      secretError: this.secretError(),
      onName: (value: string) => { this.name = value; },
      onIssuer: (value: string) => { this.issuer = value; },
      onNote: (value: string) => { this.note = value; },
      onSecret: (value: string) => { this.secret = value; },
      onOpenGroup: () => { this.openGroupSheet(); },
    })
  }

  @Builder
  barActions() {
    TextButton({
      label: $r('app.string.save'),
      eid: 'save_entry',
      isEnabled: this.canSave(),
      onTap: () => { this.saveEntry(); },
    })
    // The original's overflow is there in both modes, hiding Delete while the entry is new and the
    // default icon while the entry has none of its own.
    EditorMenu({
      canDelete: this.uuid.length > 0,
      canUseDefaultIcon: this.icon.length > 0,
      onEditIcon: () => { this.openIconPicker(); },
      onResetUsage: () => { this.resetShown = true; },
      onDefaultIcon: () => { this.useDefaultIcon(); },
      onDelete: () => { this.deleteShown = true; },
    })
  }

  @Builder
  typeSheetBody() {
    TypeChoices({
      selected: this.type,
      onPick: (picked: string) => { this.chooseType(picked); },
    })
  }

  @Builder
  algoSheetBody() {
    AlgoChoices({
      selected: this.algo,
      onPick: (picked: string) => { this.chooseAlgo(picked); },
    })
  }

  @Builder
  iconPickerBody() {
    IconPickerSheet({
      issuer: this.issuer,
      onPick: (pack: IconPack, icon: PackIcon) => { this.pickIcon(pack, icon); },
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: this.uuid.length > 0 ? $r('app.string.title_activity_edit_entry') : $r('app.string.add_new_entry'),
            leading: 'close',
            backId: 'editor_close',
            titleId: 'editor_title',
            onBack: () => { this.leave(); },
            actions: () => { this.barActions(); },
          })
          Scroll(this.scroller) {
            Column({ space: Space.l }) {
              EditorIconBlock({
                icon: this.icon,
                iconMime: this.iconMime,
                iconHash: this.iconHash,
                issuer: this.issuer,
                name: this.name,
                onTap: () => { this.openIconPicker(); },
              })
              this.fields()
              AdvancedHeader({
                expanded: this.advancedShown,
                onToggle: () => { this.toggleAdvanced(); },
              })
              if (this.advancedShown) {
                AdvancedFields({
                  type: this.type,
                  algo: this.algo,
                  digits: this.digits,
                  period: this.period,
                  counter: this.counter,
                  usageCount: this.usageCount,
                  showUsage: this.uuid.length > 0,
                  onOpenType: () => { this.openSheet(true); },
                  onOpenAlgo: () => { this.openSheet(false); },
                  onDigits: (value: string) => { this.digits = value; },
                  onPeriod: (value: string) => { this.period = value; },
                  onCounter: (value: string) => { this.counter = value; },
                })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: Space.l, right: Space.l, top: Space.l, bottom: Space.xl })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        GroupDialogs({
          shown: this.groupShown,
          selected: this.entryGroups,
          onSaved: (uuids: string[]) => { this.entryGroups = uuids; },
          onClose: () => { this.groupShown = false; },
        })
        BottomSheet({
          shown: this.iconPickerShown,
          title: $r('app.string.pick_icon'),
          eid: 'icon_picker',
          onClose: () => { this.iconPickerShown = false; },
          content: () => {
            this.iconPickerBody();
          },
        })
        BottomSheet({
          shown: this.typeSheetShown,
          title: $r('app.string.type'),
          eid: 'type_sheet',
          onClose: () => { this.typeSheetShown = false; },
          content: () => {
            this.typeSheetBody();
          },
        })
        BottomSheet({
          shown: this.algoSheetShown,
          title: $r('app.string.algorithm_hint'),
          eid: 'algo_sheet',
          onClose: () => { this.algoSheetShown = false; },
          content: () => {
            this.algoSheetBody();
          },
        })
        ConfirmDialog({
          shown: this.resetShown,
          title: $r('app.string.editor_reset_usage_count'),
          message: $r('app.string.editor_reset_usage_count_dialog'),
          confirmLabel: $r('app.string.editor_yes'),
          cancelLabel: $r('app.string.editor_no'),
          onConfirm: () => {
            this.resetShown = false;
            this.resetUsage();
          },
          onCancel: () => { this.resetShown = false; },
        })
        ConfirmDialog({
          shown: this.deleteShown,
          title: $r('app.string.delete_entry'),
          message: $r('app.string.delete_entry_description'),
          confirmLabel: $r('app.string.action_delete'),
          destructive: true,
          onConfirm: () => { this.deleteShown = false; this.deleteEntry(); },
          onCancel: () => { this.deleteShown = false; },
        })
        ConfirmDialog({
          shown: this.errorShown,
          title: this.errorTitle,
          showCancel: false,
          onConfirm: () => { this.errorShown = false; },
          onCancel: () => { this.errorShown = false; },
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      const param = ctx.pathInfo.param as string | undefined;
      this.uuid = typeof param === 'string' ? param : '';
      this.load();
    })
    .id('page_EntryEditor')
  }
}
