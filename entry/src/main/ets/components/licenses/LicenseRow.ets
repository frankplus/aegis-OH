// One third-party library of the Licenses list: the library's name, with its version and licence under
// it, as the original's aboutlibraries list shows them. The row is read-only (the original's list rows
// lead to a licence detail this port has no data for), so it is not a tap target.
import { AppColors, Radius, Space, Type } from '../../theme/Theme';

@ComponentV2
export struct LicenseRow {
  /** The library's name (the original's `aboutLibraries` item title). */
  @Param name: string = '';
  @Param version: string = '';
  @Param license: string = '';
  /** The row's id (`licenses_row_<i>`). */
  @Param eid: string = '';
  /** The library name's id (`licenses_name_<i>`). */
  @Param nameId: string = '';

  /** The second line: the version and the licence, with a separator when both are there. */
  private detail(): string {
    if (this.version.length === 0) {
      return this.license;
    }
    if (this.license.length === 0) {
      return this.version;
    }
    return `${this.version} \u00B7 ${this.license}`;
  }

  build() {
    Column({ space: Space.xs }) {
      Text(this.name)
        .id(this.nameId)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
      Text(this.detail())
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .id(this.eid)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.m)
  }
}
