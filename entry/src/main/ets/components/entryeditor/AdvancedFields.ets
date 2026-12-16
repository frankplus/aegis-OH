// The Advanced section of the entry editor: the type and algorithm pickers (each opens the page's
// bottom sheet) and the period-or-counter and digits fields. It holds no state of its own; the page
// owns the entry's values and is told of every change.
import { AppColors, Radius, Space } from '../../theme/Theme';
import { ListRow, TextField } from '../../kit/Kit';

@ComponentV2
export struct AdvancedFields {
  @Param type: string = 'totp';
  @Param algo: string = 'SHA1';
  @Param digits: string = '6';
  @Param period: string = '30';
  @Param counter: string = '0';
  /** The entry's usage count and whether it is shown at all (the original hides it for a new entry). */
  @Param usageCount: string = '0';
  @Param showUsage: boolean = false;
  @Event onOpenType: () => void = () => {
  };
  @Event onOpenAlgo: () => void = () => {
  };
  @Event onDigits: (value: string) => void = (value: string) => {
  };
  @Event onPeriod: (value: string) => void = (value: string) => {
  };
  @Event onCounter: (value: string) => void = (value: string) => {
  };

  private typeLabel(): ResourceStr {
    if (this.type === 'hotp') {
      return $r('app.string.type_hotp');
    }
    if (this.type === 'steam') {
      return $r('app.string.type_steam');
    }
    return $r('app.string.type_totp');
  }

  private algoLabel(): ResourceStr {
    if (this.algo === 'SHA256') {
      return $r('app.string.algorithm_sha256');
    }
    if (this.algo === 'SHA512') {
      return $r('app.string.algorithm_sha512');
    }
    if (this.algo === 'MD5') {
      return $r('app.string.algorithm_md5');
    }
    return $r('app.string.algorithm_sha1');
  }

  build() {
    Column({ space: Space.l }) {
      Column() {
        ListRow({
          title: $r('app.string.type'),
          value: this.typeLabel(),
          chevron: true,
          eid: 'entry_type',
          onTap: () => { this.onOpenType(); },
        })
        Divider()
          .color(AppColors.divider)
          .margin({ left: Space.l })
        ListRow({
          title: $r('app.string.algorithm_hint'),
          value: this.algoLabel(),
          chevron: true,
          eid: 'entry_algo',
          onTap: () => { this.onOpenAlgo(); },
        })
      }
      .width('100%')
      .backgroundColor(AppColors.surface)
      .borderRadius(Radius.l)

      // HOTP counts uses; every other type rolls over on a period.
      Row({ space: Space.m }) {
        Column() {
          if (this.type === 'hotp') {
            TextField({
              label: $r('app.string.counter'),
              text: this.counter,
              inputType: InputType.Number,
              eid: 'entry_counter',
              onChange: (value: string) => { this.onCounter(value); },
            })
          } else {
            TextField({
              label: $r('app.string.period_hint'),
              text: this.period,
              inputType: InputType.Number,
              eid: 'entry_period',
              onChange: (value: string) => { this.onPeriod(value); },
            })
          }
        }
        .layoutWeight(1)

        Column() {
          TextField({
            label: $r('app.string.digits'),
            text: this.digits,
            inputType: InputType.Number,
            eid: 'entry_digits',
            onChange: (value: string) => { this.onDigits(value); },
          })
        }
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      // The original's "Usage count" field, read-only: what the entry's usage is, and what the overflow's
      // "Reset usage count" sets back to zero. The kit's field cannot be shown disabled, so it is a row.
      if (this.showUsage) {
        Column() {
          ListRow({
            title: $r('app.string.usage_count'),
            value: this.usageCount,
            valueId: 'entry_usage_count',
            eid: 'entry_usage_row',
          })
        }
        .width('100%')
        .backgroundColor(AppColors.surface)
        .borderRadius(Radius.l)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
