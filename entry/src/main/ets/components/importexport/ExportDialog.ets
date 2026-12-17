// The original's export dialog (dialog_export.xml): the format dropdown, the "Encrypt the vault" switch,
// the plain-export warning and the risk checkbox, and OK/Cancel. OK is the page's own button so that its
// enabled state follows the form as it changes (the kit's dialog buttons take their state once, when the
// dialog opens). The page owns the file that comes out; this only decides what it is.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { ContentDialog, Icons, TextButton } from '../../kit/Kit';

/** The original's export formats, in its dropdown's order. The web page needs a QR encoder (slice 3). */
export const FORMAT_AEGIS: number = 0;
export const FORMAT_GOOGLE_AUTH: number = 1;

@ComponentV2
export struct ExportDialog {
  @Param @Require shown: boolean;
  /** The user confirmed: the format and whether the export is encrypted. */
  @Event onExport: (format: number, encrypt: boolean) => void = (format: number, encrypt: boolean) => {
  };
  @Event onClose: () => void = () => {
  };
  @Local format: number = FORMAT_AEGIS;
  @Local encrypt: boolean = true;
  @Local accept: boolean = false;
  @Local formatMenuShown: boolean = false;

  /** The original's state validator: encrypted, or the risk accepted. */
  private canExport(): boolean {
    return this.encrypt || this.accept;
  }

  private formatLabel(): ResourceStr {
    return this.format === FORMAT_AEGIS
      ? $r('app.string.export_format_aegis') : $r('app.string.export_format_google_auth_uri');
  }

  /** The dialog opens on the original's defaults: the Aegis format, encrypted, nothing accepted yet. */
  reset(): void {
    this.format = FORMAT_AEGIS;
    this.encrypt = true;
    this.accept = false;
    this.formatMenuShown = false;
  }

  @Builder
  formatMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.export_format_aegis') })
        .id('format_aegis')
        .onClick(() => {
          this.formatMenuShown = false;
          this.format = FORMAT_AEGIS;
          this.encrypt = true;
          this.accept = false;
        })
      MenuItem({ content: $r('app.string.export_format_google_auth_uri') })
        .id('format_google_auth')
        .onClick(() => {
          this.formatMenuShown = false;
          this.format = FORMAT_GOOGLE_AUTH;
          this.encrypt = false;
          this.accept = false;
        })
    }
  }

  @Builder
  buttons() {
    Row() {
      Column() {
        TextButton({
          label: $r('app.string.kit_cancel'),
          eid: 'export_cancel',
          onTap: () => { this.onClose(); },
        })
      }
      .layoutWeight(1)
      Divider()
        .vertical(true)
        .height(Space.xl)
        .color(AppColors.divider)
      Column() {
        TextButton({
          label: $r('app.string.kit_ok'),
          eid: 'export_ok',
          isEnabled: this.canExport(),
          onTap: () => {
            if (!this.canExport()) {
              return;
            }
            this.onExport(this.format, this.encrypt);
          },
        })
      }
      .layoutWeight(1)
    }
    .width('100%')
  }

  @Builder
  content() {
    Column({ space: Space.m }) {
      Text($r('app.string.export_help'))
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
      Row() {
        Text($r('app.string.export_format_hint'))
          .fontSize(Type.caption)
          .fontColor(AppColors.textSecondary)
          .layoutWeight(1)
        Text(this.formatLabel())
          .id('export_format')
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
        SymbolGlyph(Icons.chevronRight)
          .fontSize(Size.icon - 4)
          .fontColor([AppColors.iconSecondary])
      }
      .width('100%')
      .constraintSize({ minHeight: Size.row })
      .onClick(() => {
        this.formatMenuShown = true;
      })
      .bindMenu(this.formatMenuShown, this.formatMenu, { onDisappear: () => { this.formatMenuShown = false; } })

      // The original disables the encryption switch for the formats that are not Aegis, so it is only
      // drawn for that one, and an unencrypted export is the only one that needs the warning.
      if (this.format === FORMAT_AEGIS) {
        Row() {
          Text($r('app.string.export_encrypted'))
            .fontSize(Type.body)
            .fontColor(AppColors.textPrimary)
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.encrypt })
            .id('export_encrypt')
            .size({ width: Size.switchWidth, height: Size.switchHeight })
            .selectedColor(AppColors.brand)
            .onChange((isOn: boolean) => {
              if (isOn !== this.encrypt) {
                this.encrypt = isOn;
                if (isOn) {
                  this.accept = false;
                }
              }
            })
        }
        .width('100%')
        .constraintSize({ minHeight: Size.row })
        .onClick(() => {
          this.encrypt = !this.encrypt;
          if (this.encrypt) {
            this.accept = false;
          }
        })
      }
      if (!this.encrypt) {
        Text($r('app.string.export_warning_unencrypted'))
          .id('export_warning')
          .fontSize(Type.secondary)
          .fontColor(AppColors.danger)
          .width('100%')
        Row() {
          Text($r('app.string.understand_risk_accept'))
            .fontSize(Type.body)
            .fontColor(AppColors.textPrimary)
            .layoutWeight(1)
          Checkbox({ name: 'export_accept', group: 'export' })
            .id('export_accept')
            .select(this.accept)
            .selectedColor(AppColors.brand)
            .onChange((value: boolean) => {
              this.accept = value;
            })
        }
        .width('100%')
        .constraintSize({ minHeight: Size.row })
        .onClick(() => {
          this.accept = !this.accept;
        })
      }
      Divider().color(AppColors.divider)
      this.buttons()
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  build() {
    Column() {
      if (this.shown) {
        ContentDialog({
          shown: this.shown,
          title: $r('app.string.export_action_summary'),
          confirmLabel: '',
          showCancel: false,
          eid: 'export_dialog',
          onClose: () => { this.onClose(); },
          content: () => { this.content(); },
        })
      }
    }
    .width(0)
    .height(0)
  }
}
