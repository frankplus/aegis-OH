/**
 * What the import decoded and the import screen is showing: the entries a file or a scan produced, each
 * with its checkbox, and the groups they name. The import screen is pushed with the decoded source in
 * hand, so it reads this instead of a parameter (a vault's db is far too big for a route's param).
 */

import { VaultEntryData, VaultGroupData } from './VaultEntry';

export class ImportEntryData {
  entry: VaultEntryData = new VaultEntryData();
  checked: boolean = true;

  constructor(entry: VaultEntryData) {
    this.entry = entry;
  }
}

export class ImportSession {
  private static entries: ImportEntryData[] = [];
  private static groups: VaultGroupData[] = [];

  /** Hand the decoded vault to the import screen. */
  static set(entries: VaultEntryData[], groups: VaultGroupData[]): void {
    ImportSession.entries = entries.map((e) => new ImportEntryData(e));
    ImportSession.groups = groups;
  }

  static getEntries(): ImportEntryData[] {
    return ImportSession.entries;
  }

  static getGroups(): VaultGroupData[] {
    return ImportSession.groups;
  }

  static setChecked(index: number, checked: boolean): void {
    if (index >= 0 && index < ImportSession.entries.length) {
      ImportSession.entries[index].checked = checked;
    }
  }

  /** The menu's Toggle checkboxes: none or some checked means all, all checked means none (the original). */
  static toggleCheckboxes(): void {
    const checked = ImportSession.entries.filter((e) => e.checked).length;
    const next = !(checked > 0 && checked === ImportSession.entries.length);
    for (const e of ImportSession.entries) {
      e.checked = next;
    }
  }

  static setAllChecked(checked: boolean): void {
    for (const e of ImportSession.entries) {
      e.checked = checked;
    }
  }

  static checkedEntries(): VaultEntryData[] {
    return ImportSession.entries.filter((e) => e.checked).map((e) => e.entry);
  }

  /** The uuids of what is already in the vault (the original unchecks those and says how many). */
  static duplicates(existing: VaultEntryData[]): number[] {
    const out: number[] = [];
    for (let i = 0; i < ImportSession.entries.length; i++) {
      const e = ImportSession.entries[i].entry;
      if (existing.some((x) => x.issuer === e.issuer && x.secret === e.secret)) {
        out.push(i);
      }
    }
    return out;
  }

  static clear(): void {
    ImportSession.entries = [];
    ImportSession.groups = [];
  }
}
