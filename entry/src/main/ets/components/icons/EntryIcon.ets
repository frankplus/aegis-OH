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

// Rows with the same icon must wait for the first writer to close the file.
const pendingIcons: Map<string, Promise<string>> = new Map<string, Promise<string>>();

/** The file the entry's icon is cached in; '' when the entry has no icon. */
export async function cachedIconPath(context: common.Context, icon: string, iconMime: string,
  iconHash: string): Promise<string> {
  if (icon.length === 0) {
    return '';
  }
  const ext = iconMime === 'image/svg+xml' ? 'svg' : (iconMime === 'image/png' ? 'png' : 'jpg');
  const dir = `${context.filesDir}/icon_cache`;
  const path = `${dir}/${iconHash.length > 0 ? iconHash : 'icon'}.${ext}`;
  const pending = pendingIcons.get(path);
  if (pending !== undefined) {
    return pending;
  }
  const task: Promise<string> = cacheIcon(dir, path, icon);
  pendingIcons.set(path, task);
  try {
    return await task;
  } finally {
    pendingIcons.delete(path);
  }
}

async function cacheIcon(dir: string, path: string, icon: string): Promise<string> {
  try {
    if (await fs.access(path)) {
      return path;
    }
    await fs.mkdir(dir, true);
    const file: fs.File = await fs.open(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      await fs.write(file.fd, base64Decode(icon).buffer as ArrayBuffer);
    } finally {
      await fs.close(file);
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

  private loadId: number = 0;

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('path', 'icon', 'dim')
  onChanged(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const id: number = ++this.loadId;
    let source = this.path;
    if (source.length === 0 && this.icon.length > 0) {
      const context = this.getUIContext().getHostContext() as common.Context;
      source = await cachedIconPath(context, this.icon, this.iconMime, this.iconHash);
      if (id !== this.loadId) {
        return;
      }
    }
    if (source.length === 0) {
      this.pixel = undefined;
      return;
    }
    try {
      const imageSource = image.createImageSource(source);
      const pixel: PixelMap = await imageSource.createPixelMap({
        desiredSize: { width: this.dim, height: this.dim },
      });
      if (id !== this.loadId) {
        await pixel.release();
        return;
      }
      this.pixel = pixel;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'an icon could not be read: %{public}s', JSON.stringify(e));
      if (id === this.loadId) {
        this.pixel = undefined;
      }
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
