// One event of the audit log: the original's `card_audit_log.xml` — the icon of the event kind in a rounded box on
// the left, then the event's title, what it means, the account it was about (when there is one) and when it
// happened. The card is read-only (the original makes it clickable but gives it no action).
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

/** The original's `iv_icon_view` is 45dp square. */
const ICON_BOX: number = 45;

/** One event, as the page resolves it for the row: its kind's texts, icon and colour, and its referenced entry. */
export class AuditLogItem {
  /** Identifies the row in the list; it holds every value the row shows, so a kept row cannot show an old one. */
  key: string = '';
  symbol: Resource = Icons.history;
  title: ResourceStr = '';
  description: ResourceStr = '';
  /** "Issuer (Account name)" of the entry the event refers to; empty unless `showReference`. */
  reference: string = '';
  /** The event names an entry (the original's non-null reference): the row shows a reference line. */
  showReference: boolean = false;
  /** The named entry is no longer in the vault: the row says so in its place. */
  referenceDeleted: boolean = false;
  timestamp: string = '';
  /** A failed unlock: the original tints its card with the error container. */
  error: boolean = false;
}

@ComponentV2
export struct AuditLogRow {
  @Param index: number = 0;
  @Param symbol: Resource = Icons.history;
  @Param title: ResourceStr = '';
  @Param description: ResourceStr = '';
  @Param reference: string = '';
  @Param showReference: boolean = false;
  @Param referenceDeleted: boolean = false;
  @Param timestamp: string = '';
  @Param error: boolean = false;

  build() {
    Row({ space: Space.m }) {
      Row() {
        SymbolGlyph(this.symbol)
          .fontSize(Size.icon)
          .fontColor([this.error ? AppColors.danger : AppColors.brand])
      }
      .width(ICON_BOX)
      .height(ICON_BOX)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.error ? $r('app.color.warning_soft') : AppColors.brandSoft)
      .borderRadius(Radius.m)

      Column({ space: Space.xs }) {
        Text(this.title)
          .id(`audit_title_${this.index}`)
          .fontSize(Type.body)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
        Text(this.description)
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
        if (this.showReference) {
          Text(this.referenceDeleted ? $r('app.string.audit_log_entry_deleted') : this.reference)
            .fontSize(Type.secondary)
            .fontColor(AppColors.textSecondary)
            .fontStyle(FontStyle.Italic)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .constraintSize({ minHeight: 24 })
        }
        Text(this.timestamp)
          .fontSize(Type.caption)
          .fontColor(AppColors.textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .id(`audit_row_${this.index}`)
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .backgroundColor(this.error ? $r('app.color.warning_soft') : AppColors.surface)
    .borderRadius(Radius.l)
  }
}
