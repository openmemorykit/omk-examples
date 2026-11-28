import {
  CloseReason,
  ContractVersion,
  FormOutcome,
  ItemKind,
  NotificationTone,
  PanelKind,
  RuleKind,
  type FieldValue,
  type FormPanel,
  type FormResult,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId, SERVER_DID_NOT_ANSWER, TITLE_MAX_LENGTH, TITLE_MIN_LENGTH, type Note } from '../shared/notes-shared'
import { notifyTitle } from './notes-notify'
import type { NotesServerLink } from './notes-server-link'

export interface NotesFormHandlers {
  readonly onAdded: (notes: readonly Note[]) => void
  readonly onClosed: () => void
}

export interface NotesForm {
  open(handlers: NotesFormHandlers): void
}

const FormItemId = { Title: 'title' } as const

const REASONS_THAT_REOPEN_THE_LIST: ReadonlySet<CloseReason> = new Set([CloseReason.ClosedByOwner])

const ADD_NOTE_FORM: FormPanel = {
  version: ContractVersion.V1,
  kind: PanelKind.Form,
  id: NotesId.Add,
  title: 'Add a note',
  submitLabel: 'Add',
  items: [
    {
      id: FormItemId.Title,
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
  const title = values[FormItemId.Title]
  return typeof title === 'string' ? title : ''
}

export function createNotesForm(ui: UiClient, link: NotesServerLink): NotesForm {
  return {
    open({ onAdded, onClosed }) {
      async function submit(values: Readonly<Record<string, FieldValue>>): Promise<FormResult> {
        const result = await link.addNote(titleOf(values))
        if (result === undefined) return { outcome: FormOutcome.Rejected, message: SERVER_DID_NOT_ANSWER }
        if (result.outcome === FormOutcome.Accepted) {
          onAdded(result.notes)
          notifyTitle(ui, NotificationTone.Success, 'Note added')
          return { outcome: FormOutcome.Accepted }
        }
        return result.fieldErrors === undefined ? { outcome: FormOutcome.Rejected } : { outcome: FormOutcome.Rejected, fieldErrors: result.fieldErrors }
      }

      function showListAgain(reason: CloseReason): void {
        if (REASONS_THAT_REOPEN_THE_LIST.has(reason)) onClosed()
      }

      ui.openForm(ADD_NOTE_FORM, { onSubmit: submit, onClose: showListAgain })
    },
  }
}
