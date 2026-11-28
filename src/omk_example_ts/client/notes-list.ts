import {
  ActionVariant,
  ContractVersion,
  IconName,
  ItemKind,
  PanelKind,
  type FieldValue,
  type Item,
  type MenuPanel,
} from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NOTES_PER_PAGE, NotesId, type Note } from '../shared/notes-shared'
import type { NoteDetail } from './note-detail'
import type { NotesForm } from './notes-form'
import { notifyServerDidNotAnswer } from './notes-notify'
import type { NotesPrompt } from './notes-prompt'
import type { NotesServerLink } from './notes-server-link'

export interface NotesList {
  open(): Promise<void>
  refresh(notes: readonly Note[]): void
}

export interface NotesListParts {
  readonly ui: UiClient
  readonly link: NotesServerLink
  readonly prompt: NotesPrompt
  readonly form: NotesForm
  readonly detail: NoteDetail
}

const ListItemId = { Add: 'add', PromptToggle: 'prompt', PreviousPage: 'previous-page', NextPage: 'next-page' } as const

interface ListView {
  readonly notes: readonly Note[]
  readonly page: number
}

const noteItemId = (note: Note): string => `note.${note.id}`
const pageCountOf = (view: ListView): number => Math.max(1, Math.ceil(view.notes.length / NOTES_PER_PAGE))
const notesOnPage = ({ notes, page }: ListView): readonly Note[] => notes.slice(page * NOTES_PER_PAGE, (page + 1) * NOTES_PER_PAGE)
const noteItem = (note: Note): Item => ({ id: noteItemId(note), kind: ItemKind.Link, label: note.title, value: `#${note.id}` })
const pageButton = (id: string, label: string): Item => ({ id, kind: ItemKind.Action, label, variant: ActionVariant.Secondary })

function pageButtons(view: ListView): Item[] {
  const previous = view.page > 0 ? [pageButton(ListItemId.PreviousPage, 'Previous page')] : []
  const next = view.page < pageCountOf(view) - 1 ? [pageButton(ListItemId.NextPage, 'Next page')] : []
  return [...previous, ...next]
}

function listPanel(view: ListView, promptShown: boolean): MenuPanel {
  return {
    version: ContractVersion.V1,
    kind: PanelKind.Menu,
    id: NotesId.List,
    title: 'Notes',
    subtitle: `${view.notes.length} notes, page ${view.page + 1} of ${pageCountOf(view)}`,
    items: [
      { id: ListItemId.Add, kind: ItemKind.Action, label: 'Add a note', icon: IconName.Plus, variant: ActionVariant.Primary },
      { id: ListItemId.PromptToggle, kind: ItemKind.Toggle, label: 'Show prompt', value: promptShown },
      ...notesOnPage(view).map(noteItem),
      ...pageButtons(view),
    ],
  }
}

export function createNotesList({ ui, link, prompt, form, detail }: NotesListParts): NotesList {
  let view: ListView = { notes: [], page: 0 }

  function show(nextView: ListView): void {
    view = nextView
    ui.updatePanel(listPanel(view, prompt.isShown()))
  }

  function refresh(notes: readonly Note[]): void {
    const lastPage = pageCountOf({ notes, page: view.page }) - 1
    show({ notes, page: Math.min(view.page, lastPage) })
  }

  function select(itemId: string): void {
    if (itemId === ListItemId.Add) return form.open(refresh)
    if (itemId === ListItemId.PreviousPage) return show({ ...view, page: view.page - 1 })
    if (itemId === ListItemId.NextPage) return show({ ...view, page: view.page + 1 })
    const chosen = notesOnPage(view).find((note) => noteItemId(note) === itemId)
    if (chosen !== undefined) detail.open(chosen, refresh)
  }

  function change(itemId: string, value: FieldValue): void {
    if (itemId === ListItemId.PromptToggle && typeof value === 'boolean') prompt.setShown(value)
  }

  async function open(): Promise<void> {
    const result = await link.listNotes()
    if (result === undefined) return notifyServerDidNotAnswer(ui)
    view = { notes: result.notes, page: 0 }
    ui.openMenu(listPanel(view, prompt.isShown()), { onSelect: select, onChange: change })
  }

  return { open, refresh }
}
