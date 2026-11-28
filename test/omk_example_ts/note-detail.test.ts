import { ActionVariant, CALL_DONE, ItemKind, NotificationTone, PanelKind } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi, type Mock } from 'vitest'
import { createNoteDetail } from '../../src/omk_example_ts/client/note-detail'
import { NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeNotesServerLink, notesNamed } from '../support/fake-notes-server-link'
import { createFakeUiClient } from '../support/fake-ui-client'

const NOTE = { id: 4, title: 'Summer meeting' }
const DELETE_ITEM = 'delete'

function setup(): { ui: ReturnType<typeof createFakeUiClient>; link: ReturnType<typeof createFakeNotesServerLink>; onNotesChanged: Mock } {
  const ui = createFakeUiClient()
  const link = createFakeNotesServerLink()
  const onNotesChanged = vi.fn()
  createNoteDetail(ui, link).open(NOTE, onNotesChanged)
  return { ui, link, onNotesChanged }
}

const notifications = (ui: ReturnType<typeof createFakeUiClient>): unknown[] => ui.callsNamed('notify').map((call) => call.args[0])

describe('note detail', () => {
  it('pushes a submenu of the list that shows the note and a danger delete action', () => {
    const { ui } = setup()
    const push = ui.callsNamed('pushMenu')[0]
    expect(push?.args[1]).toBe(NotesId.List)
    expect(push?.args[0]).toMatchObject({ kind: PanelKind.Menu, id: NotesId.Detail, title: 'Summer meeting' })
    expect((push?.args[0] as { items: unknown[] }).items).toContainEqual(expect.objectContaining({ id: DELETE_ITEM, kind: ItemKind.Action, variant: ActionVariant.Danger }))
  })

  it('shows nothing but the delete action: no subtitle, no number, no length', () => {
    const { ui } = setup()
    const panel = ui.callsNamed('pushMenu')[0]?.args[0] as { subtitle?: string; items: { id: string }[] }
    expect(panel.subtitle).toBeUndefined()
    expect(panel.items.map((item) => item.id)).toEqual([DELETE_ITEM])
  })

  it('asks for a danger confirmation naming the note before deleting', async () => {
    const { ui, link } = setup()
    ui.select(NotesId.Detail, DELETE_ITEM)
    await vi.waitFor(() => expect(link.deleteNote).toHaveBeenCalled())
    expect(ui.callsNamed('confirm')[0]?.args[0]).toEqual({
      version: 1,
      id: NotesId.DeleteConfirmation,
      title: 'Delete this note?',
      text: 'Delete "Summer meeting"? This cannot be undone.',
      confirmLabel: 'Delete',
      cancelLabel: 'Keep',
      danger: true,
    })
  })

  it('deletes nothing when the player cancels', async () => {
    const { ui, link } = setup()
    ui.confirmAnswer = false
    ui.select(NotesId.Detail, DELETE_ITEM)
    await vi.waitFor(() => expect(ui.callsNamed('confirm')).toHaveLength(1))
    await Promise.resolve()
    expect(link.deleteNote).not.toHaveBeenCalled()
  })

  it('closes the detail, hands the new list to the caller and notifies when deleted', async () => {
    const { ui, link, onNotesChanged } = setup()
    link.deleteNote.mockResolvedValue({ deleted: true, notes: notesNamed(2) })
    ui.select(NotesId.Detail, DELETE_ITEM)
    await vi.waitFor(() => expect(onNotesChanged).toHaveBeenCalledWith(notesNamed(2)))
    expect(link.deleteNote).toHaveBeenCalledWith(NOTE.id)
    expect(ui.callsNamed('closePanel')[0]?.args).toEqual([NotesId.Detail])
    expect(notifications(ui)).toEqual([{ version: 1, tone: NotificationTone.Success, title: 'Note deleted' }])
  })

  it('closes the detail before it hands over the notes, and notifies last', async () => {
    const { ui, link, onNotesChanged } = setup()
    const order: string[] = []
    ui.closePanel = () => {
      order.push('closePanel')
      return CALL_DONE
    }
    onNotesChanged.mockImplementation(() => order.push('notesChanged'))
    const notify = ui.notify.bind(ui)
    ui.notify = (notification) => {
      order.push('notify')
      return notify(notification)
    }
    link.deleteNote.mockResolvedValue({ deleted: true, notes: [] })
    ui.select(NotesId.Detail, DELETE_ITEM)
    await vi.waitFor(() => expect(order).toHaveLength(3))
    expect(order).toEqual(['closePanel', 'notesChanged', 'notify'])
  })

  it('warns that the note is gone when the server did not find it, and still refreshes the list', async () => {
    const { ui, link, onNotesChanged } = setup()
    link.deleteNote.mockResolvedValue({ deleted: false, notes: notesNamed(1) })
    ui.select(NotesId.Detail, DELETE_ITEM)
    await vi.waitFor(() => expect(onNotesChanged).toHaveBeenCalledWith(notesNamed(1)))
    expect(notifications(ui)).toEqual([{ version: 1, tone: NotificationTone.Warning, title: 'Note not found' }])
  })

  it('keeps the detail open and notifies when the server does not answer', async () => {
    const { ui, link, onNotesChanged } = setup()
    link.deleteNote.mockResolvedValue(undefined)
    ui.select(NotesId.Detail, DELETE_ITEM)
    await vi.waitFor(() => expect(ui.callsNamed('notify')).toHaveLength(1))
    expect(notifications(ui)).toEqual([{ version: 1, tone: NotificationTone.Error, title: 'Server did not answer' }])
    expect(ui.callsNamed('closePanel')).toHaveLength(0)
    expect(onNotesChanged).not.toHaveBeenCalled()
  })

  it('ignores an item that is not the delete action', () => {
    const { ui, link } = setup()
    ui.select(NotesId.Detail, 'other')
    expect(ui.callsNamed('confirm')).toHaveLength(0)
    expect(link.deleteNote).not.toHaveBeenCalled()
  })
})
