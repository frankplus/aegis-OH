// Screen "Scanner": read an otpauth QR code and turn it into an account, with the camera or from an
// image the user picks.
//
// The original (com.beemdevelopment.aegis.ui.ScannerActivity) binds a live camera preview and analyses
// its frames, and hands the accounts it read back to the entry list, which opens the editor for a single
// account and adds several at once. The platform's camera is a system picker with no frames for an app,
// so the screen offers the original's two paths as buttons and reads the picture itself
// (model/qr/QrImage); the app declares no camera permission, because the system's camera asks for none.
//
// Keep the root id 'page_Scanner', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. The overlay parts (the error
// alert, the Snackbar) go last in the Stack.
import { common } from '@kit.AbilityKit';
import { camera, cameraPicker } from '@kit.CameraKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors } from '../theme/Theme';
import { AppBar, ConfirmDialog, Snackbar } from '../kit/Kit';
import { ScanActions } from '../components/scanner/ScanActions';
import { VaultStore } from '../model/VaultStore';
import { VaultEntryData } from '../model/VaultEntry';
import { parseQrText } from '../model/Otpauth';
import { EntryDraft } from '../model/EntryDraft';
import { decodeQrFromImageUri } from '../model/qr/QrImage';
import { pickImageToRead } from '../model/Pickers';

const DOMAIN = 0x0000;
const TAG = 'Scanner';
/** What a picture with no QR code in it is reported as (the original's decode failure). */
const NO_QR_MESSAGE = 'No QR code was found in the image';
/** The picker's result code for a picture that was taken. */
const PICKER_OK: number = 0;
/** How long the count of the accounts a code added stays on the screen before the list comes back. */
const ADDED_MILLIS: number = 2000;

@ComponentV2
export struct ScannerPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** The original's error alert: what could not be read, and why. */
  @Local errorShown: boolean = false;
  @Local errorTitle: string = '';
  @Local errorMessage: string = '';
  /** The count of the accounts a batch QR code added, on its way back to the list. */
  @Local addedShown: boolean = false;
  @Local addedMessage: string = '';
  private addedTimer: number = -1;

  aboutToAppear(): void {
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
  }

  aboutToDisappear(): void {
    if (this.addedTimer >= 0) {
      clearTimeout(this.addedTimer);
      this.addedTimer = -1;
    }
  }

  /** "Scan QR code": the system's camera takes the picture, the app reads the code out of it. */
  private async scanWithCamera(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.Context;
    const profile: cameraPicker.PickerProfile = {
      cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK,
    };
    let uri = '';
    try {
      const result = await cameraPicker.pick(context, [cameraPicker.PickerMediaType.PHOTO], profile);
      if (result.resultCode !== PICKER_OK || result.resultUri.length === 0) {
        // The user left the camera without taking a picture: the screen stays as it is.
        return;
      }
      uri = result.resultUri;
    } catch (e) {
      // The picker rejects for a cancel as well; either way nothing was taken.
      hilog.warn(DOMAIN, TAG, 'the camera returned nothing: %{public}s', JSON.stringify(e));
      return;
    }
    await this.readPicture(uri);
  }

  /** "Scan from image": the code is in a picture the user picks. */
  private async scanFromImage(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.Context;
    const uri = await pickImageToRead(context);
    if (uri.length === 0) {
      return;
    }
    await this.readPicture(uri);
  }

  /** Read the QR code in the picture at `uri`, and do what it holds. */
  private async readPicture(uri: string): Promise<void> {
    const fileName = fileNameOf(uri);
    let text: string | null = null;
    try {
      text = await decodeQrFromImageUri(uri);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reading the picture failed: %{public}s', JSON.stringify(e));
    }
    if (text === null) {
      this.reportError(fileName, NO_QR_MESSAGE);
      return;
    }
    try {
      const scanned = parseQrText(text);
      if (scanned.length === 1) {
        // One account: the user checks it in the editor before it enters the vault, and the scanner is
        // done (the original finishes it and opens the editor from the list).
        EntryDraft.put(scanned[0]);
        this.pathStack.replacePathByName('EntryEditor', '');
        return;
      }
      this.addEntries(scanned);
    } catch (e) {
      this.reportError(fileName, (e as Error).message);
    }
  }

  /** Several accounts in one code: they go into the vault at once, and the count is shown on the way back. */
  private addEntries(scanned: VaultEntryData[]): void {
    VaultStore.getInstance().importEntries(scanned, []);
    const context = this.getUIContext().getHostContext() as common.Context;
    this.addedMessage = context.resourceManager.getIntPluralStringByNameSync('added_new_entries',
      scanned.length, scanned.length);
    this.addedShown = true;
    if (this.addedTimer >= 0) {
      clearTimeout(this.addedTimer);
    }
    this.addedTimer = setTimeout(() => {
      this.addedTimer = -1;
      this.pathStack.pop();
    }, ADDED_MILLIS);
  }

  /** The original's error alert: the picture it could not read, and what went wrong; nothing is added. */
  private reportError(fileName: string, message: string): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    this.errorTitle = context.resourceManager.getStringByNameSync('unable_to_read_qrcode_file', fileName);
    this.errorMessage = message;
    this.errorShown = true;
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          AppBar({
            title: $r('app.string.title_activity_scan_qr'),
            onBack: () => { this.pathStack.pop(); },
          })
          ScanActions({
            onScanCamera: () => { this.scanWithCamera(); },
            onScanImage: () => { this.scanFromImage(); },
          })
        }
        .width('100%')
        .height('100%')

        if (this.addedShown) {
          Snackbar({
            message: this.addedMessage,
            eid: 'scanner_added',
            messageId: 'scanner_added_message',
            lifted: false,
          })
        }

        ConfirmDialog({
          shown: this.errorShown,
          title: this.errorTitle,
          message: this.errorMessage,
          confirmLabel: $r('app.string.kit_ok'),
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
    .id('page_Scanner')
  }
}

/** The name of the picture a picked URI points at, as the original's error message shows it. */
function fileNameOf(uri: string): string {
  const slash = uri.lastIndexOf('/');
  return slash >= 0 ? uri.substring(slash + 1) : uri;
}
