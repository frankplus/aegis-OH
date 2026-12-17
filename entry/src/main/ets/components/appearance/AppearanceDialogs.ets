// The Appearance screen's dialogs: the original's five single-choice dialogs (theme, view mode, code digit
// grouping, account name position and language) and the Reset usage count confirmation. They draw nothing;
// the page shows each with a boolean and writes the picked value back. The option ids are the spec's, on
// the ChoiceRow of each option, and each dialog's own id sits on its content root.
import { ChoiceRow, ConfirmDialog, ContentDialog } from '../../kit/Kit';
import {
  ACCOUNT_NAME_BELOW, ACCOUNT_NAME_END, ACCOUNT_NAME_HIDDEN, CODE_GROUPING_NAMES,
  THEME_AMOLED, THEME_DARK, THEME_LIGHT, THEME_SYSTEM, THEME_SYSTEM_AMOLED,
  VIEW_COMPACT, VIEW_NORMAL, VIEW_SMALL, VIEW_TILES,
} from '../../model/Prefs';

/** `pref_lang`'s English value, the only locale this app ships. */
const LANG_ENGLISH: string = 'en';

@ComponentV2
export struct AppearanceDialogs {
  @Param theme: number = THEME_SYSTEM;
  @Param viewMode: number = VIEW_NORMAL;
  @Param codeGrouping: string = '';
  @Param accountNamePosition: number = ACCOUNT_NAME_END;
  @Param lang: string = 'system';
  @Param themeShown: boolean = false;
  @Param viewModeShown: boolean = false;
  @Param groupingShown: boolean = false;
  @Param accountPositionShown: boolean = false;
  @Param langShown: boolean = false;
  @Param resetShown: boolean = false;
  @Event onPickTheme: (theme: number) => void = (theme: number) => {
  };
  @Event onPickViewMode: (mode: number) => void = (mode: number) => {
  };
  @Event onPickGrouping: (name: string) => void = (name: string) => {
  };
  @Event onPickAccountPosition: (position: number) => void = (position: number) => {
  };
  @Event onPickLang: (lang: string) => void = (lang: string) => {
  };
  @Event onReset: () => void = () => {
  };
  @Event onCloseTheme: () => void = () => {
  };
  @Event onCloseViewMode: () => void = () => {
  };
  @Event onCloseGrouping: () => void = () => {
  };
  @Event onCloseAccountPosition: () => void = () => {
  };
  @Event onCloseLang: () => void = () => {
  };
  @Event onCloseReset: () => void = () => {
  };

  @Builder
  themeContent() {
    Column() {
      ChoiceRow({
        title: $r('app.string.light_theme_title'),
        selected: this.theme === THEME_LIGHT,
        eid: 'theme_light',
        onTap: () => { this.onPickTheme(THEME_LIGHT); },
      })
      ChoiceRow({
        title: $r('app.string.dark_theme_title'),
        selected: this.theme === THEME_DARK,
        eid: 'theme_dark',
        onTap: () => { this.onPickTheme(THEME_DARK); },
      })
      ChoiceRow({
        title: $r('app.string.amoled_theme_title'),
        selected: this.theme === THEME_AMOLED,
        eid: 'theme_amoled',
        onTap: () => { this.onPickTheme(THEME_AMOLED); },
      })
      ChoiceRow({
        title: $r('app.string.system_theme_title'),
        selected: this.theme === THEME_SYSTEM,
        eid: 'theme_system',
        onTap: () => { this.onPickTheme(THEME_SYSTEM); },
      })
      ChoiceRow({
        title: $r('app.string.system_amoled_theme_title'),
        selected: this.theme === THEME_SYSTEM_AMOLED,
        eid: 'theme_system_amoled',
        onTap: () => { this.onPickTheme(THEME_SYSTEM_AMOLED); },
      })
    }
    .width('100%')
  }

  @Builder
  viewModeContent() {
    Column() {
      ChoiceRow({
        title: $r('app.string.normal_viewmode_title'),
        selected: this.viewMode === VIEW_NORMAL,
        eid: 'view_mode_normal',
        onTap: () => { this.onPickViewMode(VIEW_NORMAL); },
      })
      ChoiceRow({
        title: $r('app.string.compact_mode_title'),
        selected: this.viewMode === VIEW_COMPACT,
        eid: 'view_mode_compact',
        onTap: () => { this.onPickViewMode(VIEW_COMPACT); },
      })
      ChoiceRow({
        title: $r('app.string.small_mode_title'),
        selected: this.viewMode === VIEW_SMALL,
        eid: 'view_mode_small',
        onTap: () => { this.onPickViewMode(VIEW_SMALL); },
      })
      ChoiceRow({
        title: $r('app.string.tiles_mode_title'),
        selected: this.viewMode === VIEW_TILES,
        eid: 'view_mode_tiles',
        onTap: () => { this.onPickViewMode(VIEW_TILES); },
      })
    }
    .width('100%')
  }

  @Builder
  groupingContent() {
    Column() {
      ChoiceRow({
        title: $r('app.string.pref_grouping_halves'),
        selected: this.codeGrouping === CODE_GROUPING_NAMES[0],
        eid: 'grouping_halves',
        onTap: () => { this.onPickGrouping(CODE_GROUPING_NAMES[0]); },
      })
      ChoiceRow({
        title: $r('app.string.pref_grouping_none'),
        selected: this.codeGrouping === CODE_GROUPING_NAMES[1],
        eid: 'grouping_none',
        onTap: () => { this.onPickGrouping(CODE_GROUPING_NAMES[1]); },
      })
      ChoiceRow({
        title: $r('app.string.pref_grouping_size_two'),
        selected: this.codeGrouping === CODE_GROUPING_NAMES[2],
        eid: 'grouping_twos',
        onTap: () => { this.onPickGrouping(CODE_GROUPING_NAMES[2]); },
      })
      ChoiceRow({
        title: $r('app.string.pref_grouping_size_three'),
        selected: this.codeGrouping === CODE_GROUPING_NAMES[3],
        eid: 'grouping_threes',
        onTap: () => { this.onPickGrouping(CODE_GROUPING_NAMES[3]); },
      })
      ChoiceRow({
        title: $r('app.string.pref_grouping_size_four'),
        selected: this.codeGrouping === CODE_GROUPING_NAMES[4],
        eid: 'grouping_fours',
        onTap: () => { this.onPickGrouping(CODE_GROUPING_NAMES[4]); },
      })
    }
    .width('100%')
  }

  @Builder
  accountPositionContent() {
    Column() {
      ChoiceRow({
        title: $r('app.string.pref_account_name_position_hidden'),
        selected: this.accountNamePosition === ACCOUNT_NAME_HIDDEN,
        eid: 'account_position_hidden',
        onTap: () => { this.onPickAccountPosition(ACCOUNT_NAME_HIDDEN); },
      })
      ChoiceRow({
        title: $r('app.string.pref_account_name_position_end'),
        selected: this.accountNamePosition === ACCOUNT_NAME_END,
        eid: 'account_position_end',
        onTap: () => { this.onPickAccountPosition(ACCOUNT_NAME_END); },
      })
      ChoiceRow({
        title: $r('app.string.pref_account_name_position_below'),
        selected: this.accountNamePosition === ACCOUNT_NAME_BELOW,
        eid: 'account_position_below',
        onTap: () => { this.onPickAccountPosition(ACCOUNT_NAME_BELOW); },
      })
    }
    .width('100%')
  }

  @Builder
  langContent() {
    Column() {
      ChoiceRow({
        title: $r('app.string.lang_system_default'),
        selected: this.lang !== LANG_ENGLISH,
        eid: 'lang_system_default',
        onTap: () => { this.onPickLang('system'); },
      })
      ChoiceRow({
        title: $r('app.string.lang_english'),
        selected: this.lang === LANG_ENGLISH,
        eid: 'lang_english',
        onTap: () => { this.onPickLang(LANG_ENGLISH); },
      })
    }
    .width('100%')
  }

  build() {
    // A single 0x0 root: each part lays nothing out where it stands (the system draws it in its own window).
    Stack() {
      ContentDialog({
        shown: this.themeShown,
        title: $r('app.string.choose_theme'),
        eid: 'theme_dialog',
        onClose: () => { this.onCloseTheme(); },
        content: () => { this.themeContent(); },
      })
      ContentDialog({
        shown: this.viewModeShown,
        title: $r('app.string.choose_view_mode'),
        eid: 'view_mode_dialog',
        onClose: () => { this.onCloseViewMode(); },
        content: () => { this.viewModeContent(); },
      })
      ContentDialog({
        shown: this.groupingShown,
        title: $r('app.string.pref_code_group_size_title'),
        eid: 'grouping_dialog',
        onClose: () => { this.onCloseGrouping(); },
        content: () => { this.groupingContent(); },
      })
      ContentDialog({
        shown: this.accountPositionShown,
        title: $r('app.string.choose_account_name_position'),
        eid: 'account_position_dialog',
        onClose: () => { this.onCloseAccountPosition(); },
        content: () => { this.accountPositionContent(); },
      })
      ContentDialog({
        shown: this.langShown,
        title: $r('app.string.pref_lang_title'),
        eid: 'lang_dialog',
        onClose: () => { this.onCloseLang(); },
        content: () => { this.langContent(); },
      })
      ConfirmDialog({
        shown: this.resetShown,
        title: $r('app.string.preference_reset_usage_count'),
        message: $r('app.string.preference_reset_usage_count_dialog'),
        confirmLabel: $r('app.string.editor_yes'),
        cancelLabel: $r('app.string.editor_no'),
        onConfirm: () => { this.onReset(); },
        onCancel: () => { this.onCloseReset(); },
      })
    }
  }
}
