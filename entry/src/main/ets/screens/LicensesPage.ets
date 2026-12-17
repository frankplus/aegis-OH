// Screen "Licenses": "Third-party licenses". The open-source libraries Aegis uses, read from the bundled
// `licenses.json` through the data layer (model/AboutInfo). The original (LicensesActivity) is a stock
// aboutlibraries screen with its search enabled; the rows list each library, and the search filters them.
// Keep the root id 'page_Licenses', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, EmptyState, IconButton, Icons } from '../kit/Kit';
import { LicenseEntry, readLicenses } from '../model/AboutInfo';
import { LicenseRow } from '../components/licenses/LicenseRow';

@ComponentV2
export struct LicensesPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** Every library of `licenses.json`, in the file's order. */
  @Local libraries: LicenseEntry[] = [];
  /** The libraries the search lets through; the whole list while there is no query. */
  @Local matches: LicenseEntry[] = [];
  @Local searchShown: boolean = false;
  @Local query: string = '';

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    this.libraries = readLicenses(context);
    this.matches = this.libraries;
  }

  /** The libraries matching the search box: the original searches the library names, and the version and
   *  the licence are part of what a row shows, so they match too. */
  private applyFilter(): void {
    const q = this.query.trim().toLowerCase();
    if (q.length === 0) {
      this.matches = this.libraries;
      return;
    }
    this.matches = this.libraries.filter((entry: LicenseEntry) =>
      entry.name.toLowerCase().includes(q)
      || entry.version.toLowerCase().includes(q)
      || entry.license.toLowerCase().includes(q));
  }

  @Builder
  barActions() {
    IconButton({
      symbol: Icons.search,
      label: $r('app.string.search'),
      eid: 'licenses_search_button',
      onTap: () => {
        this.searchShown = !this.searchShown;
        if (!this.searchShown) {
          this.query = '';
          this.applyFilter();
        }
      },
    })
  }

  /** The search field of the original's aboutlibraries bar. */
  @Builder
  searchBar() {
    Row({ space: Space.s }) {
      SymbolGlyph(Icons.search).fontSize(Size.icon).fontColor([AppColors.iconSecondary])
      TextInput({ text: this.query, placeholder: $r('app.string.search') })
        .id('licenses_search_input')
        .placeholderColor(AppColors.textTertiary)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .backgroundColor(Color.Transparent)
        .layoutWeight(1)
        .onChange((value: string) => {
          this.query = value;
          this.applyFilter();
        })
    }
    .width('100%')
    .height(Size.button)
    .padding({ left: Space.m, right: Space.m })
    .backgroundColor(AppColors.field)
    .borderRadius(Radius.m)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_Licenses'),
            onBack: () => { this.pathStack.pop(); },
            actions: () => { this.barActions(); },
          })
          if (this.searchShown) {
            Column() {
              this.searchBar()
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.s })
          }
          if (this.matches.length === 0) {
            EmptyState({
              eid: 'licenses_empty',
              title: $r('app.string.third_party_licenses'),
              message: $r('app.string.third_party_licenses_description'),
            })
          } else {
            List({ space: Space.s }) {
              Repeat<LicenseEntry>(this.matches)
                .each((ri: RepeatItem<LicenseEntry>) => {
                  ListItem() {
                    LicenseRow({
                      name: ri.item.name,
                      version: ri.item.version,
                      license: ri.item.license,
                      eid: `licenses_row_${ri.index}`,
                      nameId: `licenses_name_${ri.index}`,
                    })
                  }
                })
                .key((item: LicenseEntry) => `${item.name}_${item.version}_${item.license}`)
            }
            .id('licenses_list')
            .width('100%')
            .layoutWeight(1)
            .padding({ left: Space.l, right: Space.l, bottom: Space.l })
            .scrollBar(BarState.Off)
          }
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Licenses')
  }
}
