// A round, tinted navigation button for the intro wizard's bottom bar: the previous and next arrows of
// the original's IntroActivity (two 65 dp tonal circles at the bottom corners). The kit's IconButton is
// a 40 vp transparent icon button; this is the tinted circle the wizard shows on every step.
import { AppColors, Size } from '../../theme/Theme';

@ComponentV2
export struct IntroNavButton {
  /** The arrow: Icons.back (the previous step) or Icons.forward (the next one). */
  @Param @Require symbol: Resource;
  /** What a screen reader says; always give it. */
  @Param label: ResourceStr = '';
  @Param eid: string = '';
  /** The previous button is on the welcome step only when `shown` (the original keeps its place, invisible). */
  @Param shown: boolean = true;
  @Event onTap: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Circle }) {
      SymbolGlyph(this.symbol)
        .fontSize(Size.icon)
        .fontColor([AppColors.brand])
    }
    .id(this.eid)
    .width(Size.row)
    .height(Size.row)
    .backgroundColor(AppColors.brandSoft)
    .visibility(this.shown ? Visibility.Visible : Visibility.Hidden)
    .accessibilityText(this.label as string)
    .onClick(() => {
      this.onTap();
    })
  }
}
