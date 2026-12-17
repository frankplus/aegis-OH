/**
 * The plain enum values the settings screens pick between, with the original's ordinals and key names
 * (`Preferences.AUTO_LOCK_*`, `Theme`, `ViewMode`, `AccountNamePosition`, `CopyBehavior`,
 * `Preferences.CodeGrouping`, `PassReminderFreq`). Kept apart from `Prefs.ets`, which is only the
 * key-value file, so neither outgrows its file.
 */

/** `Preferences.AUTO_LOCK_*`: the triggers the auto-lock mask is made of. */
export const AUTO_LOCK_OFF: number = 1 << 0;
export const AUTO_LOCK_ON_BACK_BUTTON: number = 1 << 1;
export const AUTO_LOCK_ON_MINIMIZE: number = 1 << 2;
export const AUTO_LOCK_ON_DEVICE_LOCK: number = 1 << 3;

/** The original's `Theme` ordinal. */
export const THEME_LIGHT: number = 0;
export const THEME_DARK: number = 1;
export const THEME_AMOLED: number = 2;
export const THEME_SYSTEM: number = 3;
export const THEME_SYSTEM_AMOLED: number = 4;

/** The original's `ViewMode` ordinal. */
export const VIEW_NORMAL: number = 0;
export const VIEW_COMPACT: number = 1;
export const VIEW_SMALL: number = 2;
export const VIEW_TILES: number = 3;

/** The original's `AccountNamePosition` ordinal. */
export const ACCOUNT_NAME_HIDDEN: number = 0;
export const ACCOUNT_NAME_END: number = 1;
export const ACCOUNT_NAME_BELOW: number = 2;

/** The original's `CopyBehavior` ordinal. */
export const COPY_NEVER: number = 0;
export const COPY_SINGLETAP: number = 1;
export const COPY_DOUBLETAP: number = 2;

/** The original's `Preferences.CodeGrouping` names (the order of its dialog). */
export const CODE_GROUPING_NAMES: string[] = [
  'HALVES', 'NO_GROUPING', 'GROUPING_TWOS', 'GROUPING_THREES', 'GROUPING_FOURS',
];

/** The original's group sizes: HALVES splits the code in two, NO_GROUPING leaves it whole. */
export const CODE_GROUP_HALVES: number = -1;
export const CODE_GROUP_NONE: number = 0;

/** `pref_code_group_size_string` (a CodeGrouping name) as the number its formatter takes. */
export function codeGroupSize(name: string): number {
  if (name === 'HALVES') {
    return CODE_GROUP_HALVES;
  }
  if (name === 'NO_GROUPING') {
    return CODE_GROUP_NONE;
  }
  if (name === 'GROUPING_TWOS') {
    return 2;
  }
  if (name === 'GROUPING_FOURS') {
    return 4;
  }
  return 3;
}

/** The original's `PassReminderFreq` ordinal. */
export const PASS_REMINDER_NEVER: number = 0;
export const PASS_REMINDER_WEEKLY: number = 1;
export const PASS_REMINDER_BIWEEKLY: number = 2;
export const PASS_REMINDER_MONTHLY: number = 3;
export const PASS_REMINDER_QUARTERLY: number = 4;
