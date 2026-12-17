// Screen "AuditLog": The important events the app reports, newest first, or a sentence when there are none.
// It ports com.beemdevelopment.aegis.ui.fragments.preferences.AuditLogPreferencesFragment with the rows of
// card_audit_log.xml and the empty state of fragment_audit_log.xml: an event's icon, title, description, the
// entry it refers to and when it happened; a sentence with the timeline icon when nothing was reported.
// Keep the root id 'page_AuditLog', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content).
import { common } from '@kit.AbilityKit';
import { AppColors, Space } from '../theme/Theme';
import { AppBar, EmptyState, Icons } from '../kit/Kit';
import { AuditLogItem, AuditLogRow } from '../components/auditlog/AuditLogRow';
import { AuditEventType, AuditLog, AuditLogEntry } from '../model/AuditLog';
import { VaultStore } from '../model/VaultStore';

@ComponentV2
export struct AuditLogPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  /** The events, newest first, each already resolved to what its row shows. */
  @Local items: AuditLogItem[] = [];

  aboutToAppear(): void {
    // The entry ability inits every store before the first page; this covers the screen opened on its own.
    VaultStore.getInstance().init(this.getUIContext().getHostContext() as common.Context);
    this.reload();
  }

  /** The log is append-only and the screen only reads it, so it is read again whenever the screen is shown. */
  private reload(): void {
    const items: AuditLogItem[] = [];
    for (const entry of AuditLog.getInstance().getEntries()) {
      items.push(this.toItem(entry));
    }
    this.items = items;
  }

  /** One event: its kind's title, description, icon and colour, the entry it names, and when it happened. */
  private toItem(entry: AuditLogEntry): AuditLogItem {
    const item = new AuditLogItem();
    item.symbol = this.eventSymbol(entry.eventType);
    item.title = this.eventTitle(entry.eventType);
    item.description = this.eventDescription(entry.eventType);
    item.error = entry.eventType === AuditEventType.VAULT_UNLOCK_FAILED_PASSWORD
      || entry.eventType === AuditEventType.VAULT_UNLOCK_FAILED_BIOMETRICS;
    let referenceValue = '';
    if (entry.reference.length > 0) {
      item.showReference = true;
      const referenced = VaultStore.getInstance().getEntry(entry.reference);
      if (referenced !== null) {
        referenceValue = `${referenced.issuer} (${referenced.name})`;
      } else {
        item.referenceDeleted = true;
      }
    }
    item.reference = referenceValue;
    item.timestamp = new Date(entry.timestamp).toLocaleString();
    // The key holds every value the row shows: a row kept under an unchanged key would keep an old name.
    item.key = `${entry.id}_${entry.eventType}_${entry.reference}_${referenceValue}`;
    return item;
  }

  /** The original's `EventType.getEventTitleRes`: the event's heading, "Unknown event type" for a kind it lacks. */
  private eventTitle(type: number): ResourceStr {
    switch (type) {
      case AuditEventType.VAULT_UNLOCKED:
        return $r('app.string.event_title_vault_unlocked');
      case AuditEventType.VAULT_BACKUP_CREATED:
        return $r('app.string.event_title_backup_created');
      case AuditEventType.VAULT_ANDROID_BACKUP_CREATED:
        return $r('app.string.event_title_android_backup_created');
      case AuditEventType.VAULT_EXPORTED:
        return $r('app.string.event_title_vault_exported');
      case AuditEventType.ENTRY_SHARED:
        return $r('app.string.event_title_entry_shared');
      case AuditEventType.VAULT_UNLOCK_FAILED_PASSWORD:
        return $r('app.string.event_title_vault_unlock_failed_password');
      case AuditEventType.VAULT_UNLOCK_FAILED_BIOMETRICS:
        return $r('app.string.event_title_vault_unlock_failed_biometrics');
      default:
        return $r('app.string.event_unknown');
    }
  }

  /** The original's `getEventTypeDescriptionRes`: the line under the heading, in the same words. */
  private eventDescription(type: number): ResourceStr {
    switch (type) {
      case AuditEventType.VAULT_UNLOCKED:
        return $r('app.string.event_description_vault_unlocked');
      case AuditEventType.VAULT_BACKUP_CREATED:
        return $r('app.string.event_description_backup_created');
      case AuditEventType.VAULT_ANDROID_BACKUP_CREATED:
        return $r('app.string.event_description_android_backup_created');
      case AuditEventType.VAULT_EXPORTED:
        return $r('app.string.event_description_vault_exported');
      case AuditEventType.ENTRY_SHARED:
        return $r('app.string.event_description_entry_shared');
      case AuditEventType.VAULT_UNLOCK_FAILED_PASSWORD:
        return $r('app.string.event_description_vault_unlock_failed_password');
      case AuditEventType.VAULT_UNLOCK_FAILED_BIOMETRICS:
        return $r('app.string.event_description_vault_unlock_failed_biometrics');
      default:
        return $r('app.string.event_unknown');
    }
  }

  /** The original's `getIconResource`: the event's icon, from the kit by its meaning. */
  private eventSymbol(type: number): Resource {
    switch (type) {
      case AuditEventType.VAULT_UNLOCKED:
        return Icons.unlock;
      case AuditEventType.VAULT_BACKUP_CREATED:
      case AuditEventType.VAULT_ANDROID_BACKUP_CREATED:
        return Icons.archive;
      case AuditEventType.VAULT_EXPORTED:
        return Icons.upload;
      case AuditEventType.ENTRY_SHARED:
        return Icons.share;
      case AuditEventType.VAULT_UNLOCK_FAILED_PASSWORD:
      case AuditEventType.VAULT_UNLOCK_FAILED_BIOMETRICS:
        return Icons.lock;
      default:
        return Icons.info;
    }
  }

  /** The events, newest first, as the original's RecyclerView lays them out (8dp between the cards). */
  @Builder
  auditList() {
    List({ space: Space.s }) {
      ForEach(this.items, (item: AuditLogItem, index: number) => {
        ListItem() {
          AuditLogRow({
            index: index,
            symbol: item.symbol,
            title: item.title,
            description: item.description,
            reference: item.reference,
            showReference: item.showReference,
            referenceDeleted: item.referenceDeleted,
            timestamp: item.timestamp,
            error: item.error,
          })
        }
      }, (item: AuditLogItem) => item.key)
    }
    .id('audit_list')
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .padding({ left: Space.s, right: Space.s, top: Space.s, bottom: Space.s })
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          AppBar({
            title: $r('app.string.title_AuditLog'),
            onBack: () => { this.pathStack.pop(); },
          })
          if (this.items.length === 0) {
            EmptyState({
              symbol: Icons.history,
              eid: 'audit_empty',
              title: $r('app.string.no_events_title'),
              message: $r('app.string.no_events_description'),
            })
          } else {
            this.auditList()
          }
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .onShown(() => { this.reload(); })
    .id('page_AuditLog')
  }
}
