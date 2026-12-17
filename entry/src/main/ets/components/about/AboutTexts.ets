// The few texts of the About screen that the original takes from its string resources but this project's
// `string.json` does not carry yet (`version`, `whats_new`, `org_name_full`, `author_alex`,
// `author_michael`, `country_netherlands`), taken word for word from the original, plus the helper that
// reads the bundled licence and changelog assets.
//
// They are here as data constants so the screen shows the original's words until the session adds the
// resources; each then moves to `$r('app.string.<name>')` (see the worker's report).
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'About';

/** The original's `version`: the label above the version number. */
export const ABOUT_VERSION_LABEL: string = 'Version';
/** The original's `whats_new`: the caption under "Changelog". */
export const ABOUT_WHATS_NEW: string = 'What\'s new';
/** The original's `org_name_full`: the header of the authors card. */
export const ABOUT_ORG_NAME: string = 'Beem Development';
/** The original's `author_alex`: the first author. */
export const ABOUT_AUTHOR_ALEXANDER: string = 'Alexander Bakker';
/** The original's `author_michael`: the second author. */
export const ABOUT_AUTHOR_MICHAEL: string = 'Michael Schättgen';
/** The original's `country_netherlands`: the caption under both authors. */
export const ABOUT_COUNTRY_NETHERLANDS: string = 'Netherlands';

/** The licence notice the About screen shows, bundled from the original's `LICENSE` asset. */
export const ABOUT_LICENSE_FILE: string = 'about_license.txt';
/** The changelog the About screen shows, bundled from the original's `changelog.html` asset. */
export const ABOUT_CHANGELOG_FILE: string = 'about_changelog.txt';

/** The text of a bundled raw file, or '' when it cannot be read (the screen shows its fallback then). */
export function readRawText(context: common.Context, name: string): string {
  try {
    const bytes = context.resourceManager.getRawFileContentSync(name);
    return new util.TextDecoder().decodeToString(bytes);
  } catch (e) {
    hilog.error(DOMAIN, TAG, 'reading %{public}s failed: %{public}s', name, JSON.stringify(e));
    return '';
  }
}
