import { ItemKind, NotificationTone, type MenuPanel } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi, type Mock } from 'vitest'
import type { NotesFormHandlers } from '../../src/omk_example_ts/client/notes-form'
import { createNotesList } from '../../src/omk_example_ts/client/notes-list'
import { NOTES_PER_PAGE, NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeNotesServerLink, notesNamed } from '../support/fake-notes-server-link'
import { createFakeUiClient } from '../support/fake-ui-client'

const ADD = 'add'
const PROMPT_TOGGLE = 'prompt'
const NEXT_PAGE = 'next-page'
const OPEN_MENU = 'openMenu'
const UPDATE_PANEL = 'updatePanel'
const PREVIOUS_PAGE = 'previous-page'

type NotesFormOpen = (handlers: NotesFormHandlers) => void

function setup(notes = notesNamed(2)): {
  ui: ReturnType<typeof createFakeUiClient>
  link: ReturnType<typeof createFakeNotesServerLink>
  prompt: { isShown: Mock<() => boolean>; setShown: Mock }
  form: { open: Mock<NotesFormOpen> }
  detail: { open: Mock }
  list: ReturnType<typeof createNotesList>
} {
  const ui = createFakeUiClient()
  const link = createFakeNotesServerLink()
  link.listNotes.mockResolvedValue({ notes })
  const prompt = { isShown: vi.fn(() => false), setShown: vi.fn() }
  const form = { open: vi.fn<NotesFormOpen>() }
  const detail = { open: vi.fn() }
  return { ui, link, prompt, form, detail, list: createNotesList({ ui, link, prompt, form, detail }) }
}

const shownPanel = (ui: ReturnType<typeof createFakeUiClient>): MenuPanel => {
  const calls = ui.calls.filter((call) => call.name === OPEN_MENU || call.name === UPDATE_PANEL)
  return calls[calls.length - 1]?.args[0] as MenuPanel
}
const itemIds = (panel: MenuPanel): string[] => panel.items.map((item) => item.id)

describe('notes list', () => {
  it('asks the server for the notes and opens a menu with one link per note, the number on the right', async () => {
    const { ui, list } = setup()
    await list.open()
    const panel = shownPanel(ui)
    expect(panel).toMatchObject({ id: NotesId.List, title: 'Notes', subtitle: 'Page 1 of 1, 2 notes' })
    expect(panel.items).toContainEqual({ id: 'note.1', kind: 'link', label: 'Note 1', value: '#1' })
    expect(itemIds(panel)).toEqual([PROMPT_TOGGLE, ADD, 'note.1', 'note.2'])
  })

  it('writes the counter of one note in the singular', async () => {
    const { ui, list } = setup(notesNamed(1))
    await list.open()
    expect(shownPanel(ui).subtitle).toBe('Page 1 of 1, 1 note')
  })

  it('notifies and opens nothing when the server does not answer', async () => {
    const { ui, link, list } = setup()
    link.listNotes.mockResolvedValue(undefined)
    await list.open()
    expect(ui.callsNamed('openMenu')).toHaveLength(0)
    expect(ui.callsNamed('notify')[0]?.args[0]).toEqual({ version: 1, tone: NotificationTone.Error, title: 'Server did not answer' })
  })

  it('opens the add form, whose result is remembered for when the list comes back', async () => {
    const { ui, form, list } = setup()
    await list.open()
    ui.select(NotesId.List, ADD)
    expect(form.open).toHaveBeenCalledTimes(1)
    const { onAdded, onClosed } = form.open.mock.calls[0]?.[0] as NotesFormHandlers
    onAdded(notesNamed(3))
    expect(ui.callsNamed('updatePanel')).toHaveLength(0)
    onClosed()
    expect(ui.callsNamed(OPEN_MENU)).toHaveLength(2)
    expect(itemIds(shownPanel(ui))).toContain('note.3')
  })

  it('opens the list again with the handlers of the first opening', async () => {
    const { ui, list } = setup()
    await list.open()
    list.reopen()
    expect(ui.callsNamed(OPEN_MENU)[1]?.args[0]).toEqual(ui.callsNamed(OPEN_MENU)[0]?.args[0])
    expect(Object.keys(ui.callsNamed(OPEN_MENU)[1]?.args[1] as object).sort()).toEqual(['onChange', 'onSelect'])
  })

  it('remembers new notes without calling the kit', async () => {
    const { ui, list } = setup()
    await list.open()
    list.remember(notesNamed(5))
    expect(ui.calls.filter((call) => call.name !== OPEN_MENU)).toHaveLength(0)
    list.reopen()
    expect(itemIds(shownPanel(ui))).toContain('note.5')
  })

  it('opens the detail of the chosen note, whose result refreshes the list', async () => {
    const { ui, detail, list } = setup()
    await list.open()
    ui.select(NotesId.List, 'note.2')
    expect(detail.open).toHaveBeenCalledWith({ id: 2, title: 'Note 2' }, expect.any(Function))
    const onNotesChanged = detail.open.mock.calls[0]?.[1] as (notes: unknown) => void
    onNotesChanged(notesNamed(1))
    expect(itemIds(shownPanel(ui))).toEqual([PROMPT_TOGGLE, ADD, 'note.1'])
  })

  it('ignores an item that is no longer on the page', async () => {
    const { ui, detail, form, list } = setup()
    await list.open()
    ui.select(NotesId.List, 'note.99')
    expect(detail.open).not.toHaveBeenCalled()
    expect(form.open).not.toHaveBeenCalled()
  })

  it('shows the state of the prompt in the toggle and passes a change to the prompt', async () => {
    const { ui, prompt, list } = setup()
    prompt.isShown.mockReturnValue(true)
    await list.open()
    expect(shownPanel(ui).items).toContainEqual(expect.objectContaining({ id: PROMPT_TOGGLE, value: true }))
    ui.change(NotesId.List, PROMPT_TOGGLE, false)
    expect(prompt.setShown).toHaveBeenCalledWith(false)
  })

  it('ignores a change that is not a flag for the toggle, or that comes from another item', async () => {
    const { ui, prompt, list } = setup()
    await list.open()
    ui.change(NotesId.List, PROMPT_TOGGLE, 'yes')
    ui.change(NotesId.List, ADD, true)
    expect(prompt.setShown).not.toHaveBeenCalled()
  })
})

describe('notes list: pages', () => {
  it('shows ten notes and a next page link when there are eleven notes', async () => {
    const { ui, list } = setup(notesNamed(NOTES_PER_PAGE + 1))
    await list.open()
    const panel = shownPanel(ui)
    expect(panel.subtitle).toBe('Page 1 of 2, 11 notes')
    expect(itemIds(panel)).toEqual([PROMPT_TOGGLE, ADD, ...notesNamed(NOTES_PER_PAGE).map((note) => `note.${note.id}`), NEXT_PAGE])
    expect(panel.items.at(-1)).toEqual({ id: NEXT_PAGE, kind: ItemKind.Link, label: 'Next page', value: '2/2' })
  })

  it('goes to the second page and back with updatePanel, the previous page link first', async () => {
    const { ui, list } = setup(notesNamed(NOTES_PER_PAGE + 1))
    await list.open()
    ui.select(NotesId.List, NEXT_PAGE)
    expect(ui.callsNamed('updatePanel')).toHaveLength(1)
    expect(itemIds(shownPanel(ui))).toEqual([PROMPT_TOGGLE, ADD, PREVIOUS_PAGE, 'note.11'])
    expect(shownPanel(ui).items[2]).toEqual({ id: PREVIOUS_PAGE, kind: ItemKind.Link, label: 'Previous page', value: '1/2' })
    expect(shownPanel(ui).subtitle).toBe('Page 2 of 2, 11 notes')
    ui.select(NotesId.List, PREVIOUS_PAGE)
    expect(itemIds(shownPanel(ui))).toContain('note.1')
    expect(shownPanel(ui).subtitle).toBe('Page 1 of 2, 11 notes')
  })

  it('shows one empty page when there is no note', async () => {
    const { ui, list } = setup([])
    await list.open()
    expect(itemIds(shownPanel(ui))).toEqual([PROMPT_TOGGLE, ADD])
    expect(shownPanel(ui).subtitle).toBe('Page 1 of 1, 0 notes')
  })

  it('starts at the first page each time it opens', async () => {
    const { ui, list } = setup(notesNamed(NOTES_PER_PAGE + 1))
    await list.open()
    ui.select(NotesId.List, NEXT_PAGE)
    await list.open()
    expect(itemIds(shownPanel(ui))).toContain('note.1')
  })

  it('falls back to the last page when a deletion empties the page it was on', async () => {
    const { ui, list } = setup(notesNamed(NOTES_PER_PAGE + 1))
    await list.open()
    ui.select(NotesId.List, NEXT_PAGE)
    list.refresh(notesNamed(NOTES_PER_PAGE))
    expect(shownPanel(ui).subtitle).toBe('Page 1 of 1, 10 notes')
    expect(itemIds(shownPanel(ui))).not.toContain(NEXT_PAGE)
  })
})
