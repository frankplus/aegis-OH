// Screen "ImportExport": the vault's way in and out. Import reads an Aegis vault file the user picks
// (asking for its password when it is encrypted) and opens the import screen on what it decoded; Export
// opens the original's dialog and writes the file the user picks, as an Aegis vault (encrypted or plain)
// or as the Google Authenticator text file.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, ContentDialog, ListRow, Snackbar, TextField } from '../kit/Kit';
import { ExportDialog, FORMAT_AEGIS, FORMAT_GOOGLE_AUTH } from '../components/importexport/ExportDialog';
import { VaultStore } from '../model/VaultStore';
import { Prefs } from '../model/Prefs';
import { ImportSession } from '../model/ImportSession';
import { pickFileToRead, pickFileToWrite, readTextFile, writeTextFile } from '../model/Pickers';
import {
  ImportSource, exportGoogleAuthUris, importDb, readImport, unlockImport,
} from '../model/VaultPortability';
import { formatStamp } from '../model/BackupManager';
import { buildVaultFile, createPasswordSlotAsync } from '../model/Vault';
import { VaultDb, serializeVaultDb } from '../model/VaultEntry';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';

const DOMAIN = 0x0000;
const TAG = 'ImportExport';

@ComponentV2
export struct ImportExportPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local exportShown: boolean = false;
  @Local exportedShown: boolean = false;
  @Local errorShown: boolean = false;
  @Local errorText: ResourceStr = '';
  /** The import's password dialog (an encrypted file) and the export's (a vault with no password of its own). */
  @Local importPasswordShown: boolean = false;
  @Local importPassword: string = '';
  @Local importPasswordError: boolean = false;
  @Local exportPasswordShown: boolean = false;
  @Local exportPassword: string = '';
  @Local exportPasswordConfirm: string = '';
  @Local exportPasswordError: boolean = false;
  private pendingImport: string = '';
  private busy: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
  }

  private context(): common.Context {
    return this.getUIContext().getHostContext() as common.Context;
  }

  private showError(message: ResourceStr): void {
    this.errorText = message;
    this.errorShown = true;
  }

  // ---- import ----------------------------------------------------------------

  /** Pick a file and read it; an encrypted one asks for its password before the import screen opens. */
  private async startImport(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.errorShown = false;
    try {
      const uri = await pickFileToRead(this.context());
      if (uri.length === 0) {
        return;
      }
      let text = '';
      try {
        text = readTextFile(uri);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'reading the picked file failed: %{public}s', JSON.stringify(e));
        this.showError($r('app.string.reading_file_error'));
        return;
      }
      let source: ImportSource;
      try {
        source = readImport(text);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'parsing the picked file failed: %{public}s', JSON.stringify(e));
        this.showError($r('app.string.parsing_file_error'));
        return;
      }
      if (source.encrypted) {
        this.pendingImport = text;
        this.importPassword = '';
        this.importPasswordError = false;
        this.importPasswordShown = true;
        return;
      }
      this.openImportScreen(source.file.dbRaw);
    } finally {
      this.busy = false;
    }
  }

  /** The password of an encrypted vault file was entered: unlock it and open the import screen. */
  private async unlockImportFile(): Promise<void> {
    const text = this.pendingImport;
    this.importPasswordShown = false;
    try {
      const source = readImport(text);
      const dbText = await unlockImport(source.file, this.importPassword);
      if (dbText === null) {
        this.importPasswordShown = true;
        this.importPasswordError = true;
        return;
      }
      this.openImportScreen(dbText);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'unlocking the picked file failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.decryption_error'));
    }
  }

  private openImportScreen(dbText: string): void {
    let db: VaultDb;
    try {
      db = importDb(dbText);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the imported vault could not be read: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.parsing_file_error'));
      return;
    }
    ImportSession.set(db.entries, db.groups);
    // The original unchecks the entries the vault already holds; the import screen says how many.
    for (const i of ImportSession.duplicates(VaultStore.getInstance().getEntries())) {
      ImportSession.setChecked(i, false);
    }
    this.pathStack.pushPathByName('ImportEntries', null);
  }

  // ---- export ----------------------------------------------------------------

  /**
   * The original's `startGoogleAuthenticatorStyleExport`: the transfer screen shows the whole vault as the
   * batch of QR codes Google Authenticator reads. It passes the accounts, not the codes: that screen builds
   * them, as it does for the selection menu's Transfer.
   */
  private exportForGoogleAuth(): void {
    const uuids = VaultStore.getInstance().getEntries().map((e) => e.uuid);
    this.pathStack.pushPathByName('TransferEntries', JSON.stringify({ uuids: uuids, google: true }));
  }

  private exportFileName(format: number, encrypt: boolean): string {
    const stamp = formatStamp(Date.now());
    if (format === FORMAT_GOOGLE_AUTH) {
      return `aegis-export-uri-${stamp}.txt`;
    }
    return encrypt ? `aegis-export-${stamp}.json` : `aegis-export-plain-${stamp}.json`;
  }

  /** The dialog's OK: build the text, ask for a password when a plain vault is being encrypted, then write. */
  private async confirmExport(format: number, encrypt: boolean): Promise<void> {
    this.exportShown = false;
    const store = VaultStore.getInstance();
    if (format === FORMAT_GOOGLE_AUTH) {
      await this.writeExport(exportGoogleAuthUris(store.getEntries()), false, format);
      return;
    }
    if (!encrypt) {
      await this.writeExport(store.toFileText(false), false, format);
      return;
    }
    if (store.isEncrypted()) {
      await this.writeExport(store.toFileText(true), true, format);
      return;
    }
    // A vault with no password of its own: the original asks for one before it exports.
    this.exportPassword = '';
    this.exportPasswordConfirm = '';
    this.exportPasswordError = false;
    this.exportPasswordShown = true;
  }

  /** The export password was set: seal a copy of the vault under it and write that. */
  private async confirmExportPassword(): Promise<void> {
    if (this.exportPassword.length === 0 || this.exportPassword !== this.exportPasswordConfirm) {
      this.exportPasswordError = true;
      return;
    }
    this.exportPasswordShown = false;
    const store = VaultStore.getInstance();
    try {
      const master = new Uint8Array(32);
      master.set(new Uint8Array(cryptoFramework.createRandom().generateRandomSync(32).data));
      const slot = await createPasswordSlotAsync(this.exportPassword, master, util.generateRandomUUID(true));
      const text = buildVaultFile(serializeVaultDb(store.getDb()), [slot], master);
      await this.writeExport(text, true, FORMAT_AEGIS);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'sealing the export failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.exporting_vault_error'));
    }
  }

  private async writeExport(text: string, encrypted: boolean, format: number): Promise<void> {
    const uri = await pickFileToWrite(this.context(), this.exportFileName(format, encrypted));
    if (uri.length === 0) {
      return;
    }
    try {
      writeTextFile(uri, text);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writing the export failed: %{public}s', JSON.stringify(e));
      this.showError($r('app.string.exporting_vault_error'));
      return;
    }
    // An export counts as a backup, and a plain one leaves the original's warning on the list.
    const prefs = Prefs.getInstance();
    prefs.setLatestExportTimeNow();
    if (!encrypted) {
      prefs.setIsPlaintextBackupWarningNeeded(true);
    }
    this.exportedShown = true;
  }

  // ---- the export dialog's parts ---------------------------------------------

  @Builder
  importPasswordContent() {
    Column({ space: Space.m }) {
      TextField({
        text: this.importPassword,
        eid: 'import_password',
        inputType: InputType.Password,
        error: this.importPasswordError ? $r('app.string.import_password_incorrect') : '',
        errorId: 'import_password_error',
        onChange: (v: string) => {
          this.importPassword = v;
        },
      })
    }
    .width('100%')
  }

  @Builder
  exportPasswordContent() {
    Column({ space: Space.m }) {
      TextField({
        label: $r('app.string.set_password'),
        text: this.exportPassword,
        eid: 'export_password',
        inputType: InputType.Password,
        onChange: (v: string) => {
          this.exportPassword = v;
        },
      })
      TextField({
        label: $r('app.string.set_password_confirm'),
        text: this.exportPasswordConfirm,
        eid: 'export_password_confirm',
        inputType: InputType.Password,
        error: this.exportPasswordError ? $r('app.string.password_equality_error') : '',
        errorId: 'export_password_error',
        onChange: (v: string) => {
          this.exportPasswordConfirm = v;
        },
      })
    }
    .width('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_ImportExport'),
            onBack: () => { this.pathStack.pop(); },
          })
          Column() {
            Column() {
              ListRow({
                title: $r('app.string.import_action'),
                subtitle: $r('app.string.import_action_summary'),
                chevron: true,
                eid: 'import_action',
                onTap: () => { this.startImport(); },
              })
              Divider().color(AppColors.divider)
              ListRow({
                title: $r('app.string.export_action'),
                subtitle: $r('app.string.export_action_summary'),
                chevron: true,
                eid: 'export_action',
                onTap: () => { this.exportShown = true; },
              })
              Divider().color(AppColors.divider)
              // The original's `pref_google_auth_style_export`: the whole vault in the format Google
              // Authenticator reads, as a batch of QR codes on the transfer screen.
              ListRow({
                title: $r('app.string.pref_google_auth_export_title'),
                subtitle: $r('app.string.pref_google_auth_export_descriptor'),
                chevron: true,
                eid: 'google_auth_export',
                onTap: () => { this.exportForGoogleAuth(); },
              })
            }
            .width('100%')
            .backgroundColor(AppColors.surface)
            .borderRadius(Radius.l)
            .clip(true)
          }
          .width('100%')
          .padding({ left: Space.l, right: Space.l, top: Space.s })

          if (this.errorShown) {
            Text(this.errorText)
              .id('import_export_error')
              .fontSize(Type.secondary)
              .fontColor(AppColors.danger)
              .width('100%')
              .padding({ left: Space.l, right: Space.l, top: Space.m })
          }
        }
        .width('100%')
        .height('100%')

        if (this.exportedShown) {
          Snackbar({ message: $r('app.string.exported_vault'), eid: 'exported_snackbar', messageId: 'exported_message' })
        }

        ExportDialog({
          shown: this.exportShown,
          onExport: (fmt: number, enc: boolean) => { this.confirmExport(fmt, enc); },
          onClose: () => { this.exportShown = false; },
        })

        if (this.importPasswordShown) {
          ContentDialog({
            shown: this.importPasswordShown,
            title: $r('app.string.enter_password_aegis_title'),
            confirmLabel: $r('app.string.unlock'),
            confirmId: 'import_unlock',
            cancelId: 'import_cancel',
            eid: 'import_password_dialog',
            onConfirm: () => { this.unlockImportFile(); },
            onClose: () => { this.importPasswordShown = false; },
            content: () => { this.importPasswordContent(); },
          })
        }

        if (this.exportPasswordShown) {
          ContentDialog({
            shown: this.exportPasswordShown,
            title: $r('app.string.set_password'),
            confirmLabel: $r('app.string.kit_ok'),
            confirmId: 'export_password_ok',
            cancelId: 'export_password_cancel',
            eid: 'export_password_dialog',
            onConfirm: () => { this.confirmExportPassword(); },
            onClose: () => { this.exportPasswordShown = false; },
            content: () => { this.exportPasswordContent(); },
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_ImportExport')
  }
}
