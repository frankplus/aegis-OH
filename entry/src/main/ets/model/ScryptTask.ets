/**
 * scrypt in a task pool's worker. At Aegis' parameters (N=2^15, r=8) it takes about a second on the
 * device, which is far past the main thread's block budget, so it never runs on the UI thread.
 */
import { scrypt } from './Scrypt';

@Concurrent
export function scryptConcurrent(password: ArrayBuffer, salt: ArrayBuffer, n: number, r: number, p: number, dkLen: number): ArrayBuffer {
  const out = scrypt(new Uint8Array(password), new Uint8Array(salt), n, r, p, dkLen);
  const copy = new ArrayBuffer(out.length);
  new Uint8Array(copy).set(out);
  return copy;
}
