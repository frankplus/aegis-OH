/**
 * The account a scanned QR code decoded, on its way to the editor: the original's
 * `importScannedEntries` opens the editor for a single scanned account so the user can check it
 * before it goes into the vault, and this carries it there (the navigation passes strings only).
 */

import { VaultEntryData } from './VaultEntry';

export class EntryDraft {
  private static draft: VaultEntryData | null = null;

  static put(entry: VaultEntryData): void {
    EntryDraft.draft = entry;
  }

  /** What is waiting, once: the editor takes it when it opens and forgets it. */
  static take(): VaultEntryData | null {
    const entry = EntryDraft.draft;
    EntryDraft.draft = null;
    return entry;
  }
}
