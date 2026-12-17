// Screen "TransferEntries": an account's otpauth code as a QR code that another Aegis scans.
//
// The original (com.beemdevelopment.aegis.ui.TransferEntriesActivity) is opened with the entries to show
// and draws one QR per entry; the Import & Export row opens it with the whole vault as the Google
// Authenticator batch format instead (one QR per batch of ten accounts). Next walks the QRs and finishes
// the screen on the last, Previous walks back, the count says which one is shown, Copy puts the shown
// URI on the clipboard and a tap on the QR toggles the window's full brightness.
//
// Keep the root id 'page_TransferEntries', the pathStack consumer and this frame (Stack > Column > AppBar,
// then the content): the factory's walker and the navigation host rely on them.
import { common } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { AppColors, Space, Type } from '../theme/Theme';
import { AppBar, SecondaryButton, Snackbar, TextButton } from '../kit/Kit';
import { VaultEntryData } from '../model/VaultEntry';
import { VaultStore } from '../model/VaultStore';
import { googleAuthUri } from '../model/VaultPortability';
import { isGoogleAuthCompatible, migrationUri } from '../model/Otpauth';

const DOMAIN = 0x0000;
const TAG = 'Transfer';
/** The original's `qrSize`: at most ten accounts fit in one Google Authenticator QR code. */
const BATCH_SIZE: number = 10;
/** The QR is square; this is the size it is given before the layout reports the room it really has. */
const QR_INITIAL: number = 200;
/** However long the text around it grows, the QR never goes below this. */
const QR_MIN: number = 96;
/** How long a failed copy stays at the bottom of the screen. */
const ERROR_MILLIS: number = 4000;
/** The window brightness that means "follow the system", what the original restores on the second tap. */
const BRIGHTNESS_SYSTEM: number = -1;
const BRIGHTNESS_FULL: number = 1;

/** One QR the screen shows: the URI it draws and, in the Aegis style, the account it belongs to. */
class TransferItem {
  uri: string = '';
  issuer: string = '';
  name: string = '';
}

/** What the list pushes: the entries to show (their uuids), and whether this is the Google export. */
class TransferParam {
  uuids: string[] = [];
  google: boolean = false;
}

@ComponentV2
export struct TransferEntriesPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local items: TransferItem[] = [];
  /** Which QR is shown, 1-based as the original's `_currentEntryCount`. */
  @Local current: number = 1;
  /** The original's `qr_count` plural: "1 / 3 QR codes". */
  @Local count: string = '';
  @Local description: ResourceStr = '';
  @Local qrSize: number = QR_INITIAL;
  @Local errorShown: boolean = false;
  /** The Google Authenticator export: the batch description, and no account and no Copy. */
  private google: boolean = false;
  /** The QR is at full brightness after the first tap on it. */
  private brightnessMaxed: boolean = false;
  private leaveTimer: number = -1;
  private errorTimer: number = -1;

  aboutToAppear(): void {
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
  }

  aboutToDisappear(): void {
    this.clearTimer(this.leaveTimer);
    this.leaveTimer = -1;
    this.clearTimer(this.errorTimer);
    this.errorTimer = -1;
  }

  private clearTimer(timer: number): void {
    if (timer >= 0) {
      clearTimeout(timer);
    }
  }

  // ---- what the screen shows --------------------------------------------------

  /** The parameter the list pushes: the uuids to show and the Google Authenticator flag. */
  private parseParam(param: string): TransferParam {
    const out = new TransferParam();
    if (param.length === 0) {
      return out;
    }
    try {
      const parsed = JSON.parse(param) as Record<string, Object>;
      out.google = parsed.google === true;
      const uuids = parsed.uuids;
      if (Array.isArray(uuids)) {
        for (const uuid of uuids as Object[]) {
          if (typeof uuid === 'string') {
            out.uuids.push(uuid);
          }
        }
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the transfer parameter could not be read: %{public}s', JSON.stringify(e));
    }
    return out;
  }

  /**
   * The QRs to show, built once from the parameter (the screen never reloads: what it shows comes from
   * the entries it was pushed with). The Aegis style is one QR per account, the Google Authenticator one
   * a QR per batch of ten compatible accounts.
   */
  private load(param: string): void {
    const pushed = this.parseParam(param);
    this.google = pushed.google;
    this.description = pushed.google
      ? $r('app.string.google_auth_compatible_transfer_description')
      : $r('app.string.transfer_entry_description');

    const store = VaultStore.getInstance();
    const entries: VaultEntryData[] = [];
    for (const uuid of pushed.uuids) {
      const entry = store.getEntry(uuid);
      if (entry !== null) {
        entries.push(entry);
      }
    }

    const items: TransferItem[] = pushed.google
      ? this.buildBatches(entries)
      : this.buildSingleQrs(entries);

    if (items.length === 0) {
      // The original's "no data to export": it says so and leaves the screen.
      this.leaveTimer = setTimeout(() => {
        this.leaveTimer = -1;
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.pref_google_auth_export_no_data') });
        this.pathStack.pop();
      }, 0);
      return;
    }

    this.items = items;
    this.current = 1;
    this.refreshCount();
  }

  /** The Aegis style: one QR per account, its issuer and name under it. */
  private buildSingleQrs(entries: VaultEntryData[]): TransferItem[] {
    const items: TransferItem[] = [];
    for (const entry of entries) {
      try {
        const item = new TransferItem();
        item.uri = googleAuthUri(entry);
        item.issuer = entry.issuer;
        item.name = entry.name;
        items.push(item);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'the URI of an entry could not be built: %{public}s', JSON.stringify(e));
      }
    }
    return items;
  }

  /**
   * The Google Authenticator style: only the accounts a migration payload carries, ten to a QR, as the
   * original's `startGoogleAuthenticatorStyleExport` splits them (one batch id for the whole set).
   */
  private buildBatches(entries: VaultEntryData[]): TransferItem[] {
    const compatible = entries.filter((e: VaultEntryData) => isGoogleAuthCompatible(e));
    const batchSize = Math.ceil(compatible.length / BATCH_SIZE);
    const batchId = Math.floor(Math.random() * 2147483647);
    const items: TransferItem[] = [];
    for (let index = 0; index < batchSize; index++) {
      const batch = compatible.slice(index * BATCH_SIZE, (index + 1) * BATCH_SIZE);
      try {
        const item = new TransferItem();
        item.uri = migrationUri(batch, batchId, index, batchSize);
        items.push(item);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'the batch QR could not be built: %{public}s', JSON.stringify(e));
      }
    }
    return items;
  }

  /** The original's `qr_count`: the QR shown, out of the QRs there are. */
  private refreshCount(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    const total = this.items.length;
    this.count = context.resourceManager.getIntPluralStringByNameSync('qr_count', total, this.current, total);
  }

  private shown(): TransferItem | null {
    if (this.current < 1 || this.current > this.items.length) {
      return null;
    }
    return this.items[this.current - 1];
  }

  // ---- what the screen does ---------------------------------------------------

  /** Next: the next QR, and on the last one the screen is left, as the original's `finish()` does. */
  private next(): void {
    if (this.current < this.items.length) {
      this.current = this.current + 1;
      this.refreshCount();
      return;
    }
    this.pathStack.pop();
  }

  private previous(): void {
    if (this.current > 1) {
      this.current = this.current - 1;
      this.refreshCount();
    }
  }

  /** The original's Next button: "Done" once the last QR is the one shown. */
  private nextLabel(): ResourceStr {
    return this.current >= this.items.length ? $r('app.string.done') : $r('app.string.next');
  }

  /** Copy the shown QR's URI, as the original's `btnCopyClipboard` does. */
  private copyUri(): void {
    const item = this.shown();
    if (item === null) {
      return;
    }
    this.errorShown = false;
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, item.uri);
      pasteboard.getSystemPasteboard().setDataSync(data);
      hilog.info(0x0000, 'Transfer', '%{public}s', 'uri copied to clipboard');
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'copying the URI failed: %{public}s', JSON.stringify(e));
      this.showError();
    }
  }

  /** The original's `unable_to_copy_uri_to_clipboard`. */
  private showError(): void {
    this.errorShown = true;
    this.clearTimer(this.errorTimer);
    this.errorTimer = setTimeout(() => {
      this.errorTimer = -1;
      this.errorShown = false;
    }, ERROR_MILLIS);
  }

  /** The original's tap on the QR: full brightness, and the device's own brightness on the next tap. */
  private toggleBrightness(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    const wanted = this.brightnessMaxed ? BRIGHTNESS_SYSTEM : BRIGHTNESS_FULL;
    window.getLastWindow(context).then((win: window.Window) => {
      win.setWindowBrightness(wanted).then(() => {
        this.brightnessMaxed = !this.brightnessMaxed;
      }).catch((e: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'the window brightness could not be set: %{public}s', JSON.stringify(e));
      });
    }).catch((e: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'the window could not be read: %{public}s', JSON.stringify(e));
    });
  }

  /** The QR area reports the room it has: the QR is the largest square that fits in it. */
  private fitQr(area: Area): void {
    const width = area.width as number;
    const height = area.height as number;
    const size = Math.floor(Math.min(width, height));
    if (size < QR_MIN || size === this.qrSize) {
      return;
    }
    this.qrSize = size;
  }

  @Builder
  qrArea() {
    Column() {
      QRCode(this.shown() !== null ? (this.shown() as TransferItem).uri : '')
        .id('transfer_qr')
        .width(this.qrSize)
        .height(this.qrSize)
        .color($r('app.color.transfer_qr_module'))
        .backgroundColor($r('app.color.transfer_qr_background'))
        .onClick(() => { this.toggleBrightness(); })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .onAreaChange((_old: Area, area: Area) => { this.fitQr(area); })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          AppBar({
            title: $r('app.string.title_TransferEntries'),
            onBack: () => { this.pathStack.pop(); },
          })

          Column() {
            Text(this.description)
              .id('transfer_description')
              .fontSize(Type.secondary)
              .fontColor(AppColors.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .constraintSize({ minHeight: 24 })

            this.qrArea()

            Text(this.shown() !== null ? (this.shown() as TransferItem).issuer : '')
              .id('transfer_issuer')
              .fontSize(Type.subtitle)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.textPrimary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .constraintSize({ minHeight: 24 })

            Text(this.shown() !== null ? (this.shown() as TransferItem).name : '')
              .id('transfer_name')
              .fontSize(Type.body)
              .fontColor(AppColors.textPrimary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .constraintSize({ minHeight: 24 })

            // The original shows Copy only for the Aegis style: a migration QR is not an otpauth URI.
            SecondaryButton({
              label: $r('app.string.copy_uri'),
              eid: 'transfer_copy',
              fill: false,
              onTap: () => { this.copyUri(); },
            })
              .visibility(this.google ? Visibility.Hidden : Visibility.Visible)

            Text($r('app.string.transfer_entry_brightness'))
              .fontSize(Type.caption)
              .fontColor(AppColors.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Center)

            Text(this.count)
              .id('transfer_count')
              .fontSize(Type.body)
              .fontColor(AppColors.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .constraintSize({ minHeight: 24 })
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: Space.xl, right: Space.xl, top: Space.m })

          Row() {
            TextButton({
              label: $r('app.string.previous'),
              eid: 'transfer_previous',
              onTap: () => { this.previous(); },
            })
              .visibility(this.current > 1 ? Visibility.Visible : Visibility.Hidden)
            Blank()
            TextButton({
              label: this.nextLabel(),
              eid: 'transfer_next',
              onTap: () => { this.next(); },
            })
              .visibility(this.items.length > 1 ? Visibility.Visible : Visibility.Hidden)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ left: Space.l, right: Space.l, bottom: Space.l })
        }
        .width('100%')
        .height('100%')

        if (this.errorShown) {
          Snackbar({
            message: $r('app.string.unable_to_copy_uri_to_clipboard'),
            eid: 'transfer_error',
            messageId: 'transfer_error_message',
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
    .id('page_TransferEntries')
  }
}
