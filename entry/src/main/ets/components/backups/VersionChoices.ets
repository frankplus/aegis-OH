// The options of the backup version picker, the original's Dialogs.showBackupVersionsPickerDialog: how many
// backups of the folder to keep, or an infinite number of them. The chosen one carries the kit's check mark.
import { Space } from '../../theme/Theme';
import { ChoiceRow } from '../../kit/Kit';
import { Prefs } from '../../model/Prefs';

@ComponentV2
export struct VersionChoices {
  /** The number of versions the screen holds; -1 (Prefs.BACKUPS_VERSIONS_INFINITE) is the last option. */
  @Param selected: number = 5;
  @Event onPick: (count: number) => void = (count: number) => {
  };

  build() {
    Column({ space: Space.xs }) {
      ChoiceRow({
        title: String(1),
        selected: this.selected === 1,
        eid: 'versions_1',
        onTap: () => { this.onPick(1); },
      })
      ChoiceRow({
        title: String(3),
        selected: this.selected === 3,
        eid: 'versions_3',
        onTap: () => { this.onPick(3); },
      })
      ChoiceRow({
        title: String(5),
        selected: this.selected === 5,
        eid: 'versions_5',
        onTap: () => { this.onPick(5); },
      })
      ChoiceRow({
        title: String(10),
        selected: this.selected === 10,
        eid: 'versions_10',
        onTap: () => { this.onPick(10); },
      })
      ChoiceRow({
        title: String(25),
        selected: this.selected === 25,
        eid: 'versions_25',
        onTap: () => { this.onPick(25); },
      })
      ChoiceRow({
        title: $r('app.string.pref_backups_versions_infinite'),
        selected: this.selected === Prefs.BACKUPS_VERSIONS_INFINITE,
        eid: 'versions_infinite',
        onTap: () => { this.onPick(Prefs.BACKUPS_VERSIONS_INFINITE); },
      })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }
}
