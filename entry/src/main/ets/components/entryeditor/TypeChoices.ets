// The OTP types the entry editor offers, as the body of its bottom sheet: one option each, the
// current one marked, and the page told which was picked.
import { ChoiceRow } from '../../kit/Kit';

@ComponentV2
export struct TypeChoices {
  @Param selected: string = 'totp';
  @Event onPick: (type: string) => void = (type: string) => {
  };

  build() {
    Column() {
      ChoiceRow({
        title: $r('app.string.type_totp'),
        selected: this.selected === 'totp',
        eid: 'type_totp',
        onTap: () => { this.onPick('totp'); },
      })
      ChoiceRow({
        title: $r('app.string.type_hotp'),
        selected: this.selected === 'hotp',
        eid: 'type_hotp',
        onTap: () => { this.onPick('hotp'); },
      })
      ChoiceRow({
        title: $r('app.string.type_steam'),
        selected: this.selected === 'steam',
        eid: 'type_steam',
        onTap: () => { this.onPick('steam'); },
      })
    }
    .width('100%')
  }
}
