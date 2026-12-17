/**
 * The outcome of the last built-in backup: when it ran and the error when it failed. Read by the
 * backups settings screen and the list's error bar (the original's `pref_backups_result_builtin`).
 * Kept apart from `Prefs.ets`, which is only the key-value file.
 */

import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'Prefs';

export class BackupResult {
  time: number = 0;
  error: string = '';

  static fromJson(text: string): BackupResult | null {
    try {
      const o = JSON.parse(text) as Record<string, Object>;
      const r = new BackupResult();
      r.time = typeof o['time'] === 'number' ? o['time'] as number : 0;
      r.error = typeof o['error'] === 'string' ? o['error'] as string : '';
      return r;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'a backup result could not be read: %{public}s', JSON.stringify(e));
      return null;
    }
  }

  toJson(): string {
    return JSON.stringify({ time: this.time, error: this.error });
  }

  isSuccessful(): boolean {
    return this.error.length === 0;
  }
}
