// Screen "About": "About". The version of Aegis this port is made from, its authors and links, the
// licence, the changelog and the third-party licences. It ports the original's `AboutActivity`: a
// pushed activity with a back arrow over a scrolling column of cards (the app and its version, the
// authors and their links, and the support section). Keep the root id 'page_About', the pathStack
// consumer and this frame (Stack > Column > AppBar, then the content): the factory's walker and the
// navigation host rely on them. The kit's overlay parts (ContentDialog) go last in the Stack.
import { common, Want } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Space, Type } from '../theme/Theme';
import { AppBar, ContentDialog, Icons, SectionHeader, Snackbar } from '../kit/Kit';
import {
  AEGIS_VERSION,
  ABOUT_GITHUB,
  ABOUT_WEBSITE_ALEXANDER,
  ABOUT_GITHUB_MICHAEL,
  ABOUT_MAIL,
  ABOUT_WEBSITE_BEEMDEVELOPMENT,
  ABOUT_PLAYSTORE,
} from '../model/AboutInfo';
import { AboutRow } from '../components/about/AboutRow';
import {
  ABOUT_AUTHOR_ALEXANDER,
  ABOUT_AUTHOR_MICHAEL,
  ABOUT_CHANGELOG_FILE,
  ABOUT_COUNTRY_NETHERLANDS,
  ABOUT_LICENSE_FILE,
  ABOUT_ORG_NAME,
  ABOUT_VERSION_LABEL,
  ABOUT_WHATS_NEW,
  readRawText,
} from '../components/about/AboutTexts';

const DOMAIN = 0x0001;
const TAG = 'About';
/** The app icon at the head of the first card (the original's 35 dp launcher image). */
const LOGO_SIZE: number = 40;
/** How long a message stays at the bottom. */
const MESSAGE_MILLIS: number = 3000;
/** How tall the scrolling licence and changelog dialogs grow before they scroll. */
const DIALOG_MAX_HEIGHT: number = 320;

@ComponentV2
export struct AboutPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** The licence notice, read from the bundled `about_license.txt`. */
  @Local licenseText: ResourceStr = '';
  /** The changelog, read from the bundled `about_changelog.txt`. */
  @Local changelogText: ResourceStr = '';
  @Local licenseShown: boolean = false;
  @Local changelogShown: boolean = false;
  @Local message: ResourceStr = '';
  private messageTimer: number = -1;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    const license = readRawText(context, ABOUT_LICENSE_FILE);
    this.licenseText = license.length > 0 ? license : $r('app.string.license_description');
    const changelog = readRawText(context, ABOUT_CHANGELOG_FILE);
    this.changelogText = changelog.length > 0 ? changelog : $r('app.string.changelog');
  }

  aboutToDisappear(): void {
    if (this.messageTimer >= 0) {
      clearTimeout(this.messageTimer);
      this.messageTimer = -1;
    }
  }

  /** The original's `copyToClipboard`: the version goes to the clipboard and a message appears. */
  private copyVersion(): void {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, AEGIS_VERSION);
      pasteboard.getSystemPasteboard().setDataSync(data);
      this.showMessage($r('app.string.version_copied'));
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'the clipboard failed: %{public}s', JSON.stringify(e));
      this.showMessage($r('app.string.error_occurred'));
    }
  }

  /** The original's `openUrl`: the link opens in the browser, as a browsable view-data want. */
  private openUrl(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const want: Want = {
      action: 'ohos.want.action.viewData',
      uri: url,
      entities: ['entity.system.browsable'],
    };
    context.startAbility(want).catch((e: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'opening a link failed: %{public}s', JSON.stringify(e));
      this.showMessage($r('app.string.error_occurred'));
    });
  }

  /** The original's `openMail`: a `mailto:` want for the Beem Development address. */
  private openMail(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const want: Want = {
      action: 'ohos.want.action.sendToData',
      uri: 'mailto:' + ABOUT_MAIL,
    };
    context.startAbility(want).catch((e: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'opening the mail app failed: %{public}s', JSON.stringify(e));
      this.showMessage($r('app.string.error_occurred'));
    });
  }

  private showMessage(message: ResourceStr): void {
    this.message = message;
    if (this.messageTimer >= 0) {
      clearTimeout(this.messageTimer);
    }
    this.messageTimer = setTimeout(() => {
      this.message = '';
      this.messageTimer = -1;
    }, MESSAGE_MILLIS);
  }

  @Builder
  appCard() {
    Column() {
      Row({ space: Space.l }) {
        Image($r('app.media.foreground'))
          .width(LOGO_SIZE)
          .height(LOGO_SIZE)
          .objectFit(ImageFit.Contain)
        Text($r('app.string.app_name_full'))
          .fontSize(Type.subtitle)
          .fontColor(AppColors.textPrimary)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: Space.l, right: Space.l, top: Space.l, bottom: Space.l })

      Divider().color(AppColors.divider)

      AboutRow({
        symbol: Icons.info,
        title: ABOUT_VERSION_LABEL,
        subtitle: AEGIS_VERSION,
        eid: 'about_version_row',
        subtitleId: 'about_version',
        onTap: () => { this.copyVersion(); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.history,
        title: $r('app.string.changelog'),
        subtitle: ABOUT_WHATS_NEW,
        eid: 'about_changelog',
        onTap: () => { this.changelogShown = true; },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.link,
        title: $r('app.string.github'),
        subtitle: $r('app.string.github_description'),
        eid: 'about_github',
        onTap: () => { this.openUrl(ABOUT_GITHUB); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.document,
        title: $r('app.string.license'),
        subtitle: $r('app.string.license_description'),
        eid: 'about_license',
        onTap: () => { this.licenseShown = true; },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.numberedList,
        title: $r('app.string.third_party_licenses'),
        subtitle: $r('app.string.third_party_licenses_description'),
        eid: 'about_third_party_licenses',
        onTap: () => { this.pathStack.pushPathByName('Licenses', null); },
      })
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  @Builder
  authorsCard() {
    Column() {
      SectionHeader({ title: ABOUT_ORG_NAME })
      AboutRow({
        symbol: Icons.person,
        title: ABOUT_AUTHOR_ALEXANDER,
        subtitle: ABOUT_COUNTRY_NETHERLANDS,
        eid: 'about_author_alexander',
        onTap: () => { this.openUrl(ABOUT_WEBSITE_ALEXANDER); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.person,
        title: ABOUT_AUTHOR_MICHAEL,
        subtitle: ABOUT_COUNTRY_NETHERLANDS,
        eid: 'about_author_michael',
        onTap: () => { this.openUrl(ABOUT_GITHUB_MICHAEL); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.mail,
        title: $r('app.string.email_us'),
        eid: 'about_email',
        onTap: () => { this.openMail(); },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      AboutRow({
        symbol: Icons.openExternal,
        title: $r('app.string.visit_website'),
        eid: 'about_website',
        onTap: () => { this.openUrl(ABOUT_WEBSITE_BEEMDEVELOPMENT); },
      })
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  @Builder
  supportCard() {
    Column() {
      SectionHeader({ title: $r('app.string.about_support') })
      AboutRow({
        symbol: Icons.star,
        title: $r('app.string.support_rate'),
        subtitle: $r('app.string.support_rate_description'),
        eid: 'about_rate',
        onTap: () => { this.openUrl(ABOUT_PLAYSTORE); },
      })
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  @Builder
  licenseContent() {
    Scroll() {
      Text(this.licenseText)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .width('100%')
    }
    .constraintSize({ maxHeight: DIALOG_MAX_HEIGHT })
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  changelogContent() {
    Scroll() {
      Text(this.changelogText)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .width('100%')
    }
    .constraintSize({ maxHeight: DIALOG_MAX_HEIGHT })
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_About'), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            Column({ space: Space.m }) {
              this.appCard()
              this.authorsCard()
              this.supportCard()
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.xl })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        if (this.message !== '') {
          Snackbar({ message: this.message, eid: 'version_copied', lifted: false })
        }

        ContentDialog({
          shown: this.licenseShown,
          title: $r('app.string.license'),
          confirmLabel: $r('app.string.kit_ok'),
          showCancel: false,
          eid: 'about_license_dialog',
          onConfirm: () => { this.licenseShown = false; },
          onClose: () => { this.licenseShown = false; },
          content: () => { this.licenseContent(); },
        })

        ContentDialog({
          shown: this.changelogShown,
          title: $r('app.string.changelog'),
          confirmLabel: $r('app.string.kit_ok'),
          showCancel: false,
          eid: 'about_changelog_dialog',
          onConfirm: () => { this.changelogShown = false; },
          onClose: () => { this.changelogShown = false; },
          content: () => { this.changelogContent(); },
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_About')
  }
}
