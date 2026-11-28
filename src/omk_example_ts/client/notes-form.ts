import {
  ContractVersion,
  FormOutcome,
  ItemKind,
  PanelKind,
  RuleKind,
  type FieldValue,
  type FormPanel,
  type FormResult,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId, SERVER_DID_NOT_ANSWER, TITLE_MAX_LENGTH, TITLE_MIN_LENGTH, type Note } from '../shared/notes-shared'
import type { NotesServerLink } from './notes-server-link'

export interface NotesForm {
  open(onAdded: (notes: readonly Note[]) => void): void
}

const TITLE_FIELD = 'title'

const ADD_NOTE_FORM: FormPanel = {
  version: ContractVersion.V1,
  kind: PanelKind.Form,
  id: NotesId.Add,
  title: 'Add a note',
  submitLabel: 'Add',
  items: [
    {
      id: TITLE_FIELD,
      kind: ItemKind.Text,
      label: 'Title',
      value: '',
      maxLength: TITLE_MAX_LENGTH,
      placeholder: 'Shopping list',
      rules: [{ kind: RuleKind.Required }, { kind: RuleKind.MinLength, min: TITLE_MIN_LENGTH }],
    },
  ],
}

const titleOf = (values: Readonly<Record<string, FieldValue>>): string => {
  const title = values[TITLE_FIELD]
  return typeof title === 'string' ? title : ''
}

export function createNotesForm(ui: UiClient, link: NotesServerLink): NotesForm {
  return {
    open(onAdded) {
      async function submit(values: Readonly<Record<string, FieldValue>>): Promise<FormResult> {
        const result = await link.addNote(titleOf(values))
        if (result === undefined) return { outcome: FormOutcome.Rejected, message: SERVER_DID_NOT_ANSWER }
        if (result.outcome === FormOutcome.Accepted) {
          onAdded(result.notes)
          return { outcome: FormOutcome.Accepted }
        }
        return result.fieldErrors === undefined ? { outcome: FormOutcome.Rejected } : { outcome: FormOutcome.Rejected, fieldErrors: result.fieldErrors }
      }

      ui.openForm(ADD_NOTE_FORM, { onSubmit: submit })
    },
  }
}
