// One field of the editor's form with the leading symbol the original draws beside it: the person at Name,
// the group at Group, the note lines at Note, the key at Secret (the Issuer has none). The original puts the
// symbol outside its outlined box; the kit's field keeps its label above the box, so the symbol sits beside
// the box, aligned with it.
import { AppColors, Size, Space } from '../../theme/Theme';
import { TextField } from '../../kit/Kit';

@ComponentV2
export struct IconField {
  /** The symbol at the field's start. */
  @Param icon: Resource = $r('sys.symbol.person');
  @Param label: ResourceStr = '';
  @Param text: string = '';
  @Param eid: string = '';
  @Param inputType: InputType = InputType.Normal;
  /** What is wrong with what the user typed; empty while it is fine. */
  @Param error: ResourceStr = '';
  @Param errorId: string = '';
  @Event onChange: (value: string) => void = (value: string) => {
  };

  build() {
    Row({ space: Space.s }) {
      SymbolGlyph(this.icon)
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
        // The label above the box is shorter than the box; this keeps the symbol level with the box.
        .margin({ bottom: Space.s })
      TextField({
        label: this.label,
        text: this.text,
        inputType: this.inputType,
        error: this.error,
        errorId: this.errorId,
        eid: this.eid,
        onChange: (value: string) => {
          this.onChange(value);
        },
      })
      .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Bottom)
  }
}
