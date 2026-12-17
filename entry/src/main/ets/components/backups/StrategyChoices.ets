// The backup strategy dialog's content, the original's Dialogs.showBackupsVersioningStrategy: the two
// strategies, and, for the single backup, its warning and the risk the user has to accept for it.
import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { ChoiceRow } from '../../kit/Kit';
import { BackupStrategy } from '../../model/Prefs';

@ComponentV2
export struct StrategyChoices {
  @Param strategy: number = BackupStrategy.MULTIPLE_BACKUPS;
  @Param accept: boolean = false;
  @Event onChoose: (strategy: number) => void = (strategy: number) => {
  };
  @Event onAccept: (accept: boolean) => void = (accept: boolean) => {
  };

  build() {
    Column({ space: Space.s }) {
      ChoiceRow({
        title: $r('app.string.pref_backups_versioning_strategy_keep_x_versions'),
        selected: this.strategy === BackupStrategy.MULTIPLE_BACKUPS,
        eid: 'strategy_versions',
        onTap: () => { this.onChoose(BackupStrategy.MULTIPLE_BACKUPS); },
      })
      ChoiceRow({
        title: $r('app.string.pref_backups_versioning_strategy_single_backup'),
        selected: this.strategy === BackupStrategy.SINGLE_BACKUP,
        eid: 'strategy_single',
        onTap: () => { this.onChoose(BackupStrategy.SINGLE_BACKUP); },
      })
      if (this.strategy === BackupStrategy.SINGLE_BACKUP) {
        Text($r('app.string.pref_backups_versioning_strategy_single_backup_warning'))
          .id('strategy_warning')
          .fontSize(Type.secondary)
          .fontColor(AppColors.danger)
          .width('100%')
        Row() {
          Text($r('app.string.understand_risk_accept'))
            .fontSize(Type.body)
            .fontColor(AppColors.textPrimary)
            .layoutWeight(1)
          Checkbox({ name: 'strategy_accept', group: 'strategy' })
            .id('strategy_accept')
            .select(this.accept)
            .selectedColor(AppColors.brand)
            .onChange((value: boolean) => {
              this.onAccept(value);
            })
        }
        .width('100%')
        .constraintSize({ minHeight: Size.row })
        .onClick(() => {
          this.onAccept(!this.accept);
        })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }
}
