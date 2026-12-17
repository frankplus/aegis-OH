/**
 * QR code encoding (ISO/IEC 18004), producing the same symbol ZXing's QRCodeWriter makes for the same
 * text: byte mode only, error correction level L, the smallest version 1..40 that fits, the standard's
 * Reed-Solomon block structure and interleaving, and the mask the standard's four penalty rules pick.
 *
 * The tables here are the standard's own (the level L column of the block structure, and the alignment
 * pattern centres), so a symbol made here reads in any other implementation and vice versa.
 */

import { util } from '@kit.ArkTS';

/** A QR symbol: size x size modules, row-major. modules[r * size + c] is true for a dark module. */
export class QrMatrix {
  size: number = 0;
  modules: boolean[] = [];
}

export class QrError extends Error {
}

/** The format information's 2-bit error correction level field. */
export const EC_LEVEL_M = 0;
export const EC_LEVEL_L = 1;
export const EC_LEVEL_H = 2;
export const EC_LEVEL_Q = 3;

/** The text does not fit any version. */
const MESSAGE_TOO_LONG = 'the text does not fit in a QR symbol';

// ---- the standard's tables --------------------------------------------------

/** Total codewords (data + error correction) of every version, 1..40. */
const TOTAL_CODEWORDS: number[] = [
  26, 44, 70, 100, 134, 172, 196, 242, 292, 346,
  404, 466, 532, 581, 655, 733, 815, 901, 991, 1085,
  1156, 1258, 1364, 1474, 1588, 1706, 1828, 1921, 2051, 2185,
  2323, 2465, 2611, 2761, 2876, 3034, 3196, 3362, 3532, 3706];

/** Error correction codewords per block, by level (M, L, H, Q) and version. */
const EC_CODEWORDS_PER_BLOCK: number[][] = [
  [10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26,
    26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28],
  [7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28,
    28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
  [17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28,
    30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
  [13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30,
    28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]];

/** Blocks per version, by level (M, L, H, Q). */
const EC_NUM_BLOCKS: number[][] = [
  [1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16,
    17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49],
  [1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8,
    8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25],
  [1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25,
    25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81],
  [1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20,
    23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68]];

/** Alignment pattern centres, 1..40 (empty for version 1). */
const ALIGNMENT_CENTRES: number[][] = [
  [], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50],
  [6, 30, 54], [6, 32, 58], [6, 34, 62], [6, 26, 46, 66], [6, 26, 48, 70], [6, 26, 50, 74],
  [6, 30, 54, 78], [6, 30, 56, 82], [6, 30, 58, 86], [6, 34, 62, 90], [6, 28, 50, 72, 94],
  [6, 26, 50, 74, 98], [6, 30, 54, 78, 102], [6, 28, 54, 80, 106], [6, 32, 58, 84, 110],
  [6, 30, 58, 86, 114], [6, 34, 62, 90, 118], [6, 26, 50, 74, 98, 122], [6, 30, 54, 78, 102, 126],
  [6, 26, 52, 78, 104, 130], [6, 30, 56, 82, 108, 134], [6, 34, 60, 86, 112, 138],
  [6, 30, 58, 86, 114, 142], [6, 34, 62, 90, 118, 146], [6, 30, 54, 78, 102, 126, 150],
  [6, 24, 50, 76, 102, 128, 154], [6, 28, 54, 80, 106, 132, 158], [6, 32, 58, 84, 110, 136, 162],
  [6, 26, 54, 82, 110, 138, 166], [6, 30, 58, 86, 114, 142, 170]];

/** The 15-bit format information positions, first copy, as [row, column]. */
const TYPE_INFO_COORDINATES: number[][] = [
  [0, 8], [1, 8], [2, 8], [3, 8], [4, 8], [5, 8], [7, 8], [8, 8],
  [8, 7], [8, 5], [8, 4], [8, 3], [8, 2], [8, 1], [8, 0]];

/** The block structure of one version and level: what the interleaving is done over. */
export class QrVersionInfo {
  version: number = 0;
  size: number = 0;
  ecCodewordsPerBlock: number = 0;
  /** Data codewords per block, one entry per block, the shorter blocks first. */
  blockDataCodewords: number[] = [];
  totalDataCodewords: number = 0;
}

/** The block structure of `version` at `ecLevel` (one of EC_LEVEL_*), or null when out of range. */
export function qrVersionInfo(version: number, ecLevel: number): QrVersionInfo | null {
  if (version < 1 || version > 40 || ecLevel < 0 || ecLevel > 3) {
    return null;
  }
  const i = version - 1;
  const ec = EC_CODEWORDS_PER_BLOCK[ecLevel][i];
  const blocks = EC_NUM_BLOCKS[ecLevel][i];
  const totalData = TOTAL_CODEWORDS[i] - ec * blocks;
  const shortBlock = Math.floor(totalData / blocks);
  const longBlocks = totalData % blocks;
  const info = new QrVersionInfo();
  info.version = version;
  info.size = 17 + 4 * version;
  info.ecCodewordsPerBlock = ec;
  info.totalDataCodewords = totalData;
  for (let b = 0; b < blocks; b++) {
    info.blockDataCodewords.push(b < blocks - longBlocks ? shortBlock : shortBlock + 1);
  }
  return info;
}

// ---- GF(256), the field Reed-Solomon works in --------------------------------

const GF_EXP: number[] = [];
const GF_LOG: number[] = [];
let gfReady = false;

/** x -> alpha^x and alpha^x -> x, over GF(256) with the QR primitive polynomial x^8+x^4+x^3+x^2+1. */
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
  return GF_EXP[power % 255];
}

function gfMul(a: number, b: number): number {
  if (a === 0 || b === 0) {
    return 0;
  }
  return GF_EXP[GF_LOG[a] + GF_LOG[b]];
}

/** The generator polynomial of `ecCount` error correction codewords, without its leading 1. */
function rsGenerator(ecCount: number): number[] {
  let poly: number[] = [1];
  for (let i = 0; i < ecCount; i++) {
    const next: number[] = [];
    for (let j = 0; j <= poly.length; j++) {
      next.push(0);
    }
    for (let j = 0; j < poly.length; j++) {
      next[j] ^= poly[j];
      next[j + 1] ^= gfMul(poly[j], gfExp(i));
    }
    poly = next;
  }
  const rest: number[] = [];
  for (let j = 1; j < poly.length; j++) {
    rest.push(poly[j]);
  }
  return rest;
}

/** The `ecCount` error correction codewords of one block's data. */
function rsEncode(data: Uint8Array, ecCount: number): Uint8Array {
  gfInit();
  const gen = rsGenerator(ecCount);
  const work = new Uint8Array(data.length + ecCount);
  work.set(data);
  for (let i = 0; i < data.length; i++) {
    const coef = work[i];
    if (coef === 0) {
      continue;
    }
    for (let j = 0; j < ecCount; j++) {
      work[i + 1 + j] ^= gfMul(gen[j], coef);
    }
  }
  const out = new Uint8Array(ecCount);
  out.set(work.subarray(data.length));
  return out;
}

// ---- the data bit stream ----------------------------------------------------

/** A growable string of bits, most significant first. */
class BitBuffer {
  bits: number[] = [];

  length(): number {
    return this.bits.length;
  }

  appendBits(value: number, count: number): void {
    for (let i = count - 1; i >= 0; i--) {
      this.bits.push((value >> i) & 1);
    }
  }

  toBytes(): Uint8Array {
    const out = new Uint8Array(Math.ceil(this.bits.length / 8));
    for (let i = 0; i < this.bits.length; i++) {
      if (this.bits[i] !== 0) {
        out[i >> 3] |= 1 << (7 - (i & 7));
      }
    }
    return out;
  }
}

/** The character count indicator's length in byte mode. */
function charCountBits(version: number): number {
  return version <= 9 ? 8 : 16;
}

/** The smallest version 1..40 whose data capacity holds `byteLength` bytes in byte mode. */
function chooseVersion(byteLength: number): number {
  for (let version = 1; version <= 40; version++) {
    const info = qrVersionInfo(version, EC_LEVEL_L);
    if (info == null) {
      continue;
    }
    const capacity = info.totalDataCodewords * 8;
    const needed = 4 + charCountBits(version) + byteLength * 8;
    if (needed <= capacity) {
      return version;
    }
  }
  throw new QrError(MESSAGE_TOO_LONG);
}

/** Mode indicator, character count, the bytes, the terminator and the 0xEC/0x11 pad codewords. */
function buildDataCodewords(data: Uint8Array, version: number, dataCodewords: number): Uint8Array {
  const capacity = dataCodewords * 8;
  const bits = new BitBuffer();
  bits.appendBits(0x4, 4);
  bits.appendBits(data.length, charCountBits(version));
  for (let i = 0; i < data.length; i++) {
    bits.appendBits(data[i], 8);
  }
  const terminator = Math.min(4, capacity - bits.length());
  bits.appendBits(0, terminator);
  bits.appendBits(0, (8 - (bits.length() % 8)) % 8);
  let pad = 0xec;
  while (bits.length() < capacity) {
    bits.appendBits(pad, 8);
    pad = pad === 0xec ? 0x11 : 0xec;
  }
  return bits.toBytes();
}

/** The blocks split, error corrected and interleaved, as the symbol carries them. */
function interleave(data: Uint8Array, info: QrVersionInfo): Uint8Array {
  const blocks = info.blockDataCodewords.length;
  const ecLength = info.ecCodewordsPerBlock;
  const dataBlocks: Uint8Array[] = [];
  const ecBlocks: Uint8Array[] = [];
  let offset = 0;
  let longest = 0;
  for (let b = 0; b < blocks; b++) {
    const length = info.blockDataCodewords[b];
    const block = new Uint8Array(length);
    block.set(data.subarray(offset, offset + length));
    dataBlocks.push(block);
    ecBlocks.push(rsEncode(block, ecLength));
    offset += length;
    if (length > longest) {
      longest = length;
    }
  }
  const out = new Uint8Array(data.length + ecLength * blocks);
  let at = 0;
  for (let i = 0; i < longest; i++) {
    for (let b = 0; b < blocks; b++) {
      if (i < dataBlocks[b].length) {
        out[at++] = dataBlocks[b][i];
      }
    }
  }
  for (let i = 0; i < ecLength; i++) {
    for (let b = 0; b < blocks; b++) {
      out[at++] = ecBlocks[b][i];
    }
  }
  return out;
}

// ---- the symbol's modules ---------------------------------------------------

/** The matrix under construction: what is dark, and what is a function pattern. */
class MatrixBuilder {
  size: number = 0;
  modules: boolean[] = [];
  /** True for every module that is not data: finder, separator, timing, alignment, format, version. */
  fixed: boolean[] = [];

  constructor(size: number) {
    this.size = size;
    for (let i = 0; i < size * size; i++) {
      this.modules.push(false);
      this.fixed.push(false);
    }
  }

  /** A function pattern module: it is never masked and the data bits skip it. */
  set(row: number, col: number, dark: boolean): void {
    this.modules[row * this.size + col] = dark;
    this.fixed[row * this.size + col] = true;
  }

  /** An encoding region module, which the mask does touch. */
  setData(row: number, col: number, dark: boolean): void {
    this.modules[row * this.size + col] = dark;
  }

  isFixed(row: number, col: number): boolean {
    return this.fixed[row * this.size + col];
  }
}

const FINDER: number[][] = [
  [1, 1, 1, 1, 1, 1, 1],
  [1, 0, 0, 0, 0, 0, 1],
  [1, 0, 1, 1, 1, 0, 1],
  [1, 0, 1, 1, 1, 0, 1],
  [1, 0, 1, 1, 1, 0, 1],
  [1, 0, 0, 0, 0, 0, 1],
  [1, 1, 1, 1, 1, 1, 1]];

const ALIGNMENT: number[][] = [
  [1, 1, 1, 1, 1],
  [1, 0, 0, 0, 1],
  [1, 0, 1, 0, 1],
  [1, 0, 0, 0, 1],
  [1, 1, 1, 1, 1]];

function placeFinder(b: MatrixBuilder, top: number, left: number): void {
  for (let r = 0; r < 7; r++) {
    for (let c = 0; c < 7; c++) {
      b.set(top + r, left + c, FINDER[r][c] !== 0);
    }
  }
}

function placeAlignment(b: MatrixBuilder, top: number, left: number): void {
  for (let r = 0; r < 5; r++) {
    for (let c = 0; c < 5; c++) {
      b.set(top + r, left + c, ALIGNMENT[r][c] !== 0);
    }
  }
}

/** Finder patterns with their separators, the dark module, the alignment and timing patterns. */
function placeFunctionPatterns(b: MatrixBuilder, version: number): void {
  const size = b.size;
  placeFinder(b, 0, 0);
  placeFinder(b, 0, size - 7);
  placeFinder(b, size - 7, 0);
  for (let i = 0; i < 8; i++) {
    b.set(7, i, false); // the top left finder's separators
    b.set(i, 7, false);
    b.set(7, size - 1 - i, false); // the top right finder's
    b.set(i, size - 8, false);
    b.set(size - 8, i, false); // the bottom left finder's
    b.set(size - 8 + i, 7, false);
  }
  b.set(size - 8, 8, true); // the dark module, at (4 * version + 9, 8)
  const centres = ALIGNMENT_CENTRES[version - 1];
  for (let i = 0; i < centres.length; i++) {
    for (let j = 0; j < centres.length; j++) {
      const row = centres[i];
      const col = centres[j];
      // The three that would sit on a finder pattern are not drawn.
      if (!b.isFixed(row, col)) {
        placeAlignment(b, row - 2, col - 2);
      }
    }
  }
  for (let i = 8; i < size - 8; i++) {
    if (!b.isFixed(6, i)) {
      b.set(6, i, i % 2 === 0);
    }
    if (!b.isFixed(i, 6)) {
      b.set(i, 6, i % 2 === 0);
    }
  }
  for (let i = 0; i < TYPE_INFO_COORDINATES.length; i++) {
    const row = TYPE_INFO_COORDINATES[i][0];
    const col = TYPE_INFO_COORDINATES[i][1];
    b.set(row, col, false);
    if (i < 8) {
      b.set(8, size - 1 - i, false);
    } else {
      b.set(size - 15 + i, 8, false);
    }
  }
  if (version >= 7) {
    for (let i = 0; i < 6; i++) {
      for (let j = 0; j < 3; j++) {
        b.set(i, size - 11 + j, false);
        b.set(size - 11 + j, i, false);
      }
    }
  }
}

/** Where the data bits go, walking the symbol's columns in pairs from the bottom right. */
function placeDataBits(b: MatrixBuilder, codewords: Uint8Array): void {
  const size = b.size;
  const total = codewords.length * 8;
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
        if (b.isFixed(row, c)) {
          continue;
        }
        let dark = false;
        if (bit < total) {
          dark = ((codewords[bit >> 3] >> (7 - (bit & 7))) & 1) !== 0;
        }
        bit++;
        b.setData(row, c, dark);
      }
    }
    up = !up;
    col -= 2;
  }
}

/** The data mask's bit at (row, column), as the standard defines the eight of them. */
export function maskBit(mask: number, row: number, col: number): boolean {
  let value: number;
  switch (mask) {
    case 0:
      value = (row + col) % 2;
      break;
    case 1:
      value = row % 2;
      break;
    case 2:
      value = col % 3;
      break;
    case 3:
      value = (row + col) % 3;
      break;
    case 4:
      value = (Math.floor(row / 2) + Math.floor(col / 3)) % 2;
      break;
    case 5:
      value = ((row * col) % 2) + ((row * col) % 3);
      break;
    case 6:
      value = (((row * col) % 2) + ((row * col) % 3)) % 2;
      break;
    default:
      value = (((row + col) % 2) + ((row * col) % 3)) % 2;
      break;
  }
  return value === 0;
}

/** The BCH remainder of `value` under `poly`, as the standard's generator polynomials leave it. */
function bchRemainder(value: number, poly: number): number {
  let msb = 0;
  for (let i = 30; i >= 0; i--) {
    if (((poly >> i) & 1) !== 0) {
      msb = i;
      break;
    }
  }
  let v = value << msb;
  while (true) {
    let top = -1;
    for (let i = 30; i >= 0; i--) {
      if (((v >> i) & 1) !== 0) {
        top = i;
        break;
      }
    }
    if (top < msb) {
      break;
    }
    v ^= poly << (top - msb);
  }
  return v;
}

/** The 15-bit format information of a level and mask, XORed with the standard's 0x5412. */
export function formatInfoBits(ecLevel: number, mask: number): number {
  const data = (ecLevel << 3) | mask;
  return ((data << 10) | bchRemainder(data, 0x537)) ^ 0x5412;
}

/** The 18-bit version information of a version 7 or later. */
export function versionInfoBits(version: number): number {
  return (version << 12) | bchRemainder(version, 0x1f25);
}

function placeFormatInfo(modules: boolean[], size: number, ecLevel: number, mask: number): void {
  const bits = formatInfoBits(ecLevel, mask);
  for (let i = 0; i < 15; i++) {
    // The least significant bit goes next to the top left finder, as the standard lays it out.
    const dark = ((bits >> i) & 1) !== 0;
    modules[TYPE_INFO_COORDINATES[i][0] * size + TYPE_INFO_COORDINATES[i][1]] = dark;
    if (i < 8) {
      modules[8 * size + size - 1 - i] = dark;
    } else {
      modules[(size - 15 + i) * size + 8] = dark;
    }
  }
}

function placeVersionInfo(modules: boolean[], size: number, version: number): void {
  const bits = versionInfoBits(version);
  for (let i = 0; i < 6; i++) {
    for (let j = 0; j < 3; j++) {
      const dark = ((bits >> (3 * i + j)) & 1) !== 0;
      modules[i * size + size - 11 + j] = dark;
      modules[(size - 11 + j) * size + i] = dark;
    }
  }
}

/** The standard's four penalty rules over one fully drawn symbol. */
function maskPenalty(modules: boolean[], size: number): number {
  let penalty = 0;
  // N1: runs of five or more.
  for (let row = 0; row < size; row++) {
    let run = 1;
    for (let col = 1; col < size; col++) {
      if (modules[row * size + col] === modules[row * size + col - 1]) {
        run++;
      } else {
        if (run >= 5) {
          penalty += 3 + (run - 5);
        }
        run = 1;
      }
    }
    if (run >= 5) {
      penalty += 3 + (run - 5);
    }
  }
  for (let col = 0; col < size; col++) {
    let run = 1;
    for (let row = 1; row < size; row++) {
      if (modules[row * size + col] === modules[(row - 1) * size + col]) {
        run++;
      } else {
        if (run >= 5) {
          penalty += 3 + (run - 5);
        }
        run = 1;
      }
    }
    if (run >= 5) {
      penalty += 3 + (run - 5);
    }
  }
  // N2: 2x2 blocks of one colour.
  for (let row = 0; row < size - 1; row++) {
    for (let col = 0; col < size - 1; col++) {
      const dark = modules[row * size + col];
      if (dark === modules[row * size + col + 1] && dark === modules[(row + 1) * size + col] &&
        dark === modules[(row + 1) * size + col + 1]) {
        penalty += 3;
      }
    }
  }
  // N3: the finder-like 1:1:3:1:1 pattern with four light modules on one side.
  for (let row = 0; row < size; row++) {
    for (let col = 0; col < size; col++) {
      if (col + 6 < size && isFinderLikeRow(modules, size, row, col) &&
        (isLightRow(modules, size, row, col - 4, col) || isLightRow(modules, size, row, col + 7, col + 11))) {
        penalty += 40;
      }
      if (row + 6 < size && isFinderLikeColumn(modules, size, row, col) &&
        (isLightColumn(modules, size, col, row - 4, row) || isLightColumn(modules, size, col, row + 7, row + 11))) {
        penalty += 40;
      }
    }
  }
  // N4: how far the dark share is from half.
  let darkCount = 0;
  for (let i = 0; i < modules.length; i++) {
    if (modules[i]) {
      darkCount++;
    }
  }
  const total = size * size;
  penalty += Math.floor(Math.abs(darkCount * 2 - total) * 10 / total) * 10;
  return penalty;
}

function isFinderLikeRow(modules: boolean[], size: number, row: number, col: number): boolean {
  const base = row * size + col;
  return modules[base] && !modules[base + 1] && modules[base + 2] && modules[base + 3] &&
    modules[base + 4] && !modules[base + 5] && modules[base + 6];
}

function isFinderLikeColumn(modules: boolean[], size: number, row: number, col: number): boolean {
  const base = row * size + col;
  return modules[base] && !modules[base + size] && modules[base + 2 * size] && modules[base + 3 * size] &&
    modules[base + 4 * size] && !modules[base + 5 * size] && modules[base + 6 * size];
}

/** True when the four modules in [from, to) are all light. A run that would leave the symbol is not. */
function isLightRow(modules: boolean[], size: number, row: number, from: number, to: number): boolean {
  if (from < 0 || size < to) {
    return false;
  }
  for (let col = from; col < to; col++) {
    if (modules[row * size + col]) {
      return false;
    }
  }
  return true;
}

/** True when the four modules in [from, to) are all light. A run that would leave the symbol is not. */
function isLightColumn(modules: boolean[], size: number, col: number, from: number, to: number): boolean {
  if (from < 0 || size < to) {
    return false;
  }
  for (let row = from; row < to; row++) {
    if (modules[row * size + col]) {
      return false;
    }
  }
  return true;
}

/** The mask applied to the encoding regions only: the function patterns and the format/version areas stay. */
function applyMask(b: MatrixBuilder, mask: number): boolean[] {
  const out: boolean[] = [];
  for (let row = 0; row < b.size; row++) {
    for (let col = 0; col < b.size; col++) {
      const i = row * b.size + col;
      out.push(b.fixed[i] ? b.modules[i] : b.modules[i] !== maskBit(mask, row, col));
    }
  }
  return out;
}

/** The module layout the decoder also needs: which modules are not data. */
export function qrFixedModules(version: number): boolean[] {
  const b = new MatrixBuilder(17 + 4 * version);
  placeFunctionPatterns(b, version);
  return b.fixed;
}

/** Encode `text` as a QR symbol: byte mode, error correction level L, the smallest version 1..40 that fits. */
export function encodeQr(text: string): QrMatrix {
  const data = new util.TextEncoder().encodeInto(text);
  const version = chooseVersion(data.length);
  const info = qrVersionInfo(version, EC_LEVEL_L);
  if (info == null) {
    throw new QrError(MESSAGE_TOO_LONG);
  }
  const codewords = interleave(buildDataCodewords(data, version, info.totalDataCodewords), info);
  const b = new MatrixBuilder(info.size);
  placeFunctionPatterns(b, version);
  placeDataBits(b, codewords);
  let bestMask = 0;
  let bestPenalty = -1;
  for (let mask = 0; mask < 8; mask++) {
    const modules = applyMask(b, mask);
    placeFormatInfo(modules, info.size, EC_LEVEL_L, mask);
    if (version >= 7) {
      placeVersionInfo(modules, info.size, version);
    }
    const penalty = maskPenalty(modules, info.size);
    if (bestPenalty < 0 || penalty < bestPenalty) {
      bestPenalty = penalty;
      bestMask = mask;
    }
  }
  const result = new QrMatrix();
  result.size = info.size;
  result.modules = applyMask(b, bestMask);
  placeFormatInfo(result.modules, info.size, EC_LEVEL_L, bestMask);
  if (version >= 7) {
    placeVersionInfo(result.modules, info.size, version);
  }
  return result;
}
