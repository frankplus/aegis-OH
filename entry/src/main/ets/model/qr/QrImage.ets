/**
 * The image side of scanning: an image file's pixels as the 8-bit grayscale the decoder reads, and the
 * whole path from the URI of a picture to the text of the QR symbol in it.
 */

import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { decodeQrImage } from './QrDecode';

const DOMAIN = 0x0000;
const TAG = 'QrImage';

/** The RGBA buffer of a decoded image as 8-bit grayscale, row-major. */
export function grayFromRgba(rgba: Uint8Array, width: number, height: number): Uint8Array {
  const pixels = width * height;
  const out = new Uint8Array(pixels);
  for (let i = 0; i < pixels; i++) {
    const at = i * 4;
    // Rec. 601 luma, which is what a threshold wants: the channels a symbol's ink and paper differ in.
    out[i] = Math.round((rgba[at] * 299 + rgba[at + 1] * 587 + rgba[at + 2] * 114) / 1000);
  }
  return out;
}

/** Read the image at `uri` and decode a QR symbol out of it. null when there is none. */
export async function decodeQrFromImageUri(uri: string): Promise<string | null> {
  // The picker hands out a `file://docs/...` URI, which the image framework does not open (it takes the
  // app's own sandbox paths); fileIo opens it, and the framework reads the same picture from the file
  // descriptor. The descriptor stays open until the pixels have been read.
  let file: fs.File | null = null;
  try {
    file = await fs.open(uri, fs.OpenMode.READ_ONLY);
  } catch (e) {
    hilog.warn(DOMAIN, TAG, 'the image could not be opened: %{public}s', JSON.stringify(e));
    return null;
  }
  let source: image.ImageSource | null = null;
  try {
    source = image.createImageSource(file.fd);
    const info = await source.getImageInfo();
    const width = info.size.width;
    const height = info.size.height;
    if (width <= 0 || height <= 0) {
      hilog.warn(DOMAIN, TAG, 'the image has no size');
      return null;
    }
    const options: image.DecodingOptions = { desiredPixelFormat: image.PixelMapFormat.RGBA_8888 };
    const pixelMap = await source.createPixelMap(options);
    let rowBytes: number;
    let buffer: ArrayBuffer;
    try {
      rowBytes = pixelMap.getBytesNumberPerRow();
      buffer = new ArrayBuffer(rowBytes * height);
      await pixelMap.readPixelsToBuffer(buffer);
    } finally {
      try {
        await pixelMap.release();
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'releasing the pixels failed: %{public}s', JSON.stringify(e));
      }
    }
    const bytes = new Uint8Array(buffer);
    let gray: Uint8Array;
    if (rowBytes === width * 4) {
      gray = grayFromRgba(bytes, width, height);
    } else {
      // The rows are padded; take the pixels only.
      const packed = new Uint8Array(width * height * 4);
      for (let y = 0; y < height; y++) {
        packed.set(bytes.subarray(y * rowBytes, y * rowBytes + width * 4), y * width * 4);
      }
      gray = grayFromRgba(packed, width, height);
    }
    const text = decodeQrImage(gray, width, height);
    if (text === null) {
      hilog.info(DOMAIN, TAG, 'no QR symbol in the image (%{public}dx%{public}d)', width, height);
    }
    return text;
  } catch (e) {
    hilog.warn(DOMAIN, TAG, 'reading the image failed: %{public}s', JSON.stringify(e));
    return null;
  } finally {
    if (source !== null) {
      try {
        await source.release();
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'releasing the image failed: %{public}s', JSON.stringify(e));
      }
    }
    try {
      await fs.close(file);
    } catch (e) {
      // already closed
    }
  }
}
