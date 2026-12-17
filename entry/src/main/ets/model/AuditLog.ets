/**
 * The audit log (the original's Room `audit_logs` table): the important events the app reports, shown
 * on the Audit log settings screen. Kept in one JSON file in the app's files directory, newest first.
 *
 * The event kinds and their order are the original's `EventType`.
 */

import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'AuditLog';
const FILENAME = 'audit_log.json';

/** The original's `EventType`, in its order. */
export enum AuditEventType {
  VAULT_UNLOCKED = 0,
  VAULT_BACKUP_CREATED = 1,
  VAULT_ANDROID_BACKUP_CREATED = 2,
  VAULT_EXPORTED = 3,
  ENTRY_SHARED = 4,
  VAULT_UNLOCK_FAILED_PASSWORD = 5,
  VAULT_UNLOCK_FAILED_BIOMETRICS = 6,
}

/** One event: its kind, the entry it is about (a uuid, or empty), and when it happened. */
export class AuditLogEntry {
  id: number = 0;
  eventType: number = 0;
  reference: string = '';
  timestamp: number = 0;
}

/** One event as the file holds it (ArkTS writes only declared shapes). */
class AuditLogJson {
  id: number = 0;
  eventType: number = 0;
  reference: string = '';
  timestamp: number = 0;
}

export class AuditLog {
  private static instance: AuditLog | null = null;
  private path: string = '';
  private nextId: number = 1;
  private entries: AuditLogEntry[] = [];

  static init(context: common.Context): void {
    const log = AuditLog.getInstance();
    if (log.path.length > 0) {
      return;
    }
    log.path = `${context.filesDir}/${FILENAME}`;
    log.read();
  }

  static getInstance(): AuditLog {
    if (AuditLog.instance === null) {
      AuditLog.instance = new AuditLog();
    }
    return AuditLog.instance;
  }

  private read(): void {
    try {
      if (!fs.accessSync(this.path)) {
        return;
      }
      const parsed = JSON.parse(fs.readTextSync(this.path)) as Object[];
      for (const raw of parsed) {
        const o = raw as Record<string, Object>;
        const entry = new AuditLogEntry();
        entry.id = typeof o['id'] === 'number' ? o['id'] as number : 0;
        entry.eventType = typeof o['eventType'] === 'number' ? o['eventType'] as number : 0;
        entry.reference = typeof o['reference'] === 'string' ? o['reference'] as string : '';
        entry.timestamp = typeof o['timestamp'] === 'number' ? o['timestamp'] as number : 0;
        this.entries.push(entry);
        if (entry.id >= this.nextId) {
          this.nextId = entry.id + 1;
        }
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reading the audit log failed: %{public}s', JSON.stringify(e));
      this.entries = [];
    }
  }

  private write(): void {
    try {
      const out: AuditLogJson[] = [];
      for (const entry of this.entries) {
        const row = new AuditLogJson();
        row.id = entry.id;
        row.eventType = entry.eventType;
        row.reference = entry.reference;
        row.timestamp = entry.timestamp;
        out.push(row);
      }
      const file = fs.openSync(this.path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, JSON.stringify(out));
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writing the audit log failed: %{public}s', JSON.stringify(e));
    }
  }

  /** The events, newest first, as the screen shows them. */
  getEntries(): AuditLogEntry[] {
    const out = this.entries.slice();
    out.sort((a, b) => b.timestamp - a.timestamp);
    return out;
  }

  add(eventType: number, reference: string = ''): void {
    const entry = new AuditLogEntry();
    entry.id = this.nextId++;
    entry.eventType = eventType;
    entry.reference = reference;
    entry.timestamp = Date.now();
    this.entries.push(entry);
    this.write();
  }
}
