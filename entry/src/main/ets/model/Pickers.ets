/**
 * The system's document picker and the file I/O behind it: what the import reads and the export
 * writes. The picker is the platform's own screen (`@kit.CoreFileKit`), so nothing of it is drawn here.
 */

import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'Pickers';

/** Let the user pick a file to read; the URI, or '' when they cancelled. */
export async function pickFileToRead(context: common.Context): Promise<string> {
  const options = new picker.DocumentSelectOptions();
  options.maxSelectNumber = 1;
  options.fileSuffixFilters = [
    context.resourceManager.getStringByNameSync('picker_filter_aegis'),
    context.resourceManager.getStringByNameSync('picker_filter_all'),
  ];
  const viewPicker = new picker.DocumentViewPicker(context);
  try {
    const uris = await viewPicker.select(options);
    return uris.length > 0 ? uris[0] : '';
  } catch (e) {
    hilog.warn(DOMAIN, TAG, 'the file picker returned nothing: %{public}s', JSON.stringify(e));
    return '';
  }
}

/** Let the user pick where a file goes and what it is called; the URI, or '' when they cancelled. */
export async function pickFileToWrite(context: common.Context, name: string): Promise<string> {
  const options = new picker.DocumentSaveOptions();
  options.newFileNames = [name];
  options.fileSuffixChoices = ['.json', '.txt'];
  const viewPicker = new picker.DocumentViewPicker(context);
  try {
    const uris = await viewPicker.save(options);
    return uris.length > 0 ? uris[0] : '';
  } catch (e) {
    hilog.warn(DOMAIN, TAG, 'the save picker returned nothing: %{public}s', JSON.stringify(e));
    return '';
  }
}

/** Let the user pick an image to read (the scanner's "Scan from image"); the URI, or '' when they cancelled. */
export async function pickImageToRead(context: common.Context): Promise<string> {
  const options = new picker.DocumentSelectOptions();
  options.maxSelectNumber = 1;
  options.fileSuffixFilters = [context.resourceManager.getStringByNameSync('picker_filter_images')];
  const viewPicker = new picker.DocumentViewPicker(context);
  try {
    const uris = await viewPicker.select(options);
    return uris.length > 0 ? uris[0] : '';
  } catch (e) {
    hilog.warn(DOMAIN, TAG, 'the image picker returned nothing: %{public}s', JSON.stringify(e));
    return '';
  }
}

/** The bytes of a file the user picked. Throws when it cannot be read. */
export function readBinaryFile(uri: string): Uint8Array {
  const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  try {
    const stat = fs.statSync(file.fd);
    const buffer = new ArrayBuffer(stat.size);
    fs.readSync(file.fd, buffer);
    return new Uint8Array(buffer);
  } finally {
    fs.closeSync(file);
  }
}

/** The text of a file the user picked. Throws when it cannot be read. */
export function readTextFile(uri: string): string {
  const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  try {
    const stat = fs.statSync(file.fd);
    const buffer = new ArrayBuffer(stat.size);
    fs.readSync(file.fd, buffer);
    return new util.TextDecoder().decodeToString(new Uint8Array(buffer));
  } finally {
    fs.closeSync(file);
  }
}

/** Write `text` where the user chose. Throws when it cannot be written. */
export function writeTextFile(uri: string, text: string): void {
  const file = fs.openSync(uri, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
  try {
    fs.writeSync(file.fd, text);
  } finally {
    fs.closeSync(file);
  }
}
