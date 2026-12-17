// Proves what slice 3 added to the data layer: the list's order and its search (the original's
// SortCategory, its comparators and its search behavior mask), reading an otpauth URI and the Google
// Authenticator migration payload out of a QR code, and writing the migration URI back.
import { describe, expect, it } from '@ohos/hypium';
import { VaultEntryData, VaultGroupData } from '../../../main/ets/model/VaultEntry';
import {
  SortCategory, sortEntries, visibleEntries, SEARCH_IN_ISSUER, SEARCH_IN_NAME, SEARCH_IN_NOTE,
} from '../../../main/ets/model/Sort';
import {
  parseOtpauthUri, parseQrText, parseMigrationUri, migrationUri, isGoogleAuthCompatible, GoogleAuthError,
} from '../../../main/ets/model/Otpauth';

function entry(issuer: string, name: string, secret: string): VaultEntryData {
  const e = new VaultEntryData();
  e.uuid = `${issuer}-${name}`;
  e.issuer = issuer;
  e.name = name;
  e.secret = secret;
  return e;
}

/** The original's own test vault, in its order, as the seed makes it. */
function vault(): VaultEntryData[] {
  return [
    entry('Deno', 'Mason', '4SJHB4GSD43FZBAI7C2HLRJGPQ'),
    entry('SPDX', 'James', '5OM4WOOGPLQEF6UGN3CPEOOLWU'),
    entry('Airbnb', 'Elijah', '7ELGJSGXNCCTV3O6LKJWYFV2RA'),
    entry('Issuu', 'James', 'YOOMIXWS5GN6RTBPUFFWKTW5M4'),
    entry('Air Canada', 'Benjamin', '5IMWWFQ4SXXEENPDGV2S4ZLSDQ'),
    entry('WWE', 'Mason', 'XVGRFQJSFVQ6FWJ3BOZVIJNR2Q'),
    entry('Boeing', 'Sophia', 'JRZCL47CMXVOQMNPZR2F7J4RGI'),
  ];
}

function issuers(list: VaultEntryData[]): string[] {
  return list.map((e) => e.issuer);
}

export default function slice3Test() {
  describe('Slice3', () => {
    it('sorts_by_account_and_issuer_the_way_the_original_does', 0, () => {
      const list = vault();
      // Account (A to Z): the account name, then the issuer (the original's two comparators).
      expect(issuers(sortEntries(list, SortCategory.ACCOUNT)).join(','))
        .assertEqual('Air Canada,Airbnb,Issuu,SPDX,Deno,WWE,Boeing');
      expect(issuers(sortEntries(list, SortCategory.ACCOUNT_REVERSED)).join(','))
        .assertEqual('Boeing,WWE,Deno,SPDX,Issuu,Airbnb,Air Canada');
      // Issuer (A to Z): the issuer, then the account name.
      expect(issuers(sortEntries(list, SortCategory.ISSUER)).join(','))
        .assertEqual('Air Canada,Airbnb,Boeing,Deno,Issuu,SPDX,WWE');
      expect(issuers(sortEntries(list, SortCategory.ISSUER_REVERSED)).join(','))
        .assertEqual('WWE,SPDX,Issuu,Deno,Boeing,Airbnb,Air Canada');
      // Custom is the vault's own order.
      expect(issuers(sortEntries(list, SortCategory.CUSTOM)).join(','))
        .assertEqual('Deno,SPDX,Airbnb,Issuu,Air Canada,WWE,Boeing');
    })

    it('lifts_favourites_first_and_sorts_by_usage_and_last_used', 0, () => {
      const list = vault();
      list[6].favorite = true;
      // Favourites come first whatever the mode is, and keep the mode's order inside each half.
      expect(issuers(sortEntries(list, SortCategory.ISSUER)).join(','))
        .assertEqual('Boeing,Air Canada,Airbnb,Deno,Issuu,SPDX,WWE');
      expect(issuers(sortEntries(list, SortCategory.CUSTOM)).join(','))
        .assertEqual('Boeing,Deno,SPDX,Airbnb,Issuu,Air Canada,WWE');
      // Usage count and last used are the most used and the most recently used first.
      const used = vault();
      used[3].usageCount = 2;
      used[1].usageCount = 5;
      used[5].lastUsedTimestamp = 1000;
      used[0].lastUsedTimestamp = 4000;
      expect(issuers(sortEntries(used, SortCategory.USAGE_COUNT)).join(','))
        .assertEqual('SPDX,Issuu,Deno,Airbnb,Air Canada,WWE,Boeing');
      expect(issuers(sortEntries(used, SortCategory.LAST_USED)).join(','))
        .assertEqual('Deno,WWE,SPDX,Airbnb,Issuu,Air Canada,Boeing');
    })

    it('filters_by_the_search_mask_and_the_group_chips', 0, () => {
      const list = vault();
      list[0].note = 'personal';
      const groups: VaultGroupData[] = [];
      const work = new VaultGroupData();
      work.uuid = 'work';
      work.name = 'Work';
      groups.push(work);
      list[2].groups = ['work'];

      const mask = SEARCH_IN_ISSUER | SEARCH_IN_NAME;
      // A token matches the issuer or the account name.
      expect(visibleEntries(list, 'boe', mask, groups, [], SortCategory.CUSTOM).length).assertEqual(1);
      expect(visibleEntries(list, 'mason', mask, groups, [], SortCategory.CUSTOM).length).assertEqual(2);
      // Every token must match at least one of the allowed fields.
      expect(visibleEntries(list, 'mason deno', mask, groups, [], SortCategory.CUSTOM).length).assertEqual(1);
      expect(visibleEntries(list, 'deno boeing', mask, groups, [], SortCategory.CUSTOM).length).assertEqual(0);
      // The note is not searched unless the mask says so.
      expect(visibleEntries(list, 'personal', mask, groups, [], SortCategory.CUSTOM).length).assertEqual(0);
      expect(visibleEntries(list, 'personal', mask | SEARCH_IN_NOTE, groups, [], SortCategory.CUSTOM).length)
        .assertEqual(1);
      // The group chips filter by the groups an entry belongs to, and '' is "No group".
      expect(visibleEntries(list, '', mask, groups, ['work'], SortCategory.CUSTOM).length).assertEqual(1);
      expect(visibleEntries(list, '', mask, groups, [''], SortCategory.CUSTOM).length).assertEqual(6);
      // The search and the order work together.
      expect(issuers(visibleEntries(list, 'james', mask, groups, [], SortCategory.ISSUER)).join(','))
        .assertEqual('Issuu,SPDX');
    })

    it('reads_an_otpauth_uri_the_way_the_original_does', 0, () => {
      const uri = 'otpauth://totp/ACME%20Co:john@example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME%20Co'
        + '&algorithm=SHA256&digits=8&period=60';
      const e = parseOtpauthUri(uri);
      expect(e.issuer).assertEqual('ACME Co');
      expect(e.name).assertEqual('john@example.com');
      expect(e.type).assertEqual('totp');
      expect(e.algo).assertEqual('SHA256');
      expect(e.digits).assertEqual(8);
      expect(e.period).assertEqual(60);
      // The secret comes back as the vault's own base32, whatever the URI's dashes and spaces.
      expect(e.secret).assertEqual('JBSWY3DPEHPK3PXP');

      const hotp = parseOtpauthUri('otpauth://hotp/Issuu:james?secret=JBSWY3DPEHPK3PXP&counter=42');
      expect(hotp.type).assertEqual('hotp');
      expect(hotp.counter).assertEqual(42);
      expect(hotp.issuer).assertEqual('Issuu');
      expect(hotp.digits).assertEqual(6);
      expect(hotp.algo).assertEqual('SHA1');

      const steam = parseOtpauthUri('otpauth://steam/Boeing:sophia?secret=JBSWY3DPEHPK3PXP&period=30');
      expect(steam.type).assertEqual('steam');

      // The label without a colon is the account name and the issuer comes from the parameter.
      const plain = parseOtpauthUri('otpauth://totp/john?secret=JBSWY3DPEHPK3PXP&issuer=ACME');
      expect(plain.name).assertEqual('john');
      expect(plain.issuer).assertEqual('ACME');
    })

    it('refuses_what_the_original_refuses', 0, () => {
      let message = '';
      try {
        parseOtpauthUri('otpauth://totp/john');
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).assertEqual("Parameter 'secret' is not present");

      message = '';
      try {
        parseOtpauthUri('https://totp/john?secret=JBSWY3DPEHPK3PXP');
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).assertEqual('Unsupported protocol: https');

      message = '';
      try {
        parseOtpauthUri('otpauth://totp/john?secret=JBSWY3DPEHPK3PXP&algorithm=SHA3');
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).assertEqual('unsupported algorithm: SHA3');

      message = '';
      try {
        parseOtpauthUri('otpauth://hotp/john?secret=JBSWY3DPEHPK3PXP');
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).assertEqual("Parameter 'counter' is not present");

      message = '';
      try {
        parseOtpauthUri('otpauth://motp/john?secret=JBSWY3DPEHPK3PXP');
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).assertEqual('Unsupported OTP type: motp');

      message = '';
      try {
        parseOtpauthUri('otpauth://totp/john?secret=');
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).assertEqual('Secret is empty');
    })

    it('reads_the_google_authenticator_migration_uri', 0, () => {
      // A payload built outside this app (the protobuf of google_auth.proto, base64): one TOTP entry,
      // batch 7 of 1, issuer Example, account alice@example.com, SHA1 and six digits.
      const uri = 'otpauth-migration://offline?data=Ci4KCkhlbGxvId6tvu8SEWFsaWNlQGV4YW1wbGUuY29tGgdFeGFtcGxlIAEoATACEAEYASAAKAc=';
      const export1 = parseMigrationUri(uri);
      expect(export1.batchId).assertEqual(7);
      expect(export1.batchIndex).assertEqual(0);
      expect(export1.batchSize).assertEqual(1);
      expect(export1.entries.length).assertEqual(1);
      expect(export1.entries[0].issuer).assertEqual('Example');
      expect(export1.entries[0].name).assertEqual('alice@example.com');
      expect(export1.entries[0].secret).assertEqual('JBSWY3DPEHPK3PXP');
      expect(export1.entries[0].type).assertEqual('totp');
      expect(export1.entries[0].algo).assertEqual('SHA1');
      expect(export1.entries[0].digits).assertEqual(6);

      // A scanned QR code is read as entries, whichever of the two formats it holds.
      expect(parseQrText(uri).length).assertEqual(1);
      expect(parseQrText('otpauth://totp/john?secret=JBSWY3DPEHPK3PXP').length).assertEqual(1);
    })

    it('writes_a_migration_uri_the_reader_opens_again', 0, () => {
      const totp = entry('Example', 'alice@example.com', 'JBSWY3DPEHPK3PXP');
      const hotp = entry('Issuu', 'james', 'YOOMIXWS5GN6RTBPUFFWKTW5M4');
      hotp.type = 'hotp';
      hotp.counter = 12;
      const steam = entry('Boeing', 'sophia', 'JRZCL47CMXVOQMNPZR2F7J4RGI');
      steam.type = 'steam';
      const eight = entry('SPDX', 'james', '5OM4WOOGPLQEF6UGN3CPEOOLWU');
      eight.digits = 8;
      eight.algo = 'SHA256';

      // Only TOTP and HOTP with SHA1 and six digits can be carried (the original's own filter).
      expect(isGoogleAuthCompatible(totp)).assertTrue();
      expect(isGoogleAuthCompatible(hotp)).assertTrue();
      expect(isGoogleAuthCompatible(steam)).assertFalse();
      expect(isGoogleAuthCompatible(eight)).assertFalse();

      const uri = migrationUri([totp, hotp], 12345, 0, 1);
      expect(uri.startsWith('otpauth-migration://offline?data=')).assertTrue();
      const back = parseMigrationUri(uri);
      expect(back.batchId).assertEqual(12345);
      expect(back.batchIndex).assertEqual(0);
      expect(back.batchSize).assertEqual(1);
      expect(back.entries.length).assertEqual(2);
      expect(back.entries[0].issuer).assertEqual('Example');
      expect(back.entries[0].name).assertEqual('alice@example.com');
      expect(back.entries[0].secret).assertEqual('JBSWY3DPEHPK3PXP');
      expect(back.entries[0].digits).assertEqual(6);
      expect(back.entries[1].type).assertEqual('hotp');
      expect(back.entries[1].counter).assertEqual(12);
      expect(back.entries[1].secret).assertEqual('YOOMIXWS5GN6RTBPUFFWKTW5M4');

      // A payload that is not a migration URI is refused, not read as an empty one.
      let threw = false;
      try {
        parseMigrationUri('otpauth://totp/john?secret=JBSWY3DPEHPK3PXP');
      } catch (e) {
        threw = e instanceof GoogleAuthError;
      }
      expect(threw).assertTrue();
    })
  })
}
