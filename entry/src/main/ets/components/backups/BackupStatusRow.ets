// The read-only line about the last built-in backup, the original's pref_status_backup_builtin: it has no
// title and nothing to tap, only what the last backup did.
import { AppColors, Space, Type } from '../../theme/Theme';

@ComponentV2
export struct BackupStatusRow {
  @Param text: ResourceStr = '';

  build() {
    Row() {
      Text(this.text)
        .id('backups_status')
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
        .constraintSize({ minHeight: 24 })
    }
    .width('100%')
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
  }
}
