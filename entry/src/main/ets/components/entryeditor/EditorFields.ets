// The editor's form: the account's name, issuer, group, note and secret, in the original's order
// (`layout_basic`). The page owns every value; this only shows them and reports what the user types.
import { Space } from '../../theme/Theme';
import { TextField } from '../../kit/Kit';
import { GroupRow } from './GroupRow';
import { IconField } from './IconField';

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
      // The original's form carries no helper line under a field: the label alone, and an error only for
      // what the user typed (the secret). A "Required" line under an untouched form reads as an error.
      IconField({
        icon: $r('sys.symbol.person'),
        label: $r('app.string.name'),
        text: this.name,
        eid: 'entry_name',
        onChange: (value: string) => {
          this.onName(value);
        },
      })
      TextField({
        label: $r('app.string.issuer'),
        text: this.issuer,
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
      IconField({
        icon: $r('sys.symbol.text_alignleft'),
        label: $r('app.string.note'),
        text: this.note,
        eid: 'entry_note',
        onChange: (value: string) => {
          this.onNote(value);
        },
      })
      IconField({
        icon: $r('sys.symbol.key'),
        label: $r('app.string.secret'),
        text: this.secret,
        inputType: InputType.Password,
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
