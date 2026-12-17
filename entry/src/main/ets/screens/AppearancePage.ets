// Screen "Appearance": the app's look, the original's com.beemdevelopment.aegis.ui.PreferencesActivity with its
// AppearancePreferencesFragment. Its two sections are the original's: "App" (theme, dynamic colors, language) and
// "Entries" (view mode, icons, next code, expiration state, code digit grouping, account name position, the
// shared-issuer switch, Edit groups and Reset usage count). Dynamic colors is left out on purpose: this platform
// has no wallpaper-derived palette, so the switch would change nothing (the spec's scope marks it out).
// Keep the root id 'page_Appearance', the pathStack consumer and this frame (Stack > Column > AppBar, then the
// content): the factory's walker and the navigation host rely on them. The kit's overlay parts (the dialogs, in
// components/appearance/AppearanceDialogs) go last in the Stack.
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Space } from '../theme/Theme';
import { AppBar, SectionHeader, ToggleRow } from '../kit/Kit';
import { AppearanceValueRow } from '../components/appearance/AppearanceValueRow';
import { AppearanceDialogs } from '../components/appearance/AppearanceDialogs';
import {
  ACCOUNT_NAME_BELOW, ACCOUNT_NAME_END, ACCOUNT_NAME_HIDDEN, CODE_GROUPING_NAMES, Prefs,
  THEME_AMOLED, THEME_DARK, THEME_LIGHT, THEME_SYSTEM, THEME_SYSTEM_AMOLED,
  VIEW_COMPACT, VIEW_NORMAL, VIEW_SMALL, VIEW_TILES,
} from '../model/Prefs';
import { VaultStore } from '../model/VaultStore';

const DOMAIN = 0x0000;
const TAG = 'Appearance';

/** `pref_lang`'s values: the platform's own default, or English (the only locale this app ships). */
const LANG_SYSTEM: string = 'system';
const LANG_ENGLISH: string = 'en';

@ComponentV2
export struct AppearancePage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  private store: VaultStore = VaultStore.getInstance();
  private prefs: Prefs = Prefs.getInstance();

  // The stored settings: read on open, written as the user picks (the original applies a change at once).
  @Local theme: number = THEME_SYSTEM;
  @Local lang: string = LANG_SYSTEM;
  @Local viewMode: number = VIEW_NORMAL;
  @Local showIcons: boolean = true;
  @Local showNextCode: boolean = false;
  @Local expirationState: boolean = true;
  @Local codeGrouping: string = CODE_GROUPING_NAMES[3];
  @Local accountNamePosition: number = ACCOUNT_NAME_END;
  @Local sharedIssuer: boolean = false;

  // The dialogs, each shown by its own boolean, last in the page's Stack.
  @Local themeShown: boolean = false;
  @Local langShown: boolean = false;
  @Local viewModeShown: boolean = false;
  @Local groupingShown: boolean = false;
  @Local accountPositionShown: boolean = false;
  @Local resetShown: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    this.store.init(context);
    Prefs.init(context);
    this.reload();
  }

  private reload(): void {
    this.theme = this.prefs.getCurrentTheme();
    this.lang = this.prefs.getLanguage();
    this.viewMode = this.prefs.getCurrentViewMode();
    this.showIcons = this.prefs.isIconVisible();
    this.showNextCode = this.prefs.getShowNextCode();
    this.expirationState = this.prefs.getShowExpirationState();
    this.codeGrouping = this.prefs.getCodeGroupSize();
    this.accountNamePosition = this.prefs.getAccountNamePosition();
    this.sharedIssuer = this.prefs.onlyShowNecessaryAccountNames();
  }

  // ---- theme -----------------------------------------------------------------

  /**
   * The original's Theme, applied to the whole app: Light and Dark are forced, AMOLED is dark, and the two
   * "Set by Battery Saver" entries follow the system. Nothing is applied on open, so the walker's own light
   * and dark passes are not overridden before the user picks.
   */
  private applyTheme(theme: number): void {
    let mode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    if (theme === THEME_LIGHT) {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    } else if (theme === THEME_DARK || theme === THEME_AMOLED) {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      context.getApplicationContext().setColorMode(mode);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'applying the theme failed: %{public}s', JSON.stringify(e));
    }
  }

  private pickTheme(theme: number): void {
    this.prefs.setCurrentTheme(theme);
    this.theme = theme;
    this.themeShown = false;
    this.applyTheme(theme);
  }

  private themeTitle(theme: number): Resource {
    if (theme === THEME_LIGHT) {
      return $r('app.string.light_theme_title');
    }
    if (theme === THEME_DARK) {
      return $r('app.string.dark_theme_title');
    }
    if (theme === THEME_AMOLED) {
      return $r('app.string.amoled_theme_title');
    }
    if (theme === THEME_SYSTEM_AMOLED) {
      return $r('app.string.system_amoled_theme_title');
    }
    return $r('app.string.system_theme_title');
  }

  private themeValue(): ResourceStr {
    return $r('app.string.selected_value', this.themeTitle(this.theme));
  }

  // ---- language --------------------------------------------------------------

  private pickLang(lang: string): void {
    this.prefs.setLanguage(lang);
    this.lang = lang;
    this.langShown = false;
  }

  private langTitle(lang: string): Resource {
    return lang === LANG_ENGLISH ? $r('app.string.lang_english') : $r('app.string.lang_system_default');
  }

  private langValue(): ResourceStr {
    return $r('app.string.selected_value', this.langTitle(this.lang));
  }

  // ---- view mode -------------------------------------------------------------

  private pickViewMode(mode: number): void {
    this.prefs.setCurrentViewMode(mode);
    this.viewMode = mode;
    this.viewModeShown = false;
  }

  private viewModeTitle(mode: number): Resource {
    if (mode === VIEW_COMPACT) {
      return $r('app.string.compact_mode_title');
    }
    if (mode === VIEW_SMALL) {
      return $r('app.string.small_mode_title');
    }
    if (mode === VIEW_TILES) {
      return $r('app.string.tiles_mode_title');
    }
    return $r('app.string.normal_viewmode_title');
  }

  private viewModeValue(): ResourceStr {
    return $r('app.string.selected_value', this.viewModeTitle(this.viewMode));
  }

  // ---- code digit grouping ---------------------------------------------------

  private pickGrouping(name: string): void {
    this.prefs.setCodeGroupSize(name);
    this.codeGrouping = name;
    this.groupingShown = false;
  }

  // ---- account name position -------------------------------------------------

  private pickAccountPosition(position: number): void {
    this.prefs.setAccountNamePosition(position);
    this.accountNamePosition = position;
    this.accountPositionShown = false;
  }

  private accountPositionTitle(position: number): Resource {
    if (position === ACCOUNT_NAME_HIDDEN) {
      return $r('app.string.pref_account_name_position_hidden');
    }
    if (position === ACCOUNT_NAME_BELOW) {
      return $r('app.string.pref_account_name_position_below');
    }
    return $r('app.string.pref_account_name_position_end');
  }

  private accountPositionValue(): ResourceStr {
    return $r('app.string.selected_value', this.accountPositionTitle(this.accountNamePosition));
  }

  // ---- reset usage count -----------------------------------------------------

  private resetUsageCounts(): void {
    const entries = this.store.getEntries();
    for (const entry of entries) {
      this.store.resetUsageCount(entry.uuid);
    }
  }

  // ---- the sections ----------------------------------------------------------

  @Builder
  appSection() {
    SectionHeader({ title: $r('app.string.pref_cat_appearance_app') })
    Column() {
      AppearanceValueRow({
        title: $r('app.string.pref_select_theme_title'),
        summary: this.themeValue(),
        summaryId: 'appearance_dark_mode',
        onTap: () => { this.themeShown = true; },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AppearanceValueRow({
        title: $r('app.string.pref_lang_title'),
        summary: this.langValue(),
        summaryId: 'appearance_lang',
        onTap: () => { this.langShown = true; },
      })
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  @Builder
  entriesSection() {
    SectionHeader({ title: $r('app.string.pref_cat_appearance_entries') })
    Column() {
      AppearanceValueRow({
        title: $r('app.string.pref_view_mode_title'),
        summary: this.viewModeValue(),
        summaryId: 'appearance_view_mode',
        onTap: () => { this.viewModeShown = true; },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_show_icons_title'),
        subtitle: $r('app.string.pref_show_icons_summary'),
        isOn: this.showIcons,
        eid: 'appearance_show_icons',
        onChange: (isOn: boolean) => {
          this.showIcons = isOn;
          this.prefs.setIconVisible(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_show_next_code_title'),
        subtitle: $r('app.string.pref_show_next_code_summary'),
        isOn: this.showNextCode,
        eid: 'appearance_show_next_code',
        onChange: (isOn: boolean) => {
          this.showNextCode = isOn;
          this.prefs.setShowNextCode(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_expiration_state_title'),
        subtitle: $r('app.string.pref_expiration_state_summary'),
        isOn: this.expirationState,
        eid: 'appearance_expiration_state',
        onChange: (isOn: boolean) => {
          this.expirationState = isOn;
          this.prefs.setShowExpirationState(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AppearanceValueRow({
        title: $r('app.string.pref_code_group_size_title'),
        summary: $r('app.string.pref_code_group_size_summary'),
        summaryId: 'appearance_code_grouping',
        onTap: () => { this.groupingShown = true; },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AppearanceValueRow({
        title: $r('app.string.pref_account_name_position_title'),
        summary: this.accountPositionValue(),
        summaryId: 'appearance_account_name_position',
        onTap: () => { this.accountPositionShown = true; },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_shared_issuer_account_name_title'),
        subtitle: $r('app.string.pref_shared_issuer_account_name_summary'),
        isOn: this.sharedIssuer,
        eid: 'appearance_shared_issuer_account_name',
        onChange: (isOn: boolean) => {
          this.sharedIssuer = isOn;
          this.prefs.setOnlyShowNecessaryAccountNames(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AppearanceValueRow({
        title: $r('app.string.preference_manage_groups'),
        summary: $r('app.string.preference_manage_groups_summary'),
        summaryId: 'appearance_edit_groups',
        chevron: true,
        onTap: () => { this.pathStack.pushPathByName('GroupManager', null); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AppearanceValueRow({
        title: $r('app.string.preference_reset_usage_count'),
        summary: $r('app.string.preference_reset_usage_count_summary'),
        summaryId: 'appearance_reset_usage_count',
        onTap: () => { this.resetShown = true; },
      })
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          AppBar({
            title: $r('app.string.title_Appearance'),
            titleId: 'appearance_title',
            onBack: () => { this.pathStack.pop(); },
          })
          Scroll() {
            Column({ space: Space.m }) {
              this.appSection()
              this.entriesSection()
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xl })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        AppearanceDialogs({
          theme: this.theme,
          viewMode: this.viewMode,
          codeGrouping: this.codeGrouping,
          accountNamePosition: this.accountNamePosition,
          lang: this.lang,
          themeShown: this.themeShown,
          viewModeShown: this.viewModeShown,
          groupingShown: this.groupingShown,
          accountPositionShown: this.accountPositionShown,
          langShown: this.langShown,
          resetShown: this.resetShown,
          onPickTheme: (theme: number) => { this.pickTheme(theme); },
          onPickViewMode: (mode: number) => { this.pickViewMode(mode); },
          onPickGrouping: (name: string) => { this.pickGrouping(name); },
          onPickAccountPosition: (position: number) => { this.pickAccountPosition(position); },
          onPickLang: (lang: string) => { this.pickLang(lang); },
          onReset: () => {
            this.resetShown = false;
            this.resetUsageCounts();
          },
          onCloseTheme: () => { this.themeShown = false; },
          onCloseViewMode: () => { this.viewModeShown = false; },
          onCloseGrouping: () => { this.groupingShown = false; },
          onCloseAccountPosition: () => { this.accountPositionShown = false; },
          onCloseLang: () => { this.langShown = false; },
          onCloseReset: () => { this.resetShown = false; },
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onShown(() => { this.reload(); })
    .id('page_Appearance')
  }
}
