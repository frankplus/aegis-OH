/**
 * QR code decoding (ISO/IEC 18004): the module-level reader and the image pipeline that finds a symbol
 * in a photo of one.
 *
 * `decodeQrMatrix` takes the modules of a symbol somebody else drew — the mask and the error correction
 * level come from the format information, the codewords are read in the standard's order, the blocks are
 * error corrected and the bit stream is parsed (numeric, alphanumeric and byte segments; ECI is skipped).
 * `decodeQrImage` binarizes an 8-bit grayscale image, locates the three finder patterns, samples the grid
 * through a perspective transform and hands the result to `decodeQrMatrix`.
 */

import { qrVersionInfo, qrFixedModules, maskBit, QrVersionInfo } from './QrEncode';

/** The format information's mask, XORed into both copies. */
const FORMAT_MASK = 0x5412;
/** How far a read format or version value may be from a valid one. */
const MAX_BCH_DISTANCE = 3;
const FORMAT_POSITIONS: number[][] = [
  [0, 8], [1, 8], [2, 8], [3, 8], [4, 8], [5, 8], [7, 8], [8, 8],
  [8, 7], [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0]];
const ALPHANUMERIC = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:';

// ---- GF(256), the field Reed-Solomon works in --------------------------------

const GF_EXP: number[] = [];
const GF_LOG: number[] = [];
let gfReady = false;

function gfInit(): void {
  if (gfReady) {
    return;
  }
  let x = 1;
  for (let i = 0; i < 255; i++) {
    GF_EXP[i] = x;
    GF_LOG[x] = i;
    x <<= 1;
    if ((x & 0x100) !== 0) {
      x ^= 0x11d;
    }
  }
  for (let i = 255; i < 512; i++) {
    GF_EXP[i] = GF_EXP[i - 255];
  }
  gfReady = true;
}

function gfExp(power: number): number {
  return GF_EXP[((power % 255) + 255) % 255];
}

function gfMul(a: number, b: number): number {
  if (a === 0 || b === 0) {
    return 0;
  }
  return GF_EXP[GF_LOG[a] + GF_LOG[b]];
}

function gfInv(a: number): number {
  return GF_EXP[255 - GF_LOG[a]];
}

/** The polynomial with `coefficients[i]` the coefficient of x^(n-1-i), evaluated at x. */
function polyEval(coefficients: Uint8Array, x: number): number {
  let value = 0;
  for (let i = 0; i < coefficients.length; i++) {
    value = gfMul(value, x) ^ coefficients[i];
  }
  return value;
}

/** The polynomial with `coefficients[i]` the coefficient of x^i, evaluated at x. */
function polyEvalAscending(coefficients: number[], x: number): number {
  let value = 0;
  for (let i = coefficients.length - 1; i >= 0; i--) {
    value = gfMul(value, x) ^ coefficients[i];
  }
  return value;
}

function popcount(value: number): number {
  let v = value;
  let count = 0;
  while (v !== 0) {
    count += v & 1;
    v >>= 1;
  }
  return count;
}

/**
 * The error locator polynomial of the syndromes, by Berlekamp-Massey: `locator[i]` is the coefficient
 * of x^i, `locator[0]` is 1. Empty when there are more errors than the block can carry.
 */
function berlekampMassey(syndromes: number[]): number[] {
  let locator: number[] = [1];
  let previous: number[] = [1];
  let degree = 0;
  let shift = 1;
  let lastDiscrepancy = 1;
  for (let i = 0; i < syndromes.length; i++) {
    let discrepancy = syndromes[i];
    for (let j = 1; j <= degree; j++) {
      if (j < locator.length) {
        discrepancy ^= gfMul(locator[j], syndromes[i - j]);
      }
    }
    if (discrepancy === 0) {
      shift++;
      continue;
    }
    const scale = gfMul(discrepancy, gfInv(lastDiscrepancy));
    const scaled: number[] = [];
    for (let j = 0; j < shift; j++) {
      scaled.push(0);
    }
    for (let j = 0; j < previous.length; j++) {
      scaled.push(gfMul(previous[j], scale));
    }
    const next: number[] = [];
    for (let j = 0; j < Math.max(locator.length, scaled.length); j++) {
      const a = j < locator.length ? locator[j] : 0;
      const b = j < scaled.length ? scaled[j] : 0;
      next.push(a ^ b);
    }
    if (2 * degree <= i) {
      const old = locator;
      locator = next;
      previous = old;
      degree = i + 1 - degree;
      lastDiscrepancy = discrepancy;
      shift = 1;
    } else {
      locator = next;
      shift++;
    }
  }
  while (locator.length > 1 && locator[locator.length - 1] === 0) {
    locator.pop();
  }
  return locator;
}

/**
 * Correct up to `ecCount / 2` errors in one block and return its data codewords, or null when it
 * cannot be read.
 */
function correctBlock(received: Uint8Array, ecCount: number): Uint8Array | null {
  gfInit();
  const dataCount = received.length - ecCount;
  const syndromes: number[] = [];
  let clean = true;
  for (let i = 0; i < ecCount; i++) {
    const s = polyEval(received, gfExp(i));
    syndromes.push(s);
    if (s !== 0) {
      clean = false;
    }
  }
  if (clean) {
    return received.slice(0, dataCount);
  }
  const locator = berlekampMassey(syndromes);
  const errors = locator.length - 1;
  if (errors === 0 || errors * 2 > ecCount) {
    return null;
  }
  // Chien search: the position of every error, from the end of the block.
  const positions: number[] = [];
  const locators: number[] = [];
  for (let position = 0; position < received.length; position++) {
    const x = gfExp(received.length - 1 - position);
    if (polyEvalAscending(locator, gfInv(x)) === 0) {
      positions.push(position);
      locators.push(x);
    }
  }
  if (positions.length !== errors) {
    return null;
  }
  // Forney: the error evaluator and the magnitude of each error.
  const evaluator: number[] = [];
  for (let j = 0; j < ecCount; j++) {
    let value = 0;
    for (let i = 0; i <= j && i < syndromes.length; i++) {
      const coefficient = j - i < locator.length ? locator[j - i] : 0;
      value ^= gfMul(syndromes[i], coefficient);
    }
    evaluator.push(value);
  }
  const corrected = new Uint8Array(received.length);
  corrected.set(received);
  for (let k = 0; k < positions.length; k++) {
    let denominator = 1;
    for (let m = 0; m < positions.length; m++) {
      if (m !== k) {
        denominator = gfMul(denominator, 1 ^ gfMul(locators[m], gfInv(locators[k])));
      }
    }
    if (denominator === 0) {
      return null;
    }
    const magnitude = gfMul(polyEvalAscending(evaluator, gfInv(locators[k])), gfInv(denominator));
    corrected[positions[k]] ^= magnitude;
  }
  for (let i = 0; i < ecCount; i++) {
    if (polyEval(corrected, gfExp(i)) !== 0) {
      return null;
    }
  }
  return corrected.slice(0, dataCount);
}

// ---- reading a symbol's modules ---------------------------------------------

/** The 15 bits of one copy of the format information, least significant bit first. */
function readFormatRaw(modules: boolean[], size: number, copy: number): number {
  let value = 0;
  for (let i = 0; i < 15; i++) {
    let row: number;
    let col: number;
    if (copy === 1) {
      row = FORMAT_POSITIONS[i][0];
      col = FORMAT_POSITIONS[i][1];
    } else if (i < 8) {
      row = 8;
      col = size - 1 - i;
    } else {
      row = size - 15 + i;
      col = 8;
    }
    if (modules[row * size + col]) {
      value |= 1 << i;
    }
  }
  return value;
}

/** The nearest of the 32 valid format values, or -1 when it is more than three bits away. */
function nearestFormat(value: number): number {
  let best = -1;
  let bestDistance = MAX_BCH_DISTANCE + 1;
  for (let level = 0; level < 4; level++) {
    for (let mask = 0; mask < 8; mask++) {
      const candidate = formatValue(level, mask);
      const distance = popcount(value ^ candidate);
      if (distance < bestDistance) {
        bestDistance = distance;
        best = (level << 3) | mask;
      }
    }
  }
  return bestDistance <= MAX_BCH_DISTANCE ? best : -1;
}

/** The 15-bit format value of a level and mask, the standard's BCH code XORed with 0x5412. */
function formatValue(level: number, mask: number): number {
  const data = (level << 3) | mask;
  let remainder = data << 10;
  for (let i = 14; i >= 10; i--) {
    if (((remainder >> i) & 1) !== 0) {
      remainder ^= 0x537 << (i - 10);
    }
  }
  return ((data << 10) | remainder) ^ FORMAT_MASK;
}

/** The 18-bit version value of a version, the standard's BCH code. */
function versionValue(version: number): number {
  let remainder = version << 12;
  for (let i = 17; i >= 12; i--) {
    if (((remainder >> i) & 1) !== 0) {
      remainder ^= 0x1f25 << (i - 12);
    }
  }
  return (version << 12) | remainder;
}

/** The level and mask the format information holds, or -1 when neither copy can be read. */
function readFormatInfo(modules: boolean[], size: number): number {
  const raw1 = readFormatRaw(modules, size, 1);
  const raw2 = readFormatRaw(modules, size, 2);
  let result = nearestFormat(raw1 ^ FORMAT_MASK);
  let distance = result < 0 ? MAX_BCH_DISTANCE + 1 : popcount((raw1 ^ FORMAT_MASK) ^ formatValue(result >> 3, result & 7));
  const second = nearestFormat(raw2 ^ FORMAT_MASK);
  if (second >= 0) {
    const secondDistance = popcount((raw2 ^ FORMAT_MASK) ^ formatValue(second >> 3, second & 7));
    if (result < 0 || secondDistance < distance) {
      result = second;
      distance = secondDistance;
    }
  }
  if (result >= 0) {
    return result;
  }
  // Some writers leave the format information unmasked; the standard's own readers take those too.
  result = nearestFormat(raw1);
  if (result >= 0) {
    return result;
  }
  return nearestFormat(raw2);
}

/** The version the version information holds, or -1 when it cannot be read. */
function readVersionInfo(modules: boolean[], size: number): number {
  let value = 0;
  for (let j = 5; j >= 0; j--) {
    for (let i = size - 9; i >= size - 11; i--) {
      value = (value << 1) | (modules[j * size + i] ? 1 : 0);
    }
  }
  let best = -1;
  let bestDistance = MAX_BCH_DISTANCE + 1;
  for (let version = 7; version <= 40; version++) {
    const distance = popcount(value ^ versionValue(version));
    if (distance < bestDistance) {
      bestDistance = distance;
      best = version;
    }
  }
  return bestDistance <= MAX_BCH_DISTANCE ? best : -1;
}

/** The codewords the symbol carries, unmasked and in the standard's reading order. */
function readCodewords(modules: boolean[], size: number, version: number, mask: number, count: number): Uint8Array {
  const fixed = qrFixedModules(version);
  const out = new Uint8Array(count);
  let bit = 0;
  let col = size - 1;
  let up = true;
  while (col > 0) {
    if (col === 6) {
      col--;
    }
    for (let step = 0; step < size; step++) {
      const row = up ? size - 1 - step : step;
      for (let i = 0; i < 2; i++) {
        const c = col - i;
        if (fixed[row * size + c]) {
          continue;
        }
        if (bit < count * 8) {
          if (modules[row * size + c] !== maskBit(mask, row, c)) {
            out[bit >> 3] |= 1 << (7 - (bit & 7));
          }
        }
        bit++;
      }
    }
    up = !up;
    col -= 2;
  }
  return out;
}

/** The blocks un-interleaved, error corrected and put back in order; null when a block cannot be read. */
function correctAndDeinterleave(codewords: Uint8Array, info: QrVersionInfo): Uint8Array | null {
  const blocks = info.blockDataCodewords.length;
  const ecLength = info.ecCodewordsPerBlock;
  const dataBlocks: Uint8Array[] = [];
  const ecBlocks: Uint8Array[] = [];
  let longest = 0;
  for (let b = 0; b < blocks; b++) {
    dataBlocks.push(new Uint8Array(info.blockDataCodewords[b]));
    ecBlocks.push(new Uint8Array(ecLength));
    if (info.blockDataCodewords[b] > longest) {
      longest = info.blockDataCodewords[b];
    }
  }
  let at = 0;
  for (let i = 0; i < longest; i++) {
    for (let b = 0; b < blocks; b++) {
      if (i < dataBlocks[b].length) {
        dataBlocks[b][i] = codewords[at++];
      }
    }
  }
  for (let i = 0; i < ecLength; i++) {
    for (let b = 0; b < blocks; b++) {
      ecBlocks[b][i] = codewords[at++];
    }
  }
  const out = new Uint8Array(info.totalDataCodewords);
  let written = 0;
  for (let b = 0; b < blocks; b++) {
    const block = new Uint8Array(dataBlocks[b].length + ecLength);
    block.set(dataBlocks[b]);
    block.set(ecBlocks[b], dataBlocks[b].length);
    const corrected = correctBlock(block, ecLength);
    if (corrected === null) {
      return null;
    }
    out.set(corrected, written);
    written += corrected.length;
  }
  return out;
}

// ---- the data bit stream ----------------------------------------------------

/** Reads bits most significant first out of the data codewords; -1 when there are not enough. */
class BitSource {
  bytes: Uint8Array;
  offset: number = 0;

  constructor(bytes: Uint8Array) {
    this.bytes = bytes;
  }

  available(): number {
    return this.bytes.length * 8 - this.offset;
  }

  read(count: number): number {
    if (count > this.available()) {
      return -1;
    }
    let value = 0;
    for (let i = 0; i < count; i++) {
      const bit = (this.bytes[this.offset >> 3] >> (7 - (this.offset & 7))) & 1;
      value = (value << 1) | bit;
      this.offset++;
    }
    return value;
  }
}

/** UTF-8 to a string, or null on a sequence that is not one. */
function utf8Decode(bytes: Uint8Array): string | null {
  let out = '';
  let i = 0;
  while (i < bytes.length) {
    const first = bytes[i];
    let code = 0;
    let extra = 0;
    if (first < 0x80) {
      code = first;
    } else if ((first & 0xe0) === 0xc0) {
      code = first & 0x1f;
      extra = 1;
    } else if ((first & 0xf0) === 0xe0) {
      code = first & 0x0f;
      extra = 2;
    } else if ((first & 0xf8) === 0xf0) {
      code = first & 0x07;
      extra = 3;
    } else {
      return null;
    }
    if (i + extra >= bytes.length) {
      return null;
    }
    for (let k = 1; k <= extra; k++) {
      const next = bytes[i + k];
      if ((next & 0xc0) !== 0x80) {
        return null;
      }
      code = (code << 6) | (next & 0x3f);
    }
    i += extra + 1;
    if (code > 0x10ffff) {
      return null;
    }
    if (code >= 0x10000) {
      const value = code - 0x10000;
      out += String.fromCharCode(0xd800 + (value >> 10), 0xdc00 + (value & 0x3ff));
    } else {
      out += String.fromCharCode(code);
    }
  }
  return out;
}

function numericCountBits(version: number): number {
  if (version <= 9) {
    return 10;
  }
  return version <= 26 ? 12 : 14;
}

function alphanumericCountBits(version: number): number {
  if (version <= 9) {
    return 9;
  }
  return version <= 26 ? 11 : 13;
}

function byteCountBits(version: number): number {
  return version <= 9 ? 8 : 16;
}

function pad(value: number, digits: number): string {
  let text = `${value}`;
  while (text.length < digits) {
    text = '0' + text;
  }
  return text;
}

/** The text of the data codewords, or null on a segment the standard does not allow. */
function parseData(data: Uint8Array, version: number): string | null {
  const source = new BitSource(data);
  let result = '';
  while (source.available() >= 4) {
    const mode = source.read(4);
    if (mode === 0) { // terminator
      break;
    }
    if (mode === 0x7) { // ECI: read the designator and carry on
      const first = source.read(8);
      if (first < 0) {
        return null;
      }
      if ((first & 0x80) === 0) {
        continue;
      }
      if ((first & 0xc0) === 0x80) {
        if (source.read(8) < 0) {
          return null;
        }
        continue;
      }
      if ((first & 0xe0) === 0xc0) {
        if (source.read(16) < 0) {
          return null;
        }
        continue;
      }
      return null;
    }
    if (mode === 0x1) {
      const text = parseNumeric(source, version);
      if (text === null) {
        return null;
      }
      result += text;
      continue;
    }
    if (mode === 0x2) {
      const text = parseAlphanumeric(source, version);
      if (text === null) {
        return null;
      }
      result += text;
      continue;
    }
    if (mode === 0x4) {
      const text = parseBytes(source, version);
      if (text === null) {
        return null;
      }
      result += text;
      continue;
    }
    return null; // kanji, structured append and the rest are not read here
  }
  return result;
}

function parseNumeric(source: BitSource, version: number): string | null {
  const count = source.read(numericCountBits(version));
  if (count < 0) {
    return null;
  }
  let result = '';
  let left = count;
  while (left >= 3) {
    const value = source.read(10);
    if (value < 0 || value > 999) {
      return null;
    }
    result += pad(value, 3);
    left -= 3;
  }
  if (left === 2) {
    const value = source.read(7);
    if (value < 0 || value > 99) {
      return null;
    }
    result += pad(value, 2);
  } else if (left === 1) {
    const value = source.read(4);
    if (value < 0 || value > 9) {
      return null;
    }
    result += `${value}`;
  }
  return result;
}

function parseAlphanumeric(source: BitSource, version: number): string | null {
  const count = source.read(alphanumericCountBits(version));
  if (count < 0) {
    return null;
  }
  let result = '';
  let left = count;
  while (left >= 2) {
    const value = source.read(11);
    if (value < 0 || value >= 45 * 45) {
      return null;
    }
    result += ALPHANUMERIC.charAt(Math.floor(value / 45));
    result += ALPHANUMERIC.charAt(value % 45);
    left -= 2;
  }
  if (left === 1) {
    const value = source.read(6);
    if (value < 0 || value >= 45) {
      return null;
    }
    result += ALPHANUMERIC.charAt(value);
  }
  return result;
}

function parseBytes(source: BitSource, version: number): string | null {
  const count = source.read(byteCountBits(version));
  if (count < 0) {
    return null;
  }
  const bytes = new Uint8Array(count);
  for (let i = 0; i < count; i++) {
    const value = source.read(8);
    if (value < 0) {
      return null;
    }
    bytes[i] = value;
  }
  return utf8Decode(bytes);
}

/** Decode a QR symbol whose modules are already known (row-major, dark = true). Returns the text, or null. */
export function decodeQrMatrix(modules: boolean[], size: number): string | null {
  if (size < 21 || size > 177 || (size - 17) % 4 !== 0 || modules.length < size * size) {
    return null;
  }
  const version = (size - 17) / 4;
  const format = readFormatInfo(modules, size);
  if (format < 0) {
    return null;
  }
  if (version >= 7) {
    const readVersion = readVersionInfo(modules, size);
    if (readVersion >= 0 && readVersion !== version) {
      return null;
    }
  }
  const info = qrVersionInfo(version, format >> 3);
  if (info === null) {
    return null;
  }
  const total = info.totalDataCodewords + info.ecCodewordsPerBlock * info.blockDataCodewords.length;
  const codewords = readCodewords(modules, size, version, format & 7, total);
  const data = correctAndDeinterleave(codewords, info);
  if (data === null) {
    return null;
  }
  return parseData(data, version);
}

// ---- finding a symbol in an image -------------------------------------------

/** A black and white image: `dark[y * width + x]` is true for a dark pixel. */
class BinaryImage {
  width: number = 0;
  height: number = 0;
  dark: boolean[] = [];

  isDark(x: number, y: number): boolean {
    if (x < 0 || y < 0 || x >= this.width || y >= this.height) {
      return false;
    }
    return this.dark[y * this.width + x];
  }
}

/** One finder pattern's centre in pixels and the module size the run lengths give. */
class FinderPoint {
  x: number = 0;
  y: number = 0;
  moduleSize: number = 0;
  count: number = 0;
}

/** The runs of one row or column: their first and last index and whether they are dark. */
class RunScan {
  starts: number[] = [];
  ends: number[] = [];
  darks: boolean[] = [];
}

/** Otsu's threshold: the grey level that separates the image's two populations best. */
function otsuThreshold(gray: Uint8Array, pixels: number): number {
  const histogram: number[] = [];
  for (let i = 0; i < 256; i++) {
    histogram.push(0);
  }
  for (let i = 0; i < pixels; i++) {
    histogram[gray[i]]++;
  }
  let sum = 0;
  for (let i = 0; i < 256; i++) {
    sum += i * histogram[i];
  }
  let below = 0;
  let belowSum = 0;
  let best = 0;
  let bestVariance = -1;
  for (let t = 0; t < 256; t++) {
    below += histogram[t];
    if (below === 0) {
      continue;
    }
    const above = pixels - below;
    if (above === 0) {
      break;
    }
    belowSum += t * histogram[t];
    const meanBelow = belowSum / below;
    const meanAbove = (sum - belowSum) / above;
    const variance = below * above * (meanBelow - meanAbove) * (meanBelow - meanAbove);
    if (variance > bestVariance) {
      bestVariance = variance;
      best = t;
    }
  }
  return best;
}

function binarizeGlobal(gray: Uint8Array, width: number, height: number, threshold: number, invert: boolean): BinaryImage {
  const image = new BinaryImage();
  image.width = width;
  image.height = height;
  for (let i = 0; i < width * height; i++) {
    const dark = gray[i] <= threshold;
    image.dark.push(invert ? !dark : dark);
  }
  return image;
}

/** A threshold per pixel, taken after dividing the image by its own local mean, so the lighting of a
 * photograph does not decide it. The mean is read off a coarse grid, which keeps the memory small. */
function binarizeAdaptive(gray: Uint8Array, width: number, height: number, invert: boolean): BinaryImage {
  const step = Math.max(1, Math.floor(Math.min(width, height) / 128));
  const gridWidth = Math.ceil(width / step) + 1;
  const gridHeight = Math.ceil(height / step) + 1;
  const sums: number[] = [];
  const counts: number[] = [];
  for (let i = 0; i < gridWidth * gridHeight; i++) {
    sums.push(0);
    counts.push(0);
  }
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const cell = Math.floor(y / step) * gridWidth + Math.floor(x / step);
      sums[cell] += gray[y * width + x];
      counts[cell]++;
    }
  }
  const integral: number[] = [];
  for (let y = 0; y <= gridHeight; y++) {
    for (let x = 0; x <= gridWidth; x++) {
      let value = 0;
      if (y > 0 && x > 0) {
        value = sums[(y - 1) * gridWidth + x - 1] + integral[(y - 1) * (gridWidth + 1) + x] +
          integral[y * (gridWidth + 1) + x - 1] - integral[(y - 1) * (gridWidth + 1) + x - 1];
      } else if (y > 0) {
        value = integral[(y - 1) * (gridWidth + 1)];
      } else if (x > 0) {
        value = integral[x - 1];
      }
      integral.push(value);
    }
  }
  const countIntegral: number[] = [];
  for (let y = 0; y <= gridHeight; y++) {
    for (let x = 0; x <= gridWidth; x++) {
      let value = 0;
      if (y > 0 && x > 0) {
        value = counts[(y - 1) * gridWidth + x - 1] + countIntegral[(y - 1) * (gridWidth + 1) + x] +
          countIntegral[y * (gridWidth + 1) + x - 1] - countIntegral[(y - 1) * (gridWidth + 1) + x - 1];
      } else if (y > 0) {
        value = countIntegral[(y - 1) * (gridWidth + 1)];
      } else if (x > 0) {
        value = countIntegral[x - 1];
      }
      countIntegral.push(value);
    }
  }
  const radius = 16;
  const flattened = new Uint8Array(width * height);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const cellX = Math.floor(x / step);
      const cellY = Math.floor(y / step);
      const left = Math.max(0, cellX - radius);
      const right = Math.min(gridWidth, cellX + radius + 1);
      const top = Math.max(0, cellY - radius);
      const bottom = Math.min(gridHeight, cellY + radius + 1);
      const total = integral[bottom * (gridWidth + 1) + right] - integral[top * (gridWidth + 1) + right] -
        integral[bottom * (gridWidth + 1) + left] + integral[top * (gridWidth + 1) + left];
      const area = countIntegral[bottom * (gridWidth + 1) + right] -
        countIntegral[top * (gridWidth + 1) + right] - countIntegral[bottom * (gridWidth + 1) + left] +
        countIntegral[top * (gridWidth + 1) + left];
      const mean = area > 0 ? total / area : 0;
      let value = mean > 0 ? Math.round(gray[y * width + x] * 128 / mean) : 255;
      if (value > 255) {
        value = 255;
      }
      flattened[y * width + x] = value;
    }
  }
  return binarizeGlobal(flattened, width, height, otsuThreshold(flattened, width * height), invert);
}

function scanRuns(image: BinaryImage, fixed: number, horizontal: boolean): RunScan {
  const runs = new RunScan();
  const length = horizontal ? image.width : image.height;
  let i = 0;
  while (i < length) {
    const dark = horizontal ? image.isDark(i, fixed) : image.isDark(fixed, i);
    const start = i;
    while (i < length && (horizontal ? image.isDark(i, fixed) : image.isDark(fixed, i)) === dark) {
      i++;
    }
    runs.starts.push(start);
    runs.ends.push(i - 1);
    runs.darks.push(dark);
  }
  return runs;
}

/** The 1:1:3:1:1 ratio of a finder pattern, as the standard's run lengths. */
function isFinderRatio(a: number, b: number, c: number, d: number, e: number): boolean {
  const total = a + b + c + d + e;
  if (total < 7 || a === 0 || b === 0 || c === 0 || d === 0 || e === 0) {
    return false;
  }
  const moduleSize = total / 7;
  const variance = moduleSize / 2;
  return Math.abs(a - moduleSize) < variance && Math.abs(b - moduleSize) < variance &&
    Math.abs(c - 3 * moduleSize) < 3 * variance && Math.abs(d - moduleSize) < variance &&
    Math.abs(e - moduleSize) < variance;
}

/** The centre and module size of every finder-like window in the runs, along the varying axis. */
function finderWindows(runs: RunScan): FinderPoint[] {
  const out: FinderPoint[] = [];
  for (let i = 0; i + 4 < runs.starts.length; i++) {
    if (!runs.darks[i] || runs.darks[i + 1] || !runs.darks[i + 2] || runs.darks[i + 3] || !runs.darks[i + 4]) {
      continue;
    }
    const a = runs.ends[i] - runs.starts[i] + 1;
    const b = runs.ends[i + 1] - runs.starts[i + 1] + 1;
    const c = runs.ends[i + 2] - runs.starts[i + 2] + 1;
    const d = runs.ends[i + 3] - runs.starts[i + 3] + 1;
    const e = runs.ends[i + 4] - runs.starts[i + 4] + 1;
    if (!isFinderRatio(a, b, c, d, e)) {
      continue;
    }
    const point = new FinderPoint();
    point.x = (runs.starts[i + 2] + runs.ends[i + 2] + 1) / 2;
    point.moduleSize = (a + b + c + d + e) / 7;
    out.push(point);
  }
  return out;
}

/** The centre of the finder pattern's cross in this column, or NaN when there is none. */
function crossCheckVertical(image: BinaryImage, x: number, y: number, moduleSize: number): number {
  const runs = scanRuns(image, x, false);
  for (let i = 0; i < runs.starts.length; i++) {
    if (runs.starts[i] <= y && y <= runs.ends[i] && runs.darks[i]) {
      if (i < 2 || i + 2 >= runs.starts.length) {
        return Number.NaN;
      }
      const a = runs.ends[i - 2] - runs.starts[i - 2] + 1;
      const b = runs.ends[i - 1] - runs.starts[i - 1] + 1;
      const c = runs.ends[i] - runs.starts[i] + 1;
      const d = runs.ends[i + 1] - runs.starts[i + 1] + 1;
      const e = runs.ends[i + 2] - runs.starts[i + 2] + 1;
      if (!isFinderRatio(a, b, c, d, e) || Math.abs(c - 3 * moduleSize) >= 3 * moduleSize) {
        return Number.NaN;
      }
      return (runs.starts[i] + runs.ends[i] + 1) / 2;
    }
  }
  return Number.NaN;
}

/** The centre of the finder pattern's cross in this row, or NaN when there is none. */
function crossCheckHorizontal(image: BinaryImage, x: number, y: number, moduleSize: number): number {
  const runs = scanRuns(image, y, true);
  for (let i = 0; i < runs.starts.length; i++) {
    if (runs.starts[i] <= x && x <= runs.ends[i] && runs.darks[i]) {
      if (i < 2 || i + 2 >= runs.starts.length) {
        return Number.NaN;
      }
      const a = runs.ends[i - 2] - runs.starts[i - 2] + 1;
      const b = runs.ends[i - 1] - runs.starts[i - 1] + 1;
      const c = runs.ends[i] - runs.starts[i] + 1;
      const d = runs.ends[i + 1] - runs.starts[i + 1] + 1;
      const e = runs.ends[i + 2] - runs.starts[i + 2] + 1;
      if (!isFinderRatio(a, b, c, d, e) || Math.abs(c - 3 * moduleSize) >= 3 * moduleSize) {
        return Number.NaN;
      }
      return (runs.starts[i] + runs.ends[i] + 1) / 2;
    }
  }
  return Number.NaN;
}

function addCandidate(candidates: FinderPoint[], x: number, y: number, moduleSize: number): void {
  for (let i = 0; i < candidates.length; i++) {
    const c = candidates[i];
    if (Math.abs(x - c.x) <= moduleSize && Math.abs(y - c.y) <= moduleSize) {
      const count = c.count + 1;
      c.x = (c.x * c.count + x) / count;
      c.y = (c.y * c.count + y) / count;
      c.moduleSize = (c.moduleSize * c.count + moduleSize) / count;
      c.count = count;
      return;
    }
  }
  const point = new FinderPoint();
  point.x = x;
  point.y = y;
  point.moduleSize = moduleSize;
  point.count = 1;
  candidates.push(point);
}

/** The three finder patterns of the symbol, or an empty list when there is no symbol. */
function findFinderPatterns(image: BinaryImage): FinderPoint[] {
  const candidates: FinderPoint[] = [];
  for (let y = 0; y < image.height; y++) {
    const windows = finderWindows(scanRuns(image, y, true));
    for (let i = 0; i < windows.length; i++) {
      const x = windows[i].x;
      const moduleSize = windows[i].moduleSize;
      const centreY = crossCheckVertical(image, Math.floor(x), y, moduleSize);
      if (Number.isNaN(centreY)) {
        continue;
      }
      const centreX = crossCheckHorizontal(image, Math.floor(x), Math.floor(centreY), moduleSize);
      if (Number.isNaN(centreX)) {
        continue;
      }
      addCandidate(candidates, centreX, centreY, moduleSize);
    }
  }
  const confirmed: FinderPoint[] = [];
  for (let i = 0; i < candidates.length; i++) {
    if (candidates[i].count >= 2) {
      confirmed.push(candidates[i]);
    }
  }
  if (confirmed.length < 3) {
    return [];
  }
  if (confirmed.length > 12) {
    confirmed.sort((a: FinderPoint, b: FinderPoint) => b.count - a.count);
    confirmed.splice(12);
  }
  return confirmed;
}

function distance(a: FinderPoint, b: FinderPoint): number {
  const dx = a.x - b.x;
  const dy = a.y - b.y;
  return Math.sqrt(dx * dx + dy * dy);
}

/** The three patterns that make the symbol's biggest triangle: [top left, top right, bottom left]. */
function selectFinderPatterns(candidates: FinderPoint[]): FinderPoint[] {
  let best: FinderPoint[] = [];
  let bestSpan = -1;
  for (let i = 0; i < candidates.length - 2; i++) {
    for (let j = i + 1; j < candidates.length - 1; j++) {
      for (let k = j + 1; k < candidates.length; k++) {
        const span = distance(candidates[i], candidates[j]) + distance(candidates[j], candidates[k]) +
          distance(candidates[i], candidates[k]);
        if (span > bestSpan) {
          bestSpan = span;
          best = [candidates[i], candidates[j], candidates[k]];
        }
      }
    }
  }
  if (best.length < 3) {
    return [];
  }
  // The corner is the one that is not on the longest side; the other two are its arms.
  const d01 = distance(best[0], best[1]);
  const d12 = distance(best[1], best[2]);
  const d02 = distance(best[0], best[2]);
  let corner: FinderPoint;
  let armA: FinderPoint;
  let armB: FinderPoint;
  if (d12 >= d01 && d12 >= d02) {
    corner = best[0];
    armA = best[1];
    armB = best[2];
  } else if (d02 >= d12 && d02 >= d01) {
    corner = best[1];
    armA = best[0];
    armB = best[2];
  } else {
    corner = best[2];
    armA = best[0];
    armB = best[1];
  }
  // Walking corner -> armA -> armB must turn the way the standard draws it.
  const cross = (armB.x - corner.x) * (armA.y - corner.y) - (armB.y - corner.y) * (armA.x - corner.x);
  const topRight = cross < 0 ? armA : armB;
  const bottomLeft = cross < 0 ? armB : armA;
  return [corner, topRight, bottomLeft];
}

/** The perspective transform ZXing's grid sampler uses, as a 3x3 matrix. */
class PerspectiveTransform {
  a11: number = 0;
  a21: number = 0;
  a31: number = 0;
  a12: number = 0;
  a22: number = 0;
  a32: number = 0;
  a13: number = 0;
  a23: number = 0;
  a33: number = 0;

  times(other: PerspectiveTransform): PerspectiveTransform {
    const out = new PerspectiveTransform();
    out.a11 = this.a11 * other.a11 + this.a21 * other.a12 + this.a31 * other.a13;
    out.a21 = this.a11 * other.a21 + this.a21 * other.a22 + this.a31 * other.a23;
    out.a31 = this.a11 * other.a31 + this.a21 * other.a32 + this.a31 * other.a33;
    out.a12 = this.a12 * other.a11 + this.a22 * other.a12 + this.a32 * other.a13;
    out.a22 = this.a12 * other.a21 + this.a22 * other.a22 + this.a32 * other.a23;
    out.a32 = this.a12 * other.a31 + this.a22 * other.a32 + this.a32 * other.a33;
    out.a13 = this.a13 * other.a11 + this.a23 * other.a12 + this.a33 * other.a13;
    out.a23 = this.a13 * other.a21 + this.a23 * other.a22 + this.a33 * other.a23;
    out.a33 = this.a13 * other.a31 + this.a23 * other.a32 + this.a33 * other.a33;
    return out;
  }

  buildAdjoint(): PerspectiveTransform {
    const out = new PerspectiveTransform();
    out.a11 = this.a22 * this.a33 - this.a23 * this.a32;
    out.a21 = this.a23 * this.a31 - this.a21 * this.a33;
    out.a31 = this.a21 * this.a32 - this.a22 * this.a31;
    out.a12 = this.a13 * this.a32 - this.a12 * this.a33;
    out.a22 = this.a11 * this.a33 - this.a13 * this.a31;
    out.a32 = this.a12 * this.a31 - this.a11 * this.a32;
    out.a13 = this.a12 * this.a23 - this.a13 * this.a22;
    out.a23 = this.a13 * this.a21 - this.a11 * this.a23;
    out.a33 = this.a11 * this.a22 - this.a12 * this.a21;
    return out;
  }
}

function squareToQuadrilateral(x0: number, y0: number, x1: number, y1: number, x2: number, y2: number,
  x3: number, y3: number): PerspectiveTransform {
  const dx3 = x0 - x1 + x2 - x3;
  const dy3 = y0 - y1 + y2 - y3;
  const out = new PerspectiveTransform();
  if (dx3 === 0 && dy3 === 0) {
    out.a11 = x1 - x0;
    out.a21 = x2 - x1;
    out.a31 = x0;
    out.a12 = y1 - y0;
    out.a22 = y2 - y1;
    out.a32 = y0;
    out.a13 = 0;
    out.a23 = 0;
    out.a33 = 1;
    return out;
  }
  const dx1 = x1 - x2;
  const dx2 = x3 - x2;
  const dy1 = y1 - y2;
  const dy2 = y3 - y2;
  const denominator = dx1 * dy2 - dx2 * dy1;
  const a13 = (dx3 * dy2 - dx2 * dy3) / denominator;
  const a23 = (dx1 * dy3 - dx3 * dy1) / denominator;
  out.a11 = x1 - x0 + a13 * x1;
  out.a21 = x3 - x0 + a23 * x3;
  out.a31 = x0;
  out.a12 = y1 - y0 + a13 * y1;
  out.a22 = y3 - y0 + a23 * y3;
  out.a32 = y0;
  out.a13 = a13;
  out.a23 = a23;
  out.a33 = 1;
  return out;
}

function quadrilateralToQuadrilateral(x0: number, y0: number, x1: number, y1: number, x2: number, y2: number,
  x3: number, y3: number, x0p: number, y0p: number, x1p: number, y1p: number, x2p: number, y2p: number,
  x3p: number, y3p: number): PerspectiveTransform {
  const toSquare = squareToQuadrilateral(x0, y0, x1, y1, x2, y2, x3, y3).buildAdjoint();
  return squareToQuadrilateral(x0p, y0p, x1p, y1p, x2p, y2p, x3p, y3p).times(toSquare);
}

/** Where a point of the module grid lands in the image, or null when the transform divides by zero. */
function transformPoint(transform: PerspectiveTransform, x: number, y: number): number[] | null {
  const denominator = transform.a13 * x + transform.a23 * y + transform.a33;
  if (denominator === 0) {
    return null;
  }
  return [(transform.a11 * x + transform.a21 * y + transform.a31) / denominator,
    (transform.a12 * x + transform.a22 * y + transform.a32) / denominator];
}

/** The module grid, sampled through the transform; null when the symbol would leave the image. */
function sampleGrid(image: BinaryImage, transform: PerspectiveTransform, dimension: number): boolean[] | null {
  const offsets: number[] = [-0.25, 0, 0.25];
  const out: boolean[] = [];
  for (let row = 0; row < dimension; row++) {
    for (let col = 0; col < dimension; col++) {
      let dark = 0;
      for (let oy = 0; oy < 3; oy++) {
        for (let ox = 0; ox < 3; ox++) {
          const point = transformPoint(transform, col + 0.5 + offsets[ox], row + 0.5 + offsets[oy]);
          if (point === null) {
            return null;
          }
          const px = Math.floor(point[0]);
          const py = Math.floor(point[1]);
          if (px < 0 || py < 0 || px >= image.width || py >= image.height) {
            return null;
          }
          if (image.dark[py * image.width + px]) {
            dark++;
          }
        }
      }
      out.push(dark * 2 > 9);
    }
  }
  return out;
}

/** Read the symbol out of one binarization, or null when there is none in it. */
function decodeBinary(image: BinaryImage): string | null {
  const patterns = selectFinderPatterns(findFinderPatterns(image));
  if (patterns.length < 3) {
    return null;
  }
  const topLeft = patterns[0];
  const topRight = patterns[1];
  const bottomLeft = patterns[2];
  const moduleSize = (topLeft.moduleSize + topRight.moduleSize + bottomLeft.moduleSize) / 3;
  if (moduleSize <= 0) {
    return null;
  }
  const across = distance(topLeft, topRight) / moduleSize;
  const down = distance(topLeft, bottomLeft) / moduleSize;
  let dimension = Math.round((across + down) / 2) + 7;
  if ((dimension & 3) === 0) {
    dimension++;
  } else if ((dimension & 3) === 2) {
    dimension--;
  } else if ((dimension & 3) === 3) {
    return null;
  }
  if (dimension < 21 || dimension > 177) {
    return null;
  }
  const bottomRightX = topRight.x - topLeft.x + bottomLeft.x;
  const bottomRightY = topRight.y - topLeft.y + bottomLeft.y;
  const transform = quadrilateralToQuadrilateral(
    3.5, 3.5, dimension - 3.5, 3.5, dimension - 3.5, dimension - 3.5, 3.5, dimension - 3.5,
    topLeft.x, topLeft.y, topRight.x, topRight.y, bottomRightX, bottomRightY, bottomLeft.x, bottomLeft.y);
  const modules = sampleGrid(image, transform, dimension);
  if (modules === null) {
    return null;
  }
  return decodeQrMatrix(modules, dimension);
}

/**
 * Decode a QR symbol from an 8-bit grayscale image, row-major, `width` x `height`. Returns the text,
 * or null. Inverted symbols (light on dark) are read too.
 */
export function decodeQrImage(gray: Uint8Array, width: number, height: number): string | null {
  if (width < 21 || height < 21 || gray.length < width * height) {
    return null;
  }
  const threshold = otsuThreshold(gray, width * height);
  let text = decodeBinary(binarizeGlobal(gray, width, height, threshold, false));
  if (text !== null) {
    return text;
  }
  text = decodeBinary(binarizeGlobal(gray, width, height, threshold, true));
  if (text !== null) {
    return text;
  }
  text = decodeBinary(binarizeAdaptive(gray, width, height, false));
  if (text !== null) {
    return text;
  }
  return decodeBinary(binarizeAdaptive(gray, width, height, true));
}
