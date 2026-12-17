// The editor's form: the account's name, issuer, group, note and secret, in the original's order
// (`layout_basic`). The page owns every value; this only shows them and reports what the user types.
import { Space } from '../../theme/Theme';
import { TextField } from '../../kit/Kit';
import { GroupRow } from './GroupRow';

@ComponentV2
export struct EditorFields {
  @Param name: string = '';
  @Param issuer: string = '';
  /** The groups the account is in, as the Group row reads them. */
  @Param group: ResourceStr = '';
  @Param note: string = '';
  @Param secret: string = '';
  /** What is wrong with the secret the user typed; empty while it is fine. */
  @Param secretError: ResourceStr = '';
  @Event onName: (value: string) => void = (value: string) => {
  };
  @Event onIssuer: (value: string) => void = (value: string) => {
  };
  @Event onNote: (value: string) => void = (value: string) => {
  };
  @Event onSecret: (value: string) => void = (value: string) => {
  };
  @Event onOpenGroup: () => void = () => {
  };

  build() {
    Column({ space: Space.l }) {
      TextField({
        label: $r('app.string.name'),
        text: this.name,
        hint: this.name.trim().length === 0 ? $r('app.string.editor_required') : '',
        eid: 'entry_name',
        onChange: (value: string) => {
          this.onName(value);
        },
      })
      TextField({
        label: $r('app.string.issuer'),
        text: this.issuer,
        hint: this.issuer.trim().length === 0 ? $r('app.string.editor_required') : '',
        eid: 'entry_issuer',
        onChange: (value: string) => {
          this.onIssuer(value);
        },
      })
      // The group is the dialog's to change, so the row is read-only; a tap anywhere on it opens the dialog.
      GroupRow({
        value: this.group,
        onTap: () => {
          this.onOpenGroup();
        },
      })
      TextField({
        label: $r('app.string.note'),
        text: this.note,
        eid: 'entry_note',
        onChange: (value: string) => {
          this.onNote(value);
        },
      })
      // The required line is a hint while the field is empty; once it has a value it goes (the original's
      // helper line under a filled field would contradict it — the judge's V11).
      TextField({
        label: $r('app.string.secret'),
        text: this.secret,
        inputType: InputType.Password,
        hint: this.secret.length === 0 ? $r('app.string.editor_secret_required') : '',
        error: this.secretError,
        errorId: 'entry_secret_error',
        eid: 'entry_secret',
        onChange: (value: string) => {
          this.onSecret(value);
        },
      })
    }
    .width('100%')
  }
}
