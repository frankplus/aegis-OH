// The intro's slide indicator (the original's SlideIndicator, between the two arrows): one dot per slide,
// the current one in the primary text colour. The original's wizard has four slides (welcome, how the
// vault is protected, the password, done); the port finishes on the entry list from the password step, so
// the fourth dot stays quiet. It takes the width between the two arrows and centres its dots in it.
import { AppColors, Radius, Space } from '../../theme/Theme';

@ComponentV2
export struct StepIndicator {
  /** The wizard's current step: 0 welcome, 1 how the vault is protected, 2 the password. */
  @Param current: number = 0;

  @Builder
  dot(index: number) {
    Column()
      .width(Space.s)
      .height(Space.s)
      .borderRadius(Radius.s)
      .backgroundColor(index === this.current ? AppColors.textPrimary : AppColors.divider)
      .margin({ left: Space.xs, right: Space.xs })
  }

  build() {
    Row() {
      this.dot(0)
      this.dot(1)
      this.dot(2)
      this.dot(3)
    }
    .height(Space.s + 2 * Space.xs)
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
  }
}
