// The hash functions the entry editor offers, as the body of its bottom sheet: one option each,
// the current one marked, and the page told which was picked.
import { ChoiceRow } from '../../kit/Kit';

@ComponentV2
export struct AlgoChoices {
  @Param selected: string = 'SHA1';
  @Event onPick: (algo: string) => void = (algo: string) => {
  };

  build() {
    Column() {
      ChoiceRow({
        title: $r('app.string.algorithm_sha1'),
        selected: this.selected === 'SHA1',
        eid: 'algo_sha1',
        onTap: () => { this.onPick('SHA1'); },
      })
      ChoiceRow({
        title: $r('app.string.algorithm_sha256'),
        selected: this.selected === 'SHA256',
        eid: 'algo_sha256',
        onTap: () => { this.onPick('SHA256'); },
      })
      ChoiceRow({
        title: $r('app.string.algorithm_sha512'),
        selected: this.selected === 'SHA512',
        eid: 'algo_sha512',
        onTap: () => { this.onPick('SHA512'); },
      })
      ChoiceRow({
        title: $r('app.string.algorithm_md5'),
        selected: this.selected === 'MD5',
        eid: 'algo_md5',
        onTap: () => { this.onPick('MD5'); },
      })
    }
    .width('100%')
  }
}
