// Proves the OTP, the encodings and the vault format against the RFC vectors and the original's own
// test vaults (aegis_plain.json / aegis_encrypted.json, password `test`), so what the port generates and
// what it reads are the same as the original's.
import { describe, expect, it } from '@ohos/hypium';
import { util } from '@kit.ArkTS';
import { hotpCode, totpCode, steamCode, millisTillRotation } from '../../../main/ets/model/Otp';
import { scrypt } from '../../../main/ets/model/Scrypt';
import { scryptNative } from '../../../main/ets/model/NativeScrypt';
import { base32Decode, base32Encode, hexEncode, hexDecode } from '../../../main/ets/model/Bytes';
import { base64Encode, base64Decode } from '../../../main/ets/model/Base64';
import { buildVaultFile, parseVaultFile, decryptVaultDb, unlockSlot, createPasswordSlot } from '../../../main/ets/model/Vault';
import { parseVaultDb, serializeVaultDb, entryCode } from '../../../main/ets/model/VaultEntry';

const PLAIN_VAULT: string = "{\n    \"version\": 1,\n    \"header\": {\n        \"slots\": null,\n        \"params\": null\n    },\n    \"db\": {\n        \"version\": 1,\n        \"entries\": [\n            {\n                \"type\": \"totp\",\n                \"uuid\": \"3ae6f1ad-2e65-4ed2-a953-1ec0dff2386d\",\n                \"name\": \"Mason\",\n                \"issuer\": \"Deno\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"4SJHB4GSD43FZBAI7C2HLRJGPQ\",\n                    \"algo\": \"SHA1\",\n                    \"digits\": 6,\n                    \"period\": 30\n                }\n            },\n            {\n                \"type\": \"totp\",\n                \"uuid\": \"84b55971-a3d2-4173-a5bb-0aea113dbc17\",\n                \"name\": \"James\",\n                \"issuer\": \"SPDX\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"5OM4WOOGPLQEF6UGN3CPEOOLWU\",\n                    \"algo\": \"SHA256\",\n                    \"digits\": 7,\n                    \"period\": 20\n                }\n            },\n            {\n                \"type\": \"totp\",\n                \"uuid\": \"3deaff2e-f181-4837-80e1-fdf0c54e9363\",\n                \"name\": \"Elijah\",\n                \"issuer\": \"Airbnb\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"7ELGJSGXNCCTV3O6LKJWYFV2RA\",\n                    \"algo\": \"SHA512\",\n                    \"digits\": 8,\n                    \"period\": 50\n                }\n            },\n            {\n                \"type\": \"hotp\",\n                \"uuid\": \"0a8c0571-ff6f-4b02-aa4b-50553b4fb4fe\",\n                \"name\": \"James\",\n                \"issuer\": \"Issuu\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"YOOMIXWS5GN6RTBPUFFWKTW5M4\",\n                    \"algo\": \"SHA1\",\n                    \"digits\": 6,\n                    \"counter\": 1\n                }\n            },\n            {\n                \"type\": \"hotp\",\n                \"uuid\": \"03e572f2-8ebd-44b0-a57e-e958af74815d\",\n                \"name\": \"Benjamin\",\n                \"issuer\": \"Air Canada\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"KUVJJOM753IHTNDSZVCNKL7GII\",\n                    \"algo\": \"SHA256\",\n                    \"digits\": 7,\n                    \"counter\": 50\n                }\n            },\n            {\n                \"type\": \"hotp\",\n                \"uuid\": \"b25f8815-007f-40f7-a700-ce058ac05435\",\n                \"name\": \"Mason\",\n                \"issuer\": \"WWE\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"5VAML3X35THCEBVRLV24CGBKOY\",\n                    \"algo\": \"SHA512\",\n                    \"digits\": 8,\n                    \"counter\": 10300\n                }\n            },\n            {\n                \"type\": \"steam\",\n                \"uuid\": \"5b11ae3b-6fc3-4d46-8ca7-cf0aea7de920\",\n                \"name\": \"Sophia\",\n                \"issuer\": \"Boeing\",\n                \"icon\": null,\n                \"info\": {\n                    \"secret\": \"JRZCL47CMXVOQMNPZR2F7J4RGI\",\n                    \"algo\": \"SHA1\",\n                    \"digits\": 5,\n                    \"period\": 30\n                }\n            }\n        ]\n    }\n}";
const ENCRYPTED_VAULT: string = "{\n    \"version\": 1,\n    \"header\": {\n        \"slots\": [\n            {\n                \"type\": 1,\n                \"uuid\": \"a8325752-c1be-458a-9b3e-5e0a8154d9ec\",\n                \"key\": \"491d44550430ba248986b904b8cffd3a6c5755d176ac877bd11b82c934225017\",\n                \"key_params\": {\n                    \"nonce\": \"e9705513ba4951fa7a0608d2\",\n                    \"tag\": \"931237af257b83c693ddb8f9a7eddaf0\"\n                },\n                \"n\": 32768,\n                \"r\": 8,\n                \"p\": 1,\n                \"salt\": \"27ea9ae53fa2f08a8dcd201615a8229422647b3058f9f36b08f9457e62888be1\",\n                \"repaired\": true\n            }\n        ],\n        \"params\": {\n            \"nonce\": \"095fd13dee336fa56b4634ff\",\n            \"tag\": \"5db2470edf2d12f82a89ae7f48ccd50c\"\n        }\n    },\n    \"db\": \"RtGfUrZ01nzRnvHjPJGyWjfa6shQ7NYwa491CgAWNBM8OeGZVIHhnDAVlVWNlSoq2V097p5Yq5m+SFl5g9nBBBQBNePQnj6CCvu1NfNtoA6R3hyp77gd+e+O2MRnOGH1Z1laV2Tl6p3q8IUHWgAJ36LbUxiCXmfh7bWm198uA4bgLwrEmo04MrqeYXggLuXrJrp6dUJQFD72dgoPbHijlSycY5GLel3ZbAXRsUHszd+xdywpj7\\/TYa4OYFel0M0QcCpsKA1LRQz365X9OXPJdTsmVyR4dJ6x5RIVeh39lAYKUf7T4w7BLC8taST5m4J\\/VXDueKbvg8R13bNWF0aRHUgeuI9BNzMZINJlzKFKNRknTaJ\\/1kEUU0sLkgcaVkX\\/DVTGG+pWi5MHijicrK0i4LHN3CUwV2\\/\\/ZNJCGXM5ErsKMOnJfma52gMdifPiXU317Klvc5oOZFYGnhbhJ2WtPIuqjdvnfuLat2JxA7Xx3LqquRWGL2113yjzVzGBDCVY6iIdedBEgH8CGD826\\/3R3m6dR5sfSggQ2SbtQA\\/DZNhLSNSU+bfNScVQvUWfR2Lf7Q\\/4FR\\/xATAQJ9IIBeL+w2ErLUPjURocFXup5YOBHxFdDjZ2FqhbAq4h3Zn\\/BJ57xUcYEA+YtP5uOP2lQwUh\\/0vFWizDVotzraO8tZiBZBsODyb69eJrXNwFbIjeUczY6wrJs1+676IilbCsmtoYvWEpUZF4hIi7TYAD+nyXX\\/olrkog9omWZk8R7hJ9KRDfckXEc\\/XSzWhk3Kmfa7pRNh9wYZsaR7VPZGZebQMuUKfRRci2qMsZOJvQsDBJvVze0xW9SqiySDgGyRX\\/DwzuaZEGZZriaLf6ox7LwY2Qi6QpYOYbAaEaXAesCR1DPxFfGKsUHVjF8hKA6ZBXDXdqM3Y+14naIOH9S7UzYn32botoVLOykSjnW6z6M0ZPkz3dwowMJiVQcyD7p+9p4J6f1S81pFS7DP+jF+PTyC3c3q\\/dwFhNdoG6iV9eQEAxjUi6MpzvFRsk9RsLcQqYgzJGmRjYeXlKH8k8tTu1A4puo6w3Daz8hZz9NafMgMsuqY0oKVLgdNqFz8yVMsxYfBW\\/oW56SuQyyVWyxXjXmbk1vpYCTL5kXvIZWoTmBRRDb0ay5S\\/dlD6z\\/WR45\\/C4AwcCE9m4Yf3zisRNa7AqWLVgkmJxFdfJxjiuPtUIK79s+lIJkyRENEqkvm809qIxDhkQzY8zcCt4oXCEbJUfSG4awBs1VvilJIwe6qi0bNtqXtAb5TctgxTh29A9oGlsRG4o8sHqA1mtjp5QiLWp5Hh6rOH95W6+fnBiOW+Iw0evBTduroWvx37HBTktJz79zGe0l3c0Y6VmiFvB7knmT2CrgP7woRkxGbXxdE9zMPQJM9ursD538MVDdD\\/0tdkxHxilt47f1DPo2CKUWU8Q1KMm1zLXfVO8BbGUWIv4YeDKHfMUL\\/HcStv5VJY+LbnOEjzGT4e1\\/avSQmqBL4G9XNkYmyMhC8tlLQcmMMH4bNfPOO3vi5Pb5E7XveSgxlOHs4F0+nqxnFOAu8494MEtx6u5+B7d8LI\\/DhEO5zTDwE+THiKej6vCsFxTZ519rm67HycOwRR4LKrwfDeUEK3X1PzryOD5zcv3PMcSBgZ8EWvTfZ9ygKP8BmRQRpydTbSt8Hj5fTUuajADCP0Ggw+6G7n+5FhExJNd+o9D8d4KgLPOe08M8InW7pLB389TWtSo4v3VNjcmmJNQ26wlPkhO\\/xBU1URFR0fXU3eCO+w++IMt\\/fOSqSpNF9bWElfWHIQ23ntxVke\\/hR9j\\/GG3tHGxYS5pL42sJF\\/Re\\/UlUJTGSQP6up2xVYs6gncQ0zACDOPjLQmQzYhz\\/hr8S6EjYfK++yLZmRTjEI7xT9u\\/B5YLyOQCYVTaF\\/pDEegjsehXM3qJBfsA+XY7F9TRsmM\\/MSVaPDkdIJ7zvL9xtaF6bXdZoZ6po3ml8uu41pSkNmMKgyEy5E0UQUTWMPLC8drUoQ\\/KWQnVIN6HUXGBjYy6aax\\/LYZaBcbZi97FHK0h+wsx3WN\\/uQozNkQjwGYE8fwYxRYh1RaFi5PkiCM505ib7e82Yuts0l+cBb6nG1IruDplg9BD\\/G9w4vVDePEikhcPyY\\/p7AZ4i7u\\/bL2YKlbE3HyJa+7dkbWJgGidtRZgu+Fdl2T\\/rrRJ4+lVaKPVKGKT7ItZdIeitIYUdRxCzrOf1ItZCC8BWa4PElDAjj2yDNmMYRpXJBe3gQHWs\\/H5SZgFuwsfCu23uzNRQYib8SuwIJQDvPiXo7m4oIySO8VyvemcExlbXSlbZbvwVxYavTVfcUpAXI6qlsg2jjk+JZahfKrWNC5COZPdVjdAXCoiKU+HBPmEFCwQv\\/7zlSBEiI2piyqd+MPwnP63RdGO+oXYid6hn4Nm8kcOhtRyvYm95p66jzGlEugsfxJCED7MTh3XShqa2tt4lFG25icllzTvIJboRkz5oIB4dZVS9+q2TgGUoX7UCpobD8WkHo\\/y0cpTuZr8vzXqx2fObxzPNoVgxJmp9E06G2bhMVHPpT17xbfq\\/KhJJn7k1S0sfXPG+SmYlX4U7zNSe1M7JXtLf3uVOLz7Ccjp3yvcdq8nRmVym3Zwsz+vv57FA2A0dy3Db97ypJa9HGaxnnYIZHHzep0gJCeeIKE9L32zGCoUg+cPu9B2lPEgIr64iGiuvKSRwNQpOBktM6qqjQntE0Me6mh426irFQ\\/3tcfH9a4lZEwwuU1X+lUBUWQp3n5Ej4BSJEs8E6H0EjBvyk69q3qjy5yi7ROVRis6y6S1v4er77RHQUf3phK5354VJHrp9pR926t5qngH5RVF4eljwtXDs3MkejADJ6stBHa\\/w7FcbUClO8U+S4Bidxb3mZCiZkUVTpbzvBfYAiQvAfdkMa49o3a5DXKsbXyUPrmr6fWRfM1fS0Ehp0lUv6BDj0yR13CLMpKDU4GfDrl8UEvwh7gwtBRkuaBFzyMtd3NeE7kIGf9vFs6MEl2dmMDFSDid7MdVSDVTlhaAtp+zsRejKW3OQr5n051FzkUsIFGty9AWOkwjZCbstHYCOtyJnsnXP1i9lRDFBgPpFgmDD+bzzg0g9AOAxzqTiLF7bb1jejfe5qVr5V9+7zLpwRLiYaLkNOmpsqvNMuYVwdqTp6nyoougdgBlvve3EG0k09sFKi2Ep9lq+QkS7zGre2jJDrqgdC08+V4PXHYkP3V3Zjgn1x6RfQ2PE+2zvk1GGEgzcNww3byoYw0Ra5qS5yftMy\\/2WahbA8fjUYvtmksFH8VjN3yasZt3sdQLWtv8qXxZscy+pCyjTdyxW+ddFnrWuqMIV3jbGMvngq6dL\\/n5+DumjbA1gmBJVOpmyEsc1iwHDS36cNnyi1htGFO\\/6\\/Va4YPYK7dG6LY387UoBUU9Q9ijrBrSGpzPWYmXBLZ8e1MMPfHIN1WsaTgYO9leg3MAJTjQFTFrQ5dguYpWhlm2sWJT45jrda4uWqduB+aQLzYRWhEDBFzPV3ZgIe0SB+7h04Vm0Pu\\/LDRvqaolpZ86CEm+zgjBOKeEGFwzTXxH\\/5pBoca1bZ6wvsbVZxJNBeH8\\/w==\"\n}";
const RFC_SHA1: string = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
const RFC_SHA256: string = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZA";
const RFC_SHA512: string = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQGEZDGNA";

function utf8(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}

export default function otpTest() {
  describe('OtpAndVault', () => {
    it('base32_matches_rfc4648', 0, () => {
      expect(base32Encode(utf8('1234567890'))).assertEqual('GEZDGNBVGY3TQOJQ');
      expect(base32Decode(RFC_SHA1).length).assertEqual(20);
      expect(base32Encode(base32Decode('4SJHB4GSD43FZBAI7C2HLRJGPQ'))).assertEqual('4SJHB4GSD43FZBAI7C2HLRJGPQ');
    });

    it('hex_and_base64_round_trip', 0, () => {
      const bytes = new Uint8Array([0, 1, 2, 253, 254, 255, 16, 32, 64]);
      expect(hexEncode(bytes)).assertEqual('000102fdfeff102040');
      expect(hexEncode(hexDecode('00ff10'))).assertEqual('00ff10');
      const b64 = base64Encode(bytes);
      expect(b64).assertEqual('AAEC/f7/ECBA');
      expect(base64Encode(base64Decode(b64))).assertEqual(b64);
    });

    it('hotp_matches_rfc4226', 0, () => {
      const secret = base32Decode(RFC_SHA1);
      const want: string[] = ['755224', '287082', '359152', '969429', '338314', '254676', '287922', '162583', '399871', '520489'];
      for (let i = 0; i < want.length; i++) {
        expect(hotpCode(secret, 'SHA1', 6, i)).assertEqual(want[i]);
      }
    });

    it('totp_matches_rfc6238', 0, () => {
      const s1 = base32Decode(RFC_SHA1);
      const s256 = base32Decode(RFC_SHA256);
      const s512 = base32Decode(RFC_SHA512);
      const times: number[] = [59, 1111111109, 1111111111, 1234567890, 2000000000, 20000000000];
      const wantSha1: string[] = ['94287082', '07081804', '14050471', '89005924', '69279037', '65353130'];
      const wantSha256: string[] = ['46119246', '68084774', '67062674', '91819424', '90698825', '77737706'];
      const wantSha512: string[] = ['90693936', '25091201', '99943326', '93441116', '38618901', '47863826'];
      for (let i = 0; i < times.length; i++) {
        expect(totpCode(s1, 'SHA1', 8, 30, times[i])).assertEqual(wantSha1[i]);
        expect(totpCode(s256, 'SHA256', 8, 30, times[i])).assertEqual(wantSha256[i]);
        expect(totpCode(s512, 'SHA512', 8, 30, times[i])).assertEqual(wantSha512[i]);
      }
    });

    it('steam_renders_its_alphabet', 0, () => {
      const secret = base32Decode(RFC_SHA1);
      expect(steamCode(secret, 'SHA1', 5, 30, 59)).assertEqual('PV9M4');
      expect(steamCode(secret, 'SHA1', 5, 30, 1111111109)).assertEqual('PY4YB');
      expect(steamCode(secret, 'SHA1', 5, 30, 1234567890)).assertEqual('VHHQY');
    });

    it('millis_till_rotation_is_the_window_left', 0, () => {
      expect(millisTillRotation(30, 0)).assertEqual(30000);
      expect(millisTillRotation(30, 1000)).assertEqual(29000);
      expect(millisTillRotation(30, 30000)).assertEqual(30000);
    });

    it('scrypt_matches_rfc7914', 0, () => {
      expect(hexEncode(scrypt(new Uint8Array(0), new Uint8Array(0), 16, 1, 1, 64))).assertEqual('77d6576238657b203b19ca42c18a0497f16b4844e3074ae8dfdffa3fede21442fcd0069ded0948f8326a753a0fc81f17e8d3e0fb2e0d3628cf35e20c38d18906');
    });

    it('scrypt_n1024_matches_scrypt_python', 0, () => {
      expect(hexEncode(scrypt(utf8('password'), utf8('NaCl'), 1024, 8, 1, 64))).assertEqual('27b418c674c769d12501fbb1f53bac32df6514c0f28d043872b148b348961a79057a6861cc3553246aa0ddb63bc074450b924022547a799538d603396835dd62');
    });

    // The app derives its keys with the native scrypt (libscrypt.so); the same RFC vectors pin it down,
    // and the last case holds Aegis' own parameters to what an unlock may take on the device.
    it('native_scrypt_matches_the_rfc_vectors', 0, () => {
      expect(hexEncode(scryptNative(new Uint8Array(0), new Uint8Array(0), 16, 1, 1, 64))).assertEqual('77d6576238657b203b19ca42c18a0497f16b4844e3074ae8dfdffa3fede21442fcd0069ded0948f8326a753a0fc81f17e8d3e0fb2e0d3628cf35e20c38d18906');
      expect(hexEncode(scryptNative(utf8('password'), utf8('NaCl'), 1024, 8, 1, 64))).assertEqual('27b418c674c769d12501fbb1f53bac32df6514c0f28d043872b148b348961a79057a6861cc3553246aa0ddb63bc074450b924022547a799538d603396835dd62');
      expect(hexEncode(scryptNative(utf8('pleaseletmein'), utf8('SodiumChloride'), 16384, 8, 1, 64))).assertEqual('7023bdcb3afd7348461c06cd81fd38ebfda8fbba904f8e3ea9b543f6545da1f2d5432955613f0fcf62d49705242a9af9e61e85dc0d651e40dfcf017b45575887');
    });

    it('native_scrypt_at_aegis_parameters_is_quick', 0, () => {
      const started: number = Date.now();
      // The salt of the original's own encrypted test vault, password `test`: the same key the ArkTS
      // implementation derives, and the one the vault below opens with.
      const key = scryptNative(utf8('test'), hexDecode('27ea9ae53fa2f08a8dcd201615a8229422647b3058f9f36b08f9457e62888be1'), 32768, 8, 1, 32);
      const took: number = Date.now() - started;
      // The port's one slow operation: a native derivation at N=2^15 must be well under the ~9 s the
      // ArkTS one took, or the unlock is the app's bottleneck.
      expect(took < 3000).assertTrue();
      expect(hexEncode(key)).assertEqual('228b205b4fc408d089f30c6f86e3b27af2beb9729389fd73a67b9cada9cf0bf1');
    });

    it('opens_the_originals_plain_vault', 0, () => {
      const file = parseVaultFile(PLAIN_VAULT);
      expect(file.encrypted).assertFalse();
      const db = parseVaultDb(file.dbRaw);
      expect(db.entries.length).assertEqual(7);
      expect(db.entries[0].name).assertEqual('Mason');
      expect(db.entries[0].issuer).assertEqual('Deno');
      expect(db.entries[0].secret).assertEqual('4SJHB4GSD43FZBAI7C2HLRJGPQ');
      expect(db.entries[0].type).assertEqual('totp');
      expect(db.entries[3].type).assertEqual('hotp');
      expect(db.entries[3].counter).assertEqual(1);
      expect(db.entries[6].type).assertEqual('steam');
      expect(db.entries[6].digits).assertEqual(5);
    });

    it('opens_the_originals_encrypted_vault_with_its_password', 0, () => {
      const file = parseVaultFile(ENCRYPTED_VAULT);
      expect(file.encrypted).assertTrue();
      expect(file.slots.length).assertEqual(1);
      expect(file.slots[0].n).assertEqual(32768);
      expect(file.slots[0].r).assertEqual(8);
      expect(file.slots[0].p).assertEqual(1);
      const key = unlockSlot(file.slots[0], 'test');
      expect(key !== null).assertTrue();
      const db = parseVaultDb(decryptVaultDb(file, key!));
      expect(db.entries.length).assertEqual(7);
      expect(db.entries[1].issuer).assertEqual('SPDX');
      expect(db.entries[1].algo).assertEqual('SHA256');
      expect(db.entries[1].digits).assertEqual(7);
      expect(db.entries[1].period).assertEqual(20);
      expect(db.entries[5].counter).assertEqual(10300);
    });

    it('writes_a_vault_the_original_reads_back', 0, () => {
      const db = parseVaultDb(parseVaultFile(PLAIN_VAULT).dbRaw);
      const master = new Uint8Array(32);
      for (let i = 0; i < 32; i++) {
        master[i] = i;
      }
      const slot = createPasswordSlot('test', master, '11111111-2222-3333-4444-555555555555', 1024);
      const text = buildVaultFile(serializeVaultDb(db), [slot], master);
      const file = parseVaultFile(text);
      expect(file.encrypted).assertTrue();
      const key = unlockSlot(file.slots[0], 'test');
      expect(key !== null).assertTrue();
      expect(hexEncode(key!)).assertEqual(hexEncode(master));
      const back = parseVaultDb(decryptVaultDb(file, key!));
      expect(back.entries.length).assertEqual(7);
      expect(back.entries[2].issuer).assertEqual('Airbnb');
      expect(back.entries[2].secret).assertEqual('7ELGJSGXNCCTV3O6LKJWYFV2RA');
      expect(entryCode(back.entries[0], 59 * 1000)).assertEqual('526156');
    });
  })
}
