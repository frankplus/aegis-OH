/**
 * What the About screen shows: the version of Aegis this port is made from, its links, and the list of
 * third-party libraries (the original's `AboutActivity` and the `aboutlibraries` list it bundles).
 */

import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'About';

/** The release this port is made from (the original's `BuildConfig.VERSION_NAME`). */
export const AEGIS_VERSION: string = '3.4.3';

export const ABOUT_GITHUB: string = 'https://github.com/beemdevelopment/Aegis';
export const ABOUT_WEBSITE_ALEXANDER: string = 'https://alexbakker.me';
export const ABOUT_GITHUB_MICHAEL: string = 'https://github.com/michaelschattgen';
export const ABOUT_MAIL: string = 'beemdevelopment@gmail.com';
export const ABOUT_WEBSITE_BEEMDEVELOPMENT: string = 'https://beem.dev/';
export const ABOUT_PLAYSTORE: string = 'https://play.google.com/store/apps/details?id=com.beemdevelopment.aegis';

/** One third-party library of the licences list. */
export class LicenseEntry {
  name: string = '';
  version: string = '';
  license: string = '';
}

/** The licences list, read from the bundled `licenses.json` (the original's `aboutlibraries` data). */
export function readLicenses(context: common.Context): LicenseEntry[] {
  const out: LicenseEntry[] = [];
  try {
    const bytes = context.resourceManager.getRawFileContentSync('licenses.json');
    const parsed = JSON.parse(new util.TextDecoder().decodeToString(bytes)) as Object[];
    for (const raw of parsed) {
      const o = raw as Record<string, Object>;
      const entry = new LicenseEntry();
      entry.name = typeof o['name'] === 'string' ? o['name'] as string : '';
      entry.version = typeof o['version'] === 'string' ? o['version'] as string : '';
      entry.license = typeof o['license'] === 'string' ? o['license'] as string : '';
      if (entry.name.length > 0 && !entry.name.startsWith('${')) {
        out.push(entry);
      }
    }
  } catch (e) {
    hilog.error(DOMAIN, TAG, 'reading the licences failed: %{public}s', JSON.stringify(e));
  }
  return out;
}
