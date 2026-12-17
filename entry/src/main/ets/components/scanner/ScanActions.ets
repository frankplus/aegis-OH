// The two ways this platform's scanner reads a code: the system's camera takes a picture, or the user
// picks one. The original's ScannerActivity fills its screen with a live camera preview and analyses
// its frames; the platform's camera is its own app and hands the app a finished picture instead, so the
// screen says what to do where the preview would be, with the camera it opens as its picture, and the
// two buttons below it are the original's flow (scan with the camera, or read an image).
import { AppColors, Space, Type } from '../../theme/Theme';
import { Icons, PrimaryButton, SecondaryButton } from '../../kit/Kit';

/** The camera glyph, where the original's preview view fills the screen. */
const PREVIEW_GLYPH: number = 72;

@ComponentV2
export struct ScanActions {
  /** "Scan QR code": open the system's camera and read the picture it takes. */
  @Event onScanCamera: () => void = () => {
  };
  /** "Scan from image": read a picture the user picks. */
  @Event onScanImage: () => void = () => {
  };

  build() {
    Column({ space: Space.m }) {
      SymbolGlyph(Icons.camera)
        .fontSize(PREVIEW_GLYPH)
        .fontColor([AppColors.iconSecondary])
        .margin({ top: Space.xxl, bottom: Space.s })
      Text($r('app.string.scanner_hint'))
        .id('scanner_hint')
        .fontSize(Type.body)
        .fontColor(AppColors.textSecondary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .constraintSize({ minHeight: 24 })
      PrimaryButton({
        label: $r('app.string.scan'),
        eid: 'scanner_camera',
        onTap: () => { this.onScanCamera(); },
      })
        .margin({ top: Space.xl })
      SecondaryButton({
        label: $r('app.string.scan_image'),
        eid: 'scanner_image',
        onTap: () => { this.onScanImage(); },
      })
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .padding({ left: Space.xl, right: Space.xl, top: Space.l, bottom: Space.xl })
  }
}
