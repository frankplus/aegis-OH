// A password field for the intro's setup step: the kit's TextField look (a filled box with a placeholder)
// with its text hidden, and revealed while the "Show password" row is on. The kit's TextField takes an
// input type but not the password-visible mode, so the wizard keeps this one for its two fields.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';

@ComponentV2
export struct PasswordField {
  @Param text: string = '';
  @Param placeholder: ResourceStr = '';
  @Param eid: string = '';
  /** true while the user asked to see what they are typing. */
  @Param revealed: boolean = false;
  /** Replaces nothing; shown in the danger colour under the field when what the user typed is wrong. */
  @Param error: ResourceStr = '';
  @Event onChange: (value: string) => void = (value: string) => {
  };

  build() {
    Column({ space: Space.xs }) {
      TextInput({ text: this.text, placeholder: this.placeholder })
        .id(this.eid)
        .type(InputType.Password)
        .showPassword(this.revealed)
        .showPasswordIcon(false)
        .height(Size.button)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .placeholderColor(AppColors.textTertiary)
        .backgroundColor(AppColors.field)
        .borderRadius(Radius.m)
        .onChange((value: string) => {
          // Only what the user types is passed on, as the kit's TextField does: the text the screen set
          // comes back through onChange too, and the screen keeps text in step with what it gives.
          if (value !== this.text) {
            this.onChange(value);
          }
        })
      if (this.error !== '') {
        Text(this.error)
          .fontSize(Type.caption)
          .fontColor(AppColors.danger)
          .width('100%')
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }
}
