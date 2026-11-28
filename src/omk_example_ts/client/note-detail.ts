import {
  ActionVariant,
  ContractVersion,
  IconName,
  ItemKind,
  NotificationTone,
  PanelKind,
  type ConfirmRequest,
  type MenuPanel,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId, type Note } from '../shared/notes-shared'
import { notifyServerDidNotAnswer, notifyTitle } from './notes-notify'
import type { NotesServerLink } from './notes-server-link'

export interface NoteDetail {
  open(note: Note, onNotesChanged: (notes: readonly Note[]) => void): void
}

const DetailItemId = { Number: 'number', Length: 'length', Delete: 'delete' } as const
const DELETE_CONFIRM_ID = 'notes.delete'

function detailPanel(note: Note): MenuPanel {
  return {
    version: ContractVersion.V1,
    kind: PanelKind.Menu,
    id: NotesId.Detail,
    title: note.title,
    subtitle: 'Note',
    items: [
      { id: DetailItemId.Number, kind: ItemKind.Info, label: 'Number', value: `#${note.id}` },
      { id: DetailItemId.Length, kind: ItemKind.Info, label: 'Length', value: `${note.title.length} characters` },
      { id: DetailItemId.Delete, kind: ItemKind.Action, label: 'Delete', icon: IconName.Trash, variant: ActionVariant.Danger },
    ],
  }
}

function deleteConfirmation(note: Note): ConfirmRequest {
  return {
    version: ContractVersion.V1,
    id: DELETE_CONFIRM_ID,
    title: 'Delete this note?',
    text: note.title,
    confirmLabel: 'Delete',
    cancelLabel: 'Keep',
    danger: true,
  }
}

export function createNoteDetail(ui: UiClient, link: NotesServerLink): NoteDetail {
  return {
    open(note, onNotesChanged) {
      async function deleteAfterConfirmation(): Promise<void> {
        if (!(await ui.confirm(deleteConfirmation(note)))) return
        const result = await link.deleteNote(note.id)
        if (result === undefined) return notifyServerDidNotAnswer(ui)
        ui.closePanel(NotesId.Detail)
        onNotesChanged(result.notes)
        if (result.deleted) notifyTitle(ui, NotificationTone.Success, 'Note deleted')
        else notifyTitle(ui, NotificationTone.Warning, 'Note not found')
      }

      ui.pushMenu(detailPanel(note), NotesId.List, {
        onSelect(itemId) {
          if (itemId === DetailItemId.Delete) void deleteAfterConfirmation()
        },
      })
    },
  }
}
