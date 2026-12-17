// Screen "Behavior": How the app behaves when the entry list is used: search focus and fields, copy behavior,
// minimize on copy, haptics, group multi-select, highlighting and pausing. It ports the original's
// com.beemdevelopment.aegis.ui.fragments.preferences.BehaviorPreferencesFragment
// (app/src/main/res/xml/preferences_behavior.xml), whose rows are, in order: focus search, search behavior,
// minimize on copy, copy behavior, haptic feedback, multiselect groups, highlight tokens and freeze tokens.
// Keep the root id 'page_Behavior', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { common } from '@kit.AbilityKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { AppBar, ChoiceRow, ContentDialog, Icons, PrimaryButton, TextButton, ToggleRow } from '../kit/Kit';
import { COPY_DOUBLETAP, COPY_NEVER, COPY_SINGLETAP, Prefs } from '../model/Prefs';
import { SEARCH_IN_GROUPS, SEARCH_IN_ISSUER, SEARCH_IN_NAME, SEARCH_IN_NOTE } from '../model/Sort';
import { VaultStore } from '../model/VaultStore';
import { BehaviorValueRow } from '../components/behavior/BehaviorValueRow';

/** The original's `Preferences.SEARCH_BEHAVIOR_SETTINGS`: the fields the search looks in, in the dialog's order. */
const SEARCH_MASK_ORDER: number[] = [SEARCH_IN_ISSUER, SEARCH_IN_NAME, SEARCH_IN_NOTE, SEARCH_IN_GROUPS];
/** The option's name per field, the original's `pref_search_behavior_types` array. */
const SEARCH_LABELS: Resource[] = [
  $r('app.string.pref_search_behavior_type_issuer'),
  $r('app.string.pref_search_behavior_type_name'),
  $r('app.string.pref_search_behavior_type_note'),
  $r('app.string.pref_search_behavior_type_groups'),
];
/** The copy behaviors the dialog offers, the original's `copy_behavior_titles` order (its ordinals). */
const COPY_BEHAVIORS: number[] = [COPY_NEVER, COPY_SINGLETAP, COPY_DOUBLETAP];
const COPY_TITLES: Resource[] = [
  $r('app.string.pref_copy_behavior_never'),
  $r('app.string.pref_copy_behavior_single_tap'),
  $r('app.string.pref_copy_behavior_double_tap'),
];

@ComponentV2
export struct BehaviorPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  private prefs: Prefs = Prefs.getInstance();

  @Local focusSearch: boolean = false;
  @Local searchMask: number = SEARCH_IN_ISSUER | SEARCH_IN_NAME;
  @Local minimizeOnCopy: boolean = false;
  @Local copyBehavior: number = COPY_NEVER;
  @Local hapticFeedback: boolean = true;
  @Local groupsMultiselect: boolean = false;
  @Local highlightEntry: boolean = false;
  @Local pauseEntry: boolean = false;

  // The two dialogs are the system's own, shown by these booleans (ContentDialog draws nothing where it stands).
  @Local searchShown: boolean = false;
  @Local copyShown: boolean = false;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.Context;
    VaultStore.getInstance().init(context);
    this.reload();
  }

  /** Every row shows what the store holds, so coming back to the screen reads it again. */
  private reload(): void {
    this.focusSearch = this.prefs.isFocusSearchEnabled();
    this.searchMask = this.prefs.getSearchBehaviorMask();
    this.minimizeOnCopy = this.prefs.isMinimizeOnCopyEnabled();
    this.copyBehavior = this.prefs.getCopyBehavior();
    this.hapticFeedback = this.prefs.isHapticFeedbackEnabled();
    this.groupsMultiselect = this.prefs.isGroupMultiselectEnabled();
    this.highlightEntry = this.prefs.isEntryHighlightEnabled();
    this.pauseEntry = this.prefs.isPauseFocusedEnabled();
  }

  private label(id: number): string {
    const context = this.getUIContext().getHostContext() as common.Context;
    return context.resourceManager.getStringSync(id);
  }

  /** The enabled fields' names, lower-cased and joined, as the original's search behavior summary builds them. */
  private searchFieldsText(): string {
    const parts: string[] = [];
    for (let i = 0; i < SEARCH_MASK_ORDER.length; i++) {
      const mask = SEARCH_MASK_ORDER[i];
      if ((this.searchMask & mask) === mask) {
        parts.push(this.label(SEARCH_LABELS[i].id).toLowerCase());
      }
    }
    return parts.join(', ');
  }

  private searchSummary(): ResourceStr {
    return $r('app.string.pref_search_behavior_summary', this.searchFieldsText());
  }

  /** The original's copy behavior summary: "Selected: <its title>". */
  private copySummary(): string {
    const index = this.copyBehavior >= 0 && this.copyBehavior < COPY_TITLES.length ? this.copyBehavior : COPY_NEVER;
    return `${this.label($r('app.string.selected').id)}: ${this.label(COPY_TITLES[index].id)}`;
  }

  private searchMaskAt(index: number): number {
    return SEARCH_MASK_ORDER[index];
  }

  private toggleSearchType(type: number): void {
    this.searchMask = (this.searchMask & type) === type ? (this.searchMask & ~type) : (this.searchMask | type);
  }

  /** The dialog refuses to be accepted with no field chosen, as the original's positive button does. */
  private saveSearchBehavior(): void {
    if (this.searchMask === 0) {
      return;
    }
    this.prefs.setSearchBehaviorMask(this.searchMask);
    this.searchShown = false;
  }

  private pickCopyBehavior(behavior: number): void {
    this.prefs.setCopyBehavior(behavior);
    this.copyBehavior = behavior;
    this.copyShown = false;
  }

  /** One field of the search behavior dialog: a checkbox (the original's multi-select), the name, a tap turns it. */
  @Builder
  searchChoice(index: number, eid: string) {
    Row({ space: Space.m }) {
      // A checkbox the original draws on every row: an empty ring when off, a filled check when on.
      SymbolGlyph((this.searchMask & this.searchMaskAt(index)) === this.searchMaskAt(index)
        ? Icons.checkCircleFilled : Icons.circle)
        .fontSize(Size.icon - 4)
        .fontColor([(this.searchMask & this.searchMaskAt(index)) === this.searchMaskAt(index)
          ? AppColors.brand : AppColors.iconSecondary])
        .hitTestBehavior(HitTestMode.None)
      Text(SEARCH_LABELS[index])
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .id(eid)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.s })
    .onClick(() => { this.toggleSearchType(SEARCH_MASK_ORDER[index]); })
  }

  @Builder
  searchDialogContent() {
    Column({ space: Space.xs }) {
      this.searchChoice(0, 'search_behavior_issuer')
      this.searchChoice(1, 'search_behavior_name')
      this.searchChoice(2, 'search_behavior_note')
      this.searchChoice(3, 'search_behavior_groups')
      Row({ space: Space.m }) {
        TextButton({
          label: $r('app.string.kit_cancel'),
          eid: 'search_behavior_cancel',
          onTap: () => { this.searchShown = false; },
        })
        Blank()
        PrimaryButton({
          label: $r('app.string.kit_ok'),
          eid: 'search_behavior_ok',
          fill: false,
          isEnabled: this.searchMask !== 0,
          onTap: () => { this.saveSearchBehavior(); },
        })
      }
      .width('100%')
      .margin({ top: Space.m })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  copyDialogContent() {
    Column({ space: Space.xs }) {
      ChoiceRow({
        title: COPY_TITLES[0],
        selected: this.copyBehavior === COPY_NEVER,
        eid: 'copy_behavior_never',
        onTap: () => { this.pickCopyBehavior(COPY_NEVER); },
      })
      ChoiceRow({
        title: COPY_TITLES[1],
        selected: this.copyBehavior === COPY_SINGLETAP,
        eid: 'copy_behavior_single_tap',
        onTap: () => { this.pickCopyBehavior(COPY_SINGLETAP); },
      })
      ChoiceRow({
        title: COPY_TITLES[2],
        selected: this.copyBehavior === COPY_DOUBLETAP,
        eid: 'copy_behavior_double',
        onTap: () => { this.pickCopyBehavior(COPY_DOUBLETAP); },
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  group() {
    Column() {
      ToggleRow({
        title: $r('app.string.pref_focus_search'),
        subtitle: $r('app.string.pref_focus_search_summary'),
        isOn: this.focusSearch,
        eid: 'behavior_focus_search',
        onChange: (isOn: boolean) => {
          this.focusSearch = isOn;
          this.prefs.setFocusSearchEnabled(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      BehaviorValueRow({
        title: $r('app.string.pref_search_behavior_title'),
        summary: this.searchSummary(),
        summaryId: 'behavior_search_behavior',
        onTap: () => {
          this.searchMask = this.prefs.getSearchBehaviorMask();
          this.searchShown = true;
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_minimize_on_copy_title'),
        subtitle: $r('app.string.pref_minimize_on_copy_summary'),
        isOn: this.minimizeOnCopy,
        eid: 'behavior_minimize_on_copy',
        onChange: (isOn: boolean) => {
          this.minimizeOnCopy = isOn;
          this.prefs.setMinimizeOnCopyEnabled(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      BehaviorValueRow({
        title: $r('app.string.pref_copy_behavior_title'),
        summary: this.copySummary(),
        summaryId: 'behavior_copy_behavior',
        onTap: () => {
          this.copyBehavior = this.prefs.getCopyBehavior();
          this.copyShown = true;
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_haptic_feedback_title'),
        subtitle: $r('app.string.pref_haptic_feedback_summary'),
        isOn: this.hapticFeedback,
        eid: 'behavior_haptic_feedback',
        onChange: (isOn: boolean) => {
          this.hapticFeedback = isOn;
          this.prefs.setHapticFeedbackEnabled(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_groups_multiselect_title'),
        subtitle: $r('app.string.pref_groups_multiselect_summary'),
        isOn: this.groupsMultiselect,
        eid: 'behavior_groups_multiselect',
        onChange: (isOn: boolean) => {
          this.groupsMultiselect = isOn;
          this.prefs.setGroupMultiselectEnabled(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_highlight_entry_title'),
        subtitle: $r('app.string.pref_highlight_entry_summary'),
        isOn: this.highlightEntry,
        eid: 'behavior_highlight_entry',
        onChange: (isOn: boolean) => {
          this.highlightEntry = isOn;
          this.prefs.setEntryHighlightEnabled(isOn);
        },
      })
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ToggleRow({
        title: $r('app.string.pref_pause_entry_title'),
        subtitle: $r('app.string.pref_pause_entry_summary'),
        isOn: this.pauseEntry,
        eid: 'behavior_pause_entry',
        onChange: (isOn: boolean) => {
          this.pauseEntry = isOn;
          this.prefs.setPauseFocusedEnabled(isOn);
        },
      })
    }
    .width('100%')
    .backgroundColor(AppColors.surface)
    .borderRadius(Radius.l)
    .clip(true)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Behavior'), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            Column() {
              this.group()
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xl })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        // The two dialogs, last in the Stack: each draws nothing here and is shown by its boolean.
        ContentDialog({
          shown: this.searchShown,
          title: $r('app.string.pref_search_behavior_prompt'),
          showCancel: false,
          eid: 'search_behavior_dialog',
          onClose: () => { this.searchShown = false; },
          content: () => { this.searchDialogContent(); },
        })
        ContentDialog({
          shown: this.copyShown,
          title: $r('app.string.choose_copy_behavior'),
          eid: 'copy_behavior_dialog',
          onClose: () => { this.copyShown = false; },
          content: () => { this.copyDialogContent(); },
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onShown(() => { this.reload(); })
    .id('page_Behavior')
  }
}
