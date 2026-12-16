/**
 * scrypt in a task pool's worker. It runs the native library (libscrypt.so) and falls back to the ArkTS
 * implementation when that library cannot be reached (a local test run), so the vault always opens.
 *
 * Whichever it takes, it does not run on the UI thread: at Aegis' parameters the ArkTS one takes about a
 * second even native, and on the UI thread the system kills the app (APP_INPUT_BLOCK).
 */
import { hilog } from '@kit.PerformanceAnalysisKit';
import { scrypt } from './Scrypt';
import { scryptNative } from './NativeScrypt';

@Concurrent
export function scryptConcurrent(password: ArrayBuffer, salt: ArrayBuffer, n: number, r: number, p: number, dkLen: number): ArrayBuffer {
  let out: Uint8Array;
  try {
    out = scryptNative(new Uint8Array(password), new Uint8Array(salt), n, r, p, dkLen);
  } catch (e) {
    // A concurrent function may use only its own locals and what the module imports, so the domain and
    // tag are literals here rather than the constants beside them.
    hilog.error(0x0000, 'Scrypt', 'the native scrypt is unavailable, falling back to ArkTS: %{public}s', JSON.stringify(e));
    out = scrypt(new Uint8Array(password), new Uint8Array(salt), n, r, p, dkLen);
  }
  const copy = new ArrayBuffer(out.length);
  new Uint8Array(copy).set(out);
  return copy;
}
