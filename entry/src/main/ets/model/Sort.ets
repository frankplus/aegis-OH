/**
 * The list's order and its search, the original's `SortCategory` and `EntryAdapter`'s filtering.
 *
 * The seven sort modes are the entries of the original's sort menu, in its own order, and each keeps the
 * comparators of `helpers/comparators`: a mode sorts by its own key and favourites come first whatever
 * the mode is (the original sorts by the category, then by favourite).
 *
 * The search is the original's: the query is lower-cased and split on whitespace, and an entry stays when
 * every token is found in at least one of the fields the search behavior mask allows.
 */

import { VaultEntryData, VaultGroupData } from './VaultEntry';

export enum SortCategory {
  CUSTOM = 0,
  ACCOUNT = 1,
  ACCOUNT_REVERSED = 2,
  ISSUER = 3,
  ISSUER_REVERSED = 4,
  USAGE_COUNT = 5,
  LAST_USED = 6,
}

/** The original's `SortCategory.fromInteger`: an ordinal out of the preferences, back to the mode. */
export function sortCategoryFromOrdinal(value: number): SortCategory {
  if (value >= SortCategory.CUSTOM && value <= SortCategory.LAST_USED) {
    return value as SortCategory;
  }
  return SortCategory.CUSTOM;
}

/** The original's `Preferences.SEARCH_IN_*` bits. */
export const SEARCH_IN_ISSUER: number = 1;
export const SEARCH_IN_NAME: number = 2;
export const SEARCH_IN_NOTE: number = 4;
export const SEARCH_IN_GROUPS: number = 8;
export const SEARCH_BEHAVIOR_DEFAULT: number = SEARCH_IN_ISSUER | SEARCH_IN_NAME;

/** Java's `String.compareToIgnoreCase`, which is what the original's comparators use. */
function compareIgnoreCase(a: string, b: string): number {
  const la = a.toLowerCase();
  const lb = b.toLowerCase();
  if (la < lb) {
    return -1;
  }
  if (la > lb) {
    return 1;
  }
  return 0;
}

function accountThenIssuer(a: VaultEntryData, b: VaultEntryData): number {
  const byName = compareIgnoreCase(a.name, b.name);
  return byName !== 0 ? byName : compareIgnoreCase(a.issuer, b.issuer);
}

function issuerThenAccount(a: VaultEntryData, b: VaultEntryData): number {
  const byIssuer = compareIgnoreCase(a.issuer, b.issuer);
  return byIssuer !== 0 ? byIssuer : compareIgnoreCase(a.name, b.name);
}

/**
 * The entries in the order the list shows them: the mode's comparator, and then favourites first.
 * `CUSTOM` is the vault's own order, with favourites lifted to the top as every mode does.
 */
export function sortEntries(entries: VaultEntryData[], category: SortCategory): VaultEntryData[] {
  const copy = entries.slice();
  if (category === SortCategory.ACCOUNT) {
    copy.sort(accountThenIssuer);
  } else if (category === SortCategory.ACCOUNT_REVERSED) {
    copy.sort((a, b) => accountThenIssuer(b, a));
  } else if (category === SortCategory.ISSUER) {
    copy.sort(issuerThenAccount);
  } else if (category === SortCategory.ISSUER_REVERSED) {
    copy.sort((a, b) => issuerThenAccount(b, a));
  } else if (category === SortCategory.USAGE_COUNT) {
    copy.sort((a, b) => b.usageCount - a.usageCount);
  } else if (category === SortCategory.LAST_USED) {
    copy.sort((a, b) => b.lastUsedTimestamp - a.lastUsedTimestamp);
  }
  // The original's FavoriteComparator, applied last: a stable sort keeps the mode's order inside each half.
  copy.sort((a, b) => (a.favorite === b.favorite ? 0 : (a.favorite ? -1 : 1)));
  return copy;
}

/** The group names an entry belongs to, for the group half of the search. */
function groupNamesOf(entry: VaultEntryData, groups: VaultGroupData[]): string[] {
  const out: string[] = [];
  for (const g of groups) {
    if (entry.groups.includes(g.uuid)) {
      out.push(g.name);
    }
  }
  return out;
}

/** One entry against the query and the group filter, as the original's `EntryAdapter.isEntryFiltered`. */
function isFiltered(entry: VaultEntryData, tokens: string[], mask: number,
  groups: VaultGroupData[], groupFilter: string[]): boolean {
  if (tokens.length > 0) {
    const issuer = entry.issuer.toLowerCase();
    const name = entry.name.toLowerCase();
    const note = entry.note.toLowerCase();
    const groupNames = (mask & SEARCH_IN_GROUPS) !== 0
      ? groupNamesOf(entry, groups).map((n) => n.toLowerCase())
      : [];
    for (const token of tokens) {
      let hit = false;
      if ((mask & SEARCH_IN_ISSUER) !== 0 && issuer.includes(token)) {
        hit = true;
      }
      if (!hit && (mask & SEARCH_IN_NAME) !== 0 && name.includes(token)) {
        hit = true;
      }
      if (!hit && (mask & SEARCH_IN_NOTE) !== 0 && note.includes(token)) {
        hit = true;
      }
      if (!hit && (mask & SEARCH_IN_GROUPS) !== 0) {
        hit = groupNames.some((n) => n.includes(token));
      }
      if (!hit) {
        return true;
      }
    }
  }
  if (groupFilter.length > 0) {
    const noGroup = groupFilter.includes('');
    const uuids = groupFilter.filter((g) => g.length > 0);
    if (entry.groups.length === 0 && !noGroup) {
      return true;
    }
    if (entry.groups.length > 0 && !entry.groups.some((g) => uuids.includes(g))) {
      return true;
    }
  }
  return false;
}

/**
 * What the list shows: the entries the query and the group filter keep, in the mode's order.
 * `groupFilter` holds the picked group uuids and the empty string for the original's "No group" chip.
 */
export function visibleEntries(entries: VaultEntryData[], query: string, mask: number,
  groups: VaultGroupData[], groupFilter: string[], category: SortCategory): VaultEntryData[] {
  const trimmed = query.trim().toLowerCase();
  const tokens = trimmed.length > 0 ? trimmed.split(/\s+/) : [];
  const kept: VaultEntryData[] = [];
  for (const entry of entries) {
    if (!isFiltered(entry, tokens, mask, groups, groupFilter)) {
      kept.push(entry);
    }
  }
  return sortEntries(kept, category);
}
