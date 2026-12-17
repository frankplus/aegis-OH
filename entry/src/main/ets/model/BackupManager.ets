/**
 * Automatic backups, the original's `VaultBackupManager`: a copy of the vault file written to the
 * location the user picked, either one file that each backup overwrites (a single backup) or a new
 * `aegis-backup-YYYYMMDD-HHMMSS.json` per backup in a folder, of which the newest N are kept.
 *
 * The file name and its date format are the original's, so a folder that holds Aegis' backups holds
 * this port's too.
 */

import { fileIo as fs } from '@kit.CoreFileKit';
import { fileShare } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BackupResult, BackupStrategy, Prefs } from './Prefs';

const DOMAIN = 0x0000;
const TAG = 'Backup';

export const FILENAME_PREFIX = 'aegis-backup';
export const FILENAME_SINGLE = 'aegis-backup.json';

/** The original's file name: `aegis-backup-<yyyyMMdd-HHmmss>.json`. */
export class BackupFileInfo {
  filename: string = FILENAME_PREFIX;
  ext: string = 'json';
  date: number = 0;

  constructor(filename: string, date: number, ext: string = 'json') {
    this.filename = filename;
    this.date = date;
    this.ext = ext;
  }

  toString(): string {
    return `${this.filename}-${formatStamp(this.date)}.${this.ext}`;
  }

  /** The date inside a backup file's name, or 0 when the name is not one of ours. */
  static parseFilename(name: string): number {
    if (!name.startsWith(`${FILENAME_PREFIX}-`) || !name.endsWith('.json')) {
      return 0;
    }
    const body = name.substring(FILENAME_PREFIX.length + 1, name.length - '.json'.length);
    return parseStamp(body);
  }
}

function pad(n: number, width: number): string {
  let out = `${n}`;
  while (out.length < width) {
    out = '0' + out;
  }
  return out;
}

/** `yyyyMMdd-HHmmss` in local time, the original's SimpleDateFormat pattern. */
export function formatStamp(ms: number): string {
  const d = new Date(ms);
  return `${pad(d.getFullYear(), 4)}${pad(d.getMonth() + 1, 2)}${pad(d.getDate(), 2)}` +
    `-${pad(d.getHours(), 2)}${pad(d.getMinutes(), 2)}${pad(d.getSeconds(), 2)}`;
}

function parseStamp(text: string): number {
  if (text.length !== 15 || text.charAt(8) !== '-') {
    return 0;
  }
  for (let i = 0; i < text.length; i++) {
    if (i === 8) {
      continue;
    }
    const c = text.charAt(i);
    if (c < '0' || c > '9') {
      return 0;
    }
  }
  const year = parseInt(text.substring(0, 4), 10);
  const month = parseInt(text.substring(4, 6), 10) - 1;
  const day = parseInt(text.substring(6, 8), 10);
  const hour = parseInt(text.substring(9, 11), 10);
  const minute = parseInt(text.substring(11, 13), 10);
  const second = parseInt(text.substring(13, 15), 10);
  const d = new Date(year, month, day, hour, minute, second);
  return d.getTime();
}

export class BackupError extends Error {
}

export class BackupManager {
  /**
   * Write `text` to the file the user picked. The original writes a new file into the folder the user
   * chose when the strategy keeps many versions; this platform's picker cannot pick a folder for an app
   * and refuses a write next to a picked file, so the location is always that one file.
   */
  static write(text: string, strategy: BackupStrategy, location: string, nowMs: number): void {
    const target = location;
    try {
      const file = fs.openSync(target, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, text);
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writing the backup failed: %{public}s', JSON.stringify(e));
      throw new BackupError('Unable to write the backup');
    }
  }

  /**
   * A backup now, the way `VaultManager.saveAndBackup` does it: the vault text goes to the picked
   * location, the outcome is kept for the settings screen, and the reminder is cleared.
   */
  static run(vaultText: string, nowMs: number): void {
    const prefs = Prefs.getInstance();
    const location = prefs.getBackupsLocation();
    const strategy = prefs.getBackupVersioningStrategy();
    if (location.length === 0 || strategy === BackupStrategy.UNDEFINED) {
      return;
    }
    try {
      BackupManager.write(vaultText, strategy, location, nowMs);
      const result = new BackupResult();
      result.time = nowMs;
      prefs.setBuiltInBackupResult(result);
      prefs.setIsBackupReminderNeeded(false);
    } catch (e) {
      const failed = new BackupResult();
      failed.time = nowMs;
      failed.error = JSON.stringify(e);
      prefs.setBuiltInBackupResult(failed);
      hilog.error(DOMAIN, TAG, 'the backup failed: %{public}s', JSON.stringify(e));
    }
  }

  /** Keep the picked location across a restart (the platform forgets a URI otherwise). */
  static persist(location: string): void {
    if (location.length === 0) {
      return;
    }
    const policy: fileShare.PolicyInfo = {
      uri: location,
      operationMode: fileShare.OperationMode.READ_MODE | fileShare.OperationMode.WRITE_MODE,
    };
    fileShare.persistPermission([policy]).catch((e: Object) => {
      hilog.warn(DOMAIN, TAG, 'keeping the backup location failed: %{public}s', JSON.stringify(e));
    });
  }

  /** Called once at start-up: a location picked in an earlier run is usable again only after this. */
  static activate(): void {
    const location = Prefs.getInstance().getBackupsLocation();
    if (location.length === 0) {
      return;
    }
    const policy: fileShare.PolicyInfo = {
      uri: location,
      operationMode: fileShare.OperationMode.READ_MODE | fileShare.OperationMode.WRITE_MODE,
    };
    fileShare.activatePermission([policy]).catch((e: Object) => {
      hilog.warn(DOMAIN, TAG, 're-activating the backup location failed: %{public}s', JSON.stringify(e));
    });
  }
}
