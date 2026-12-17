// Proves the QR encoder and the QR decoder: the round trip through the modules, symbols Python's
// `qrcode` library made (so the decoder reads masks and versions it did not choose), images rendered out
// of a symbol, and what must be refused. The grayscale the decoder reads is row-major, one byte per
// pixel, dark pixels low.
import { describe, expect, it } from '@ohos/hypium';
import { QrMatrix, encodeQr } from '../../../main/ets/model/qr/QrEncode';
import { decodeQrImage, decodeQrMatrix } from '../../../main/ets/model/qr/QrDecode';
import { grayFromRgba } from '../../../main/ets/model/qr/QrImage';

/** Version 4, level L, mask 5: Python's `qrcode` drew it, so the decoder has to read a mask it
 * did not choose. */
const SHORT_TOTP_TEXT: string = 'otpauth://totp/Deno:Mason?secret=4SJHB4GSD43FZBAI7C2HLRJGPQ&issuer=Deno';
const SHORT_TOTP_GRID: string = [
  '111111100111011000111110001111111',
  '100000100001101010011010001000001',
  '101110100111001111101111101011101',
  '101110101011010000111100001011101',
  '101110101010101011110101001011101',
  '100000100110010011001100001000001',
  '111111101010101010101010101111111',
  '000000000100100101100011000000000',
  '110001110110110111101011000011000',
  '001101011010010100100001101111110',
  '010010100101101110110000110011110',
  '010110000011001100001001000111110',
  '101111111110010101011000101100011',
  '101000000010100110110001001001101',
  '111000110100001111000110010100110',
  '010001011000101010010001011011101',
  '010101110110111000101011110010000',
  '101100011110000111111011001100011',
  '001000110010110111010101000111101',
  '111101000011001110001001101100100',
  '111010111001011101010000010011010',
  '111100001000111111100101000110010',
  '100111111100011101011110011010010',
  '101011000110100010011010111110111',
  '111000111001100010111011111111000',
  '000000001010010000000000100011001',
  '111111101001111100101101101011010',
  '100000101011000001000111100010111',
  '101110100001000111110110111110000',
  '101110100010110110011011100011001',
  '101110100111000000111110000010011',
  '100000101100110111000100101001100',
  '111111101010101100001111101001010'
].join('\n');

/** Version 5, level L, mask 2: Python's `qrcode` drew it, so the decoder has to read a mask it
 * did not choose. */
const SHORT_HOTP_TEXT: string = 'otpauth://hotp/Issuu:James?counter=7&digits=6&algorithm=SHA1&secret=YOOMIXWS5GN6RTBPUFFWKTW5M4&issuer=Issuu';
const SHORT_HOTP_GRID: string = [
  '1111111000101110001101110000101111111',
  '1000001010100110001010000011001000001',
  '1011101000001000011011010011101011101',
  '1011101011101101100110111111101011101',
  '1011101001000001100100010010101011101',
  '1000001011011010010001000101001000001',
  '1111111010101010101010101010101111111',
  '0000000001110000101011110000100000000',
  '1111101111011001001010101100010101010',
  '1101110001101101000111110110110100010',
  '1000001011000010011011101011111111011',
  '0111010011100010111011000011111000011',
  '0010101001100100001000111101111111111',
  '1010110100110000111110010010110101110',
  '1011101111000111001001000111111111011',
  '1111010100000001010101001010111001011',
  '1011001110100110100010101100001110101',
  '0001110010010101111110010000110101100',
  '0010101100100001100011101111100101111',
  '0010100011111011100101110000000011001',
  '0111011111000111111000001111011001101',
  '0110010101010011111110111000101100110',
  '1111101101000101110011101011100110111',
  '0000110001111011111011110000100111001',
  '1011011001000111000001100110111011111',
  '1011100100010011110111111100000000110',
  '1010001000000101010010000001101000111',
  '1001110101101011001101100010011000010',
  '1010111010111111101011110111111111110',
  '0000000011100011011110011000100011100',
  '1111111010100011110001000110101011011',
  '1000001000100010100111011010100010001',
  '1011101010010111101001100111111111111',
  '1011101011011000010101010100011110101',
  '1011101010101011101011001000000100111',
  '1000001011111010001001100011110000001',
  '1111111010000111011010000110011100111'
].join('\n');

/** Version 6, level L, mask 2: Python's `qrcode` drew it, so the decoder has to read a mask it
 * did not choose. */
const LONG_URI_TEXT: string = 'otpauth://totp/ACME%20Co:john.doe@example.com?secret=4SJHB4GSD43FZBAI7C2HLRJGPQ&issuer=ACME%20Co&algorithm=SHA1&digits=6&period=30';
const LONG_URI_GRID: string = [
  '11111110000101011011111101001010101111111',
  '10000010110111101100110001110000101000001',
  '10111010011111001010111000110000101011101',
  '10111010111010110100000101100111001011101',
  '10111010010101010001010111101010101011101',
  '10000010101110110110010001111000101000001',
  '11111110101010101010101010101010101111111',
  '00000000001100110001110010001000100000000',
  '11111011100001110100001011010111010101010',
  '11010000101100110001110100001010101110001',
  '10111011100000011010101001011000110100011',
  '10000101000000111011010010001001001101000',
  '00100011100010001100101011100110000100110',
  '00111101111000100011000001001000101110001',
  '10110011110111111110111011110000100101100',
  '00111000011100000010110010011001010011110',
  '01011010001111010101101111100110000000000',
  '00000100101001001011110101001000111010001',
  '11101110100001110000111010010110100101010',
  '01111101111011010001110010100010000101001',
  '00000010000000111101101111100110000101101',
  '00001100010010000001010000101000111111001',
  '00100010111000111000111000111110101111100',
  '10111101101011011001011110010010001001101',
  '01101110111010101100100001110110000001101',
  '01101001010110111001000100001000101011011',
  '00000011100110000110110000110010100001000',
  '10111000101100110010111000000011100001000',
  '01001110010110011101101001100001000001101',
  '10101101100000100011100001001010101111011',
  '10000110101110010000001001110010100000000',
  '10110000010100111010110000101010110110000',
  '10110011010111011110001111111001111111100',
  '00000000101011011101110101000010100011010',
  '11111110110111100010101010011111101010010',
  '10000010000001010001111010001000100011001',
  '10111010100100110101101001100100111110100',
  '10111010101011001111110110000010000100001',
  '10111010110000111000100000111110001011110',
  '10000010101011101000011000101001110010010',
  '11111110111010000111001110100100011000100'
].join('\n');

/** Version 3, level L, mask 6: Python's `qrcode` drew it, so the decoder has to read a mask it
 * did not choose. */
const NUMERIC_TEXT: string = '0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789';
const NUMERIC_GRID: string = [
  '11111110100110111010001111111',
  '10000010011001010000001000001',
  '10111010001011010101001011101',
  '10111010000010010000101011101',
  '10111010010100011011101011101',
  '10000010001010111111101000001',
  '11111110101010101010101111111',
  '00000000101101111110000000000',
  '11011010011101000001101000001',
  '01110100110011101011011111100',
  '01100110101100010101000110011',
  '11111001011110011100101001100',
  '01111110010111000100111111001',
  '01001100110001011011100001101',
  '10110110010110110010000010001',
  '10010000001100110111101101111',
  '10000011010001001101100010100',
  '10110000111111000111111001101',
  '11100011001100101100101101000',
  '11011000100011100001001101000',
  '11010111101010101101111111111',
  '00000000101001111011100010001',
  '11111110000010100000101010110',
  '10000010011000110010100011111',
  '10111010111001101011111110110',
  '10111010110010101011010110010',
  '10111010000000110100110010111',
  '10000010101011101110000001111',
  '11111110111110010001111101010'
].join('\n');

/** Version 1, level L, mask 7: Python's `qrcode` drew it, so the decoder has to read a mask it
 * did not choose. */
const ALPHANUMERIC_TEXT: string = 'HELLO WORLD 1234 $%*+-./:';
const ALPHANUMERIC_GRID: string = [
  '111111100101001111111',
  '100000101110001000001',
  '101110101111101011101',
  '101110100110101011101',
  '101110101110101011101',
  '100000101001101000001',
  '111111101010101111111',
  '000000001100100000000',
  '110100110011001110110',
  '101110011001101100001',
  '011001101110001101010',
  '011100011101010100111',
  '001110101011000110101',
  '000000001010000010111',
  '111111101111000100101',
  '100000100010111101010',
  '101110100011100101100',
  '101110101010100101011',
  '101110100101001101001',
  '100000101100010011001',
  '111111101100100101000'
].join('\n');


/** One symbol another implementation made, and the text it carries. */
class ForeignSymbol {
  text: string = '';
  grid: string = '';
}

function foreign(text: string, grid: string): ForeignSymbol {
  const symbol = new ForeignSymbol();
  symbol.text = text;
  symbol.grid = grid;
  return symbol;
}

const FOREIGN_SYMBOLS: ForeignSymbol[] = [
  foreign(SHORT_TOTP_TEXT, SHORT_TOTP_GRID),
  foreign(SHORT_HOTP_TEXT, SHORT_HOTP_GRID),
  foreign(LONG_URI_TEXT, LONG_URI_GRID),
  foreign(NUMERIC_TEXT, NUMERIC_GRID),
  foreign(ALPHANUMERIC_TEXT, ALPHANUMERIC_GRID),
];

const TOTP_URI: string = 'otpauth://totp/Deno:Mason?secret=4SJHB4GSD43FZBAI7C2HLRJGPQ&issuer=Deno';
const LONG_URI: string = 'otpauth://totp/ACME%20Co:john.doe@example.com?secret=4SJHB4GSD43FZBAI7C2HLRJGPQ' +
  '&issuer=ACME%20Co&algorithm=SHA1&digits=6&period=30&padding=to-make-it-longer';
const VERY_LONG_URI: string = 'otpauth://totp/Example:alice@example.com?secret=' +
  'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP'.repeat(11) +
  '&issuer=Example&algorithm=SHA512&digits=8&period=60';
const NON_ASCII: string = 'caf\u00e9 \u2615 \u2014 na\u00efve fa\u00e7ade \u65e5\u672c\u8a9e\u306e\u30c6\u30b9\u30c8';

/** The decoded text, with a marker that makes a failure say what went wrong. */
function text(value: string | null): string {
  return value === null ? '<nothing>' : value;
}

/** A grayscale image rendered out of a symbol: `quiet` light modules around it, `scale` pixels a module. */
class Gray {
  pixels: Uint8Array = new Uint8Array(0);
  width: number = 0;
  height: number = 0;
}

function render(matrix: QrMatrix, quiet: number, scale: number, dark: number, light: number,
  invert: boolean): Gray {
  const image = new Gray();
  const modules = matrix.size + 2 * quiet;
  image.width = Math.ceil(modules * scale);
  image.height = image.width;
  image.pixels = new Uint8Array(image.width * image.height);
  for (let y = 0; y < image.height; y++) {
    for (let x = 0; x < image.width; x++) {
      const moduleX = Math.floor(x / scale) - quiet;
      const moduleY = Math.floor(y / scale) - quiet;
      const isDark = moduleX >= 0 && moduleY >= 0 && moduleX < matrix.size && moduleY < matrix.size &&
        matrix.modules[moduleY * matrix.size + moduleX];
      image.pixels[y * image.width + x] = (isDark !== invert) ? dark : light;
    }
  }
  return image;
}

/** What a camera and a screen do to a rendered symbol: a light gradient and some grain. */
function photograph(image: Gray, gradient: number, grain: number, seed: number): Gray {
  const out = new Gray();
  out.width = image.width;
  out.height = image.height;
  out.pixels = new Uint8Array(image.width * image.height);
  let state = seed;
  for (let y = 0; y < image.height; y++) {
    for (let x = 0; x < image.width; x++) {
      state = (state * 1103515245 + 12345) % 2147483648;
      const jitter = (state / 2147483648 * 2 - 1) * grain;
      let value = Math.round(image.pixels[y * image.width + x] +
        gradient * (x + y) / (image.width + image.height) + jitter);
      if (value < 0) {
        value = 0;
      }
      if (value > 255) {
        value = 255;
      }
      out.pixels[y * image.width + x] = value;
    }
  }
  return out;
}

/** The modules of a grid of '0' and '1' rows. */
function modulesOf(grid: string): boolean[] {
  const rows = grid.split('\n');
  const modules: boolean[] = [];
  for (let i = 0; i < rows.length; i++) {
    for (let j = 0; j < rows[i].length; j++) {
      modules.push(rows[i].charAt(j) === '1');
    }
  }
  return modules;
}

export default function qrTest() {
  describe('Qr', () => {
    it('a_symbol_reads_back_as_the_text_it_carries', 0, () => {
      const payloads: string[] = [TOTP_URI, LONG_URI, VERY_LONG_URI, '0123456789012345678901234567890123456789',
        NON_ASCII];
      for (let i = 0; i < payloads.length; i++) {
        const matrix = encodeQr(payloads[i]);
        expect(text(decodeQrMatrix(matrix.modules, matrix.size))).assertEqual(payloads[i]);
      }
      // The very long one is the one that has to reach a version past 20.
      expect(encodeQr(VERY_LONG_URI).size >= 97).assertTrue();
    });

    it('the_text_goes_through_utf8_bytes', 0, () => {
      const matrix = encodeQr(NON_ASCII);
      expect(text(decodeQrMatrix(matrix.modules, matrix.size))).assertEqual(NON_ASCII);
      // 29 characters, 50 bytes.
      expect(NON_ASCII.length).assertEqual(29);
      // 30 characters of two bytes each: 60 bytes do not fit the version 3 symbol that 30 characters
      // would, so the version the encoder picks says it counted the bytes.
      const accented: string = 'é'.repeat(30);
      const bytes = encodeQr(accented);
      expect(accented.length).assertEqual(30);
      expect(bytes.size).assertEqual(33);
      expect(text(decodeQrMatrix(bytes.modules, bytes.size))).assertEqual(accented);
    });

    it('a_symbol_another_implementation_made_is_read', 0, () => {
      for (let i = 0; i < FOREIGN_SYMBOLS.length; i++) {
        const symbol = FOREIGN_SYMBOLS[i];
        const modules = modulesOf(symbol.grid);
        const size = Math.round(Math.sqrt(modules.length));
        expect(text(decodeQrMatrix(modules, size))).assertEqual(symbol.text);
      }
    });

    it('an_image_of_a_symbol_reads_back', 0, () => {
      const matrix = encodeQr(LONG_URI);
      const plain = render(matrix, 4, 6, 0, 255, false);
      expect(text(decodeQrImage(plain.pixels, plain.width, plain.height))).assertEqual(LONG_URI);
      // Twice the size, and a scale that is not a whole number of pixels.
      const doubled = render(matrix, 4, 12, 0, 255, false);
      expect(text(decodeQrImage(doubled.pixels, doubled.width, doubled.height))).assertEqual(LONG_URI);
      const odd = render(matrix, 4, 7.2, 0, 255, false);
      expect(text(decodeQrImage(odd.pixels, odd.width, odd.height))).assertEqual(LONG_URI);
      // Light modules on a dark background.
      const inverted = render(matrix, 4, 6, 255, 0, true);
      expect(text(decodeQrImage(inverted.pixels, inverted.width, inverted.height))).assertEqual(LONG_URI);
    });

    it('a_photograph_of_a_symbol_reads_back', 0, () => {
      const matrix = encodeQr(LONG_URI);
      const shot = photograph(render(matrix, 4, 6, 0, 255, false), 60, 20, 12345);
      expect(text(decodeQrImage(shot.pixels, shot.width, shot.height))).assertEqual(LONG_URI);
      const shotInverted = photograph(render(matrix, 4, 6, 255, 0, true), -60, 20, 999);
      expect(text(decodeQrImage(shotInverted.pixels, shotInverted.width, shotInverted.height))).assertEqual(LONG_URI);
    });

    it('an_image_without_a_symbol_is_refused', 0, () => {
      const grey = new Uint8Array(200 * 200);
      grey.fill(128);
      expect(decodeQrImage(grey, 200, 200) === null).assertTrue();
      const noise = new Uint8Array(200 * 200);
      let state = 4242;
      for (let i = 0; i < noise.length; i++) {
        state = (state * 1103515245 + 12345) % 2147483648;
        noise[i] = Math.floor(state / 2147483648 * 256);
      }
      expect(decodeQrImage(noise, 200, 200) === null).assertTrue();
      // An image too small to hold a symbol is refused too.
      expect(decodeQrImage(new Uint8Array(10 * 10), 10, 10) === null).assertTrue();
    });

    it('rgba_becomes_the_grayscale_the_decoder_reads', 0, () => {
      const rgba = new Uint8Array([0, 0, 0, 255, 255, 255, 255, 255, 255, 0, 0, 255]);
      const gray = grayFromRgba(rgba, 3, 1);
      expect(gray.length).assertEqual(3);
      expect(gray[0]).assertEqual(0);
      expect(gray[1]).assertEqual(255);
      expect(gray[2] < 255).assertTrue();
      // A symbol rendered into RGBA decodes the same way as the grayscale one.
      const matrix = encodeQr(TOTP_URI);
      const image = render(matrix, 4, 6, 0, 255, false);
      const packed = new Uint8Array(image.pixels.length * 4);
      for (let i = 0; i < image.pixels.length; i++) {
        packed[i * 4] = image.pixels[i];
        packed[i * 4 + 1] = image.pixels[i];
        packed[i * 4 + 2] = image.pixels[i];
        packed[i * 4 + 3] = 255;
      }
      const fromRgba = grayFromRgba(packed, image.width, image.height);
      expect(text(decodeQrImage(fromRgba, image.width, image.height))).assertEqual(TOTP_URI);
    });

    it('a_matrix_that_is_not_a_symbol_is_refused', 0, () => {
      const empty: boolean[] = [];
      for (let i = 0; i < 21 * 21; i++) {
        empty.push(false);
      }
      expect(decodeQrMatrix(empty, 21) === null).assertTrue();
      expect(decodeQrMatrix(empty, 20) === null).assertTrue();
      expect(decodeQrMatrix([], 33) === null).assertTrue();
    });
  });
}
