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

const DetailItemId = { Delete: 'delete' } as const

function detailPanel(note: Note): MenuPanel {
  return {
    version: ContractVersion.V1,
    kind: PanelKind.Menu,
    id: NotesId.Detail,
    title: note.title,
    items: [{ id: DetailItemId.Delete, kind: ItemKind.Action, label: 'Delete', icon: IconName.Trash, variant: ActionVariant.Danger }],
  }
}

function deleteConfirmation(note: Note): ConfirmRequest {
  return {
    version: ContractVersion.V1,
    id: NotesId.DeleteConfirmation,
    title: 'Delete this note?',
    text: `Delete "${note.title}"? This cannot be undone.`,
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
        if (result === undefined) {
          notifyServerDidNotAnswer(ui)
          return
        }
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
