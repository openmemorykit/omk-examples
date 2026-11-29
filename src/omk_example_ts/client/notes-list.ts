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
import { NOTES_PER_PAGE, NotesId, noteCountText, type Note } from '../shared/notes-shared'
import type { NoteDetail } from './note-detail'
import type { NotesForm } from './notes-form'
import { notifyServerDidNotAnswer } from './notes-notify'
import type { NotesPrompt } from './notes-prompt'
import type { NotesServerLink } from './notes-server-link'

export interface NotesList {
  open(): Promise<void>
  reopen(): void
  remember(notes: readonly Note[]): void
  refresh(notes: readonly Note[]): void
}

export interface NotesListParts {
  readonly ui: UiClient
  readonly link: NotesServerLink
  readonly prompt: NotesPrompt
  readonly form: NotesForm
  readonly detail: NoteDetail
}

const ListItemId = { PromptToggle: 'prompt', Add: 'add', PreviousPage: 'previous-page', NextPage: 'next-page' } as const

interface ListView {
  readonly notes: readonly Note[]
  readonly page: number
}

const FIRST_PAGE = 1

const noteItemId = (note: Note): string => `note.${note.id}`
const pageCountOf = (view: ListView): number => Math.max(1, Math.ceil(view.notes.length / NOTES_PER_PAGE))
const notesOnPage = ({ notes, page }: ListView): readonly Note[] => notes.slice((page - 1) * NOTES_PER_PAGE, page * NOTES_PER_PAGE)
const noteItem = (note: Note): Item => ({ id: noteItemId(note), kind: ItemKind.Link, label: note.title, value: `#${note.id}` })
const pageLink = (id: string, label: string, targetPage: number, pageCount: number): Item => ({
  id,
  kind: ItemKind.Link,
  label,
  value: `${targetPage}/${pageCount}`,
})

function previousPageLinks(view: ListView): Item[] {
  return view.page > FIRST_PAGE ? [pageLink(ListItemId.PreviousPage, 'Previous page', view.page - 1, pageCountOf(view))] : []
}

function nextPageLinks(view: ListView): Item[] {
  return view.page < pageCountOf(view) ? [pageLink(ListItemId.NextPage, 'Next page', view.page + 1, pageCountOf(view))] : []
}

function listPanel(view: ListView, promptShown: boolean): MenuPanel {
  return {
    version: ContractVersion.V1,
    kind: PanelKind.Menu,
    id: NotesId.List,
    title: 'Notes',
    subtitle: `Page ${view.page} of ${pageCountOf(view)}, ${noteCountText(view.notes.length)}`,
    items: [
      { id: ListItemId.PromptToggle, kind: ItemKind.Toggle, label: 'Show prompt', value: promptShown },
      { id: ListItemId.Add, kind: ItemKind.Action, label: 'Add a note', icon: IconName.Plus, variant: ActionVariant.Primary },
      ...previousPageLinks(view),
      ...notesOnPage(view).map(noteItem),
      ...nextPageLinks(view),
    ],
  }
}

function changeItem(prompt: NotesPrompt, itemId: string, value: FieldValue): void {
  if (itemId === ListItemId.PromptToggle && typeof value === 'boolean') prompt.setShown(value)
}

export function createNotesList({ ui, link, prompt, form, detail }: NotesListParts): NotesList {
  let view: ListView = { notes: [], page: FIRST_PAGE }
  const panelNow = (): MenuPanel => listPanel(view, prompt.isShown())

  function remember(notes: readonly Note[]): void {
    view = { notes, page: Math.min(view.page, pageCountOf({ notes, page: view.page })) }
  }

  function reopen(): void {
    ui.openMenu(panelNow(), { onSelect: select, onChange: (itemId, value) => changeItem(prompt, itemId, value) })
  }

  function refresh(notes: readonly Note[]): void {
    remember(notes)
    ui.updatePanel(panelNow())
  }

  function goToPage(page: number): void {
    view = { ...view, page }
    ui.updatePanel(panelNow())
  }

  function select(itemId: string): void {
    if (itemId === ListItemId.Add) {
      form.open({ onAdded: remember, onClosed: reopen })
    } else if (itemId === ListItemId.PreviousPage) {
      goToPage(view.page - 1)
    } else if (itemId === ListItemId.NextPage) {
      goToPage(view.page + 1)
    } else {
      const chosen = notesOnPage(view).find((note) => noteItemId(note) === itemId)
      if (chosen !== undefined) detail.open(chosen, refresh)
    }
  }

  async function open(): Promise<void> {
    const result = await link.listNotes()
    if (result === undefined) {
      notifyServerDidNotAnswer(ui)
      return
    }
    view = { notes: result.notes, page: FIRST_PAGE }
    reopen()
  }

  return { open, reopen, remember, refresh }
}
