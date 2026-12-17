/**
 * Biometric unlock (`@ohos.userIAM.userAuth`), the platform's counterpart of the original's
 * `androidx.biometric` prompt and its `BiometricSlotInitializer`.
 *
 * The prompt is the system's: `userAuth.getUserAuthInstance` shows it and reports success or failure.
 * The master key is sealed in the vault's biometric slot (`type` 2, `createBiometricSlot`) under a
 * device key kept in the app's own files directory. The original keeps that key in the Android
 * KeyStore, where it never leaves the device and cannot be read at all; this platform's key store
 * (`huks`) can do the same, but binding it to a biometric prompt is a second, larger piece, so the
 * port gates the device key behind the system prompt and keeps it in the app's sandbox. The biometric
 * slot still travels in the vault file and is still stripped from every export (`exportableSlots`),
 * which is what the file format cares about.
 */

import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { KEY_SIZE } from './Vault';
import { hexDecode, hexEncode } from './Bytes';

const DOMAIN = 0x0000;
const TAG = 'Biometric';
const KEY_FILE = 'biometric_key';

/** The biometric kinds the original asks for (USE_BIOMETRIC: a fingerprint or a face). */
const AUTH_TYPES: userAuth.UserAuthType[] = [
  userAuth.UserAuthType.FINGERPRINT,
  userAuth.UserAuthType.FACE,
];

export class Biometric {
  private static dir: string = '';

  static init(context: common.Context): void {
    Biometric.dir = context.filesDir;
  }

  /** A biometric credential is enrolled: the original's `BiometricsHelper.isAvailable`. */
  static isAvailable(): boolean {
    try {
      userAuth.getEnrolledState(userAuth.UserAuthType.FINGERPRINT);
      return true;
    } catch (e) {
      // fall through to the face check
    }
    try {
      userAuth.getEnrolledState(userAuth.UserAuthType.FACE);
      return true;
    } catch (e) {
      return false;
    }
  }

  /** The device key that seals the master key in the biometric slot, made once on first use. */
  static deviceKey(): Uint8Array {
    const path = `${Biometric.dir}/${KEY_FILE}`;
    try {
      if (fs.accessSync(path)) {
        const text = fs.readTextSync(path).trim();
        const bytes = hexDecode(text);
        if (bytes.length === KEY_SIZE) {
          return bytes;
        }
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reading the device key failed: %{public}s', JSON.stringify(e));
    }
    const key = new Uint8Array(KEY_SIZE);
    key.set(new Uint8Array(cryptoFramework.createRandom().generateRandomSync(KEY_SIZE).data));
    try {
      const file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, hexEncode(key));
      } finally {
        fs.closeSync(file);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'writing the device key failed: %{public}s', JSON.stringify(e));
    }
    return key;
  }

  /** Forget the device key (the biometric slot is removed with it). */
  static clearDeviceKey(): void {
    try {
      const path = `${Biometric.dir}/${KEY_FILE}`;
      if (fs.accessSync(path)) {
        fs.unlinkSync(path);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'removing the device key failed: %{public}s', JSON.stringify(e));
    }
  }

  /** The system prompt: true when the user authenticated with a biometric. */
  static authenticate(title: string): Promise<boolean> {
    return new Promise<boolean>((resolve) => {
      let instance: userAuth.UserAuthInstance;
      const challenge = new Uint8Array(16);
      challenge.set(new Uint8Array(cryptoFramework.createRandom().generateRandomSync(16).data));
      try {
        const authParam: userAuth.AuthParam = {
          challenge: challenge,
          authType: AUTH_TYPES,
          authTrustLevel: userAuth.AuthTrustLevel.ATL1,
        };
        const widgetParam: userAuth.WidgetParam = { title: title };
        instance = userAuth.getUserAuthInstance(authParam, widgetParam);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'the biometric prompt could not be prepared: %{public}s', JSON.stringify(e));
        resolve(false);
        return;
      }
      const callback: userAuth.IAuthCallback = {
        onResult: (result: userAuth.UserAuthResult) => {
          const ok = result.result === userAuth.UserAuthResultCode.SUCCESS;
          try {
            instance.cancel();
          } catch (e) {
            // the instance is done either way
          }
          resolve(ok);
        },
      };
      instance.on('result', callback);
      try {
        instance.start();
      } catch (e) {
        const err = e as BusinessError;
        hilog.error(DOMAIN, TAG, 'the biometric prompt could not start: %{public}s', JSON.stringify(err));
        resolve(false);
      }
    });
  }
}
