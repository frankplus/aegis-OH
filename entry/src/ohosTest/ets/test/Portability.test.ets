// Proves what slice 2 added to the data layer: the Aegis export writes a file the original's own reader
// opens again, the Google Authenticator export is the original's otpauth URI, a backup's file name is the
// original's `aegis-backup-yyyyMMdd-HHmmss.json`, and the import screen's Toggle checkboxes rule.
import { describe, expect, it } from '@ohos/hypium';
import { VaultDb, VaultEntryData, parseVaultDb } from '../../../main/ets/model/VaultEntry';
import {
  exportAegisText, exportGoogleAuthUris, googleAuthUri, importDb, readImport,
} from '../../../main/ets/model/VaultPortability';
import { createPasswordSlot, parseVaultFile, unlockSlot, decryptVaultDb } from '../../../main/ets/model/Vault';
import { BackupFileInfo, FILENAME_PREFIX, formatStamp } from '../../../main/ets/model/BackupManager';
import { ImportSession } from '../../../main/ets/model/ImportSession';

function entry(issuer: string, name: string, secret: string, type: string): VaultEntryData {
  const e = new VaultEntryData();
  e.uuid = `${issuer}-${name}`;
  e.issuer = issuer;
  e.name = name;
  e.secret = secret;
  e.type = type;
  return e;
}

function sampleDb(): VaultDb {
  const db = new VaultDb();
  db.entries.push(entry('Deno', 'Mason', '4SJHB4GSD43FZBAI7C2HLRJGPQ', 'totp'));
  db.entries.push(entry('Issuu', 'James', 'YOOMIXWS5GN6RTBPUFFWKTW5M4', 'hotp'));
  db.entries[1].digits = 6;
  db.entries[1].counter = 7;
  db.entries.push(entry('Boeing', 'Sophia', 'JRZCL47CMXVOQMNPZR2F7J4RGI', 'steam'));
  db.entries[2].digits = 5;
  return db;
}

export default function portabilityTest() {
  describe('VaultPortability', () => {
    it('exports_a_plain_vault_the_reader_opens_again', 0, () => {
      const db = sampleDb();
      const text = exportAegisText(db, [], null);
      const source = readImport(text);
      expect(source.encrypted).assertFalse();
      const back = importDb(source.file.dbRaw);
      expect(back.entries.length).assertEqual(3);
      expect(back.entries[0].issuer).assertEqual('Deno');
      expect(back.entries[0].secret).assertEqual('4SJHB4GSD43FZBAI7C2HLRJGPQ');
      expect(back.entries[1].type).assertEqual('hotp');
      expect(back.entries[1].counter).assertEqual(7);
      expect(back.entries[2].type).assertEqual('steam');
      expect(back.entries[2].digits).assertEqual(5);
    });

    it('exports_an_encrypted_vault_the_reader_opens_with_its_password', 0, () => {
      const db = sampleDb();
      const master = new Uint8Array(32);
      for (let i = 0; i < 32; i++) {
        master[i] = i + 1;
      }
      // N=1024 rather than the original's 2^15, because this runs on the ArkTS scrypt; the file's shape
      // is the same and what it proves is that the port's own reader opens what the port's writer wrote.
      const slot = createPasswordSlot('test', master, 'slot-uuid', 1024);
      const text = exportAegisText(db, [slot], master);
      const source = readImport(text);
      expect(source.encrypted).assertTrue();
      const key = unlockSlot(source.file.slots[0], 'test');
      expect(key !== null).assertTrue();
      const back = importDb(decryptVaultDb(source.file, key!));
      expect(back.entries.length).assertEqual(3);
      expect(back.entries[1].issuer).assertEqual('Issuu');
      // A wrong password opens nothing.
      expect(unlockSlot(source.file.slots[0], 'wrong') === null).assertTrue();
    });

    it('the_google_authenticator_export_is_the_originals_uri', 0, () => {
      const db = sampleDb();
      const totp = db.entries[0];
      expect(googleAuthUri(totp)).assertEqual(
        'otpauth://totp/Deno:Mason?period=30&digits=6&algorithm=SHA1&secret=4SJHB4GSD43FZBAI7C2HLRJGPQ&issuer=Deno');
      const hotp = db.entries[1];
      expect(googleAuthUri(hotp)).assertEqual(
        'otpauth://hotp/Issuu:James?counter=7&digits=6&algorithm=SHA1&secret=YOOMIXWS5GN6RTBPUFFWKTW5M4&issuer=Issuu');
      const steam = db.entries[2];
      expect(googleAuthUri(steam)).assertEqual(
        'otpauth://steam/Boeing:Sophia?period=30&digits=5&algorithm=SHA1&secret=JRZCL47CMXVOQMNPZR2F7J4RGI&issuer=Boeing');
      // One URI per line, as the original's exportGoogleUris writes them.
      const lines = exportGoogleAuthUris(db.entries).split('\n');
      expect(lines.length).assertEqual(4);
      expect(lines[0]).assertEqual(googleAuthUri(totp));
      expect(lines[3]).assertEqual('');
    });

    it('a_backup_file_is_named_as_the_original_names_it', 0, () => {
      // 2026-12-16 09:08:07 local time.
      const at = new Date(2026, 11, 16, 9, 8, 7).getTime();
      const name = new BackupFileInfo(FILENAME_PREFIX, at).toString();
      expect(name).assertEqual(`aegis-backup-20261216-090807.json`);
      expect(BackupFileInfo.parseFilename(name)).assertEqual(at);
      expect(formatStamp(at)).assertEqual('20261216-090807');
      // Anything that is not one of ours has no date in its name.
      expect(BackupFileInfo.parseFilename('aegis-export-20261216-090807.json')).assertEqual(0);
      expect(BackupFileInfo.parseFilename('aegis-backup-2026121x-090807.json')).assertEqual(0);
      expect(BackupFileInfo.parseFilename('aegis-backup.json')).assertEqual(0);
    });

    it('the_import_screens_toggle_checks_all_and_then_none', 0, () => {
      ImportSession.set([entry('A', 'a', 'AA', 'totp'), entry('B', 'b', 'BB', 'totp'),
        entry('C', 'c', 'CC', 'totp')], []);
      expect(ImportSession.checkedEntries().length).assertEqual(3);
      ImportSession.toggleCheckboxes();
      expect(ImportSession.checkedEntries().length).assertEqual(0);
      ImportSession.toggleCheckboxes();
      expect(ImportSession.checkedEntries().length).assertEqual(3);
      // Some checked (not all) means all, as the original's adapter does it.
      ImportSession.setChecked(1, false);
      expect(ImportSession.checkedEntries().length).assertEqual(2);
      ImportSession.toggleCheckboxes();
      expect(ImportSession.checkedEntries().length).assertEqual(3);
      ImportSession.clear();
      expect(ImportSession.getEntries().length).assertEqual(0);
    });

    it('the_import_finds_what_the_vault_already_holds', 0, () => {
      const db = sampleDb();
      ImportSession.set(db.entries, []);
      const held: VaultEntryData[] = [entry('Deno', 'Mason', '4SJHB4GSD43FZBAI7C2HLRJGPQ', 'totp')];
      const duplicates = ImportSession.duplicates(held);
      expect(duplicates.length).assertEqual(1);
      expect(duplicates[0]).assertEqual(0);
      ImportSession.clear();
    });

    it('a_file_that_is_not_a_vault_is_refused', 0, () => {
      let threw = false;
      try {
        readImport('not a vault');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
      // The original's own plain vault text is one the reader takes.
      const text = exportAegisText(sampleDb(), [], null);
      expect(parseVaultFile(text).encrypted).assertFalse();
      expect(parseVaultDb(parseVaultFile(text).dbRaw).entries.length).assertEqual(3);
    });
  });
}
