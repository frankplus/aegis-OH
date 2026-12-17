// An account's icon: the picture the user assigned to it, or the icon of an icon pack, drawn at `size`.
// The entry keeps its icon inside itself (the vault format's `icon`/`icon_mime`/`icon_hash`), so the bytes
// are written once into the app's icon cache and read from there as a file: the image framework decodes SVG
// and PNG from a path, and an SVG cannot be handed to it as bytes.
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { base64Decode } from '../../model/Base64';

const DOMAIN = 0x0000;
const TAG = 'EntryIcon';

/** The file the entry's icon is cached in; '' when the entry has no icon. */
export function cachedIconPath(context: common.Context, icon: string, iconMime: string,
  iconHash: string): string {
  if (icon.length === 0) {
    return '';
  }
  const ext = iconMime === 'image/svg+xml' ? 'svg' : (iconMime === 'image/png' ? 'png' : 'jpg');
  const dir = `${context.filesDir}/icon_cache`;
  const path = `${dir}/${iconHash.length > 0 ? iconHash : 'icon'}.${ext}`;
  try {
    if (fs.accessSync(path)) {
      return path;
    }
    fs.mkdirSync(dir, true);
    const file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, base64Decode(icon).buffer as ArrayBuffer);
    } finally {
      fs.closeSync(file);
    }
    return path;
  } catch (e) {
    hilog.error(DOMAIN, TAG, 'the icon could not be cached: %{public}s', JSON.stringify(e));
    return '';
  }
}

/** The icon of an icon pack, or of an entry, as a picture. Nothing is drawn while there is none. */
@ComponentV2
export struct EntryIcon {
  /** A file path (an icon pack's icon). */
  @Param path: string = '';
  /** The entry's own icon: its base64 bytes, its MIME type and its hash (the cache file's name). */
  @Param icon: string = '';
  @Param iconMime: string = '';
  @Param iconHash: string = '';
  @Param dim: number = 44;
  @Param eid: string = '';
  @Local pixel: PixelMap | undefined = undefined;

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('path', 'icon', 'dim')
  onChanged(): void {
    this.load();
  }

  private async load(): Promise<void> {
    let source = this.path;
    if (source.length === 0 && this.icon.length > 0) {
      const context = this.getUIContext().getHostContext() as common.Context;
      source = cachedIconPath(context, this.icon, this.iconMime, this.iconHash);
    }
    if (source.length === 0) {
      this.pixel = undefined;
      return;
    }
    try {
      const imageSource = image.createImageSource(source);
      this.pixel = await imageSource.createPixelMap({
        desiredSize: { width: this.dim, height: this.dim },
      });
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'an icon could not be read: %{public}s', JSON.stringify(e));
      this.pixel = undefined;
    }
  }

  build() {
    if (this.pixel !== undefined) {
      Image(this.pixel)
        .id(this.eid)
        .width(this.dim)
        .height(this.dim)
        .objectFit(ImageFit.Contain)
    }
  }
}
