import { FormOutcome } from '@openmemorykit/ui/contract'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createNotesServerLink } from '../../src/omk_example_ts/client/notes-server-link'
import { NotesEvent, REPLY_TIMEOUT_MS } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeServerTransport } from '../support/fake-server-transport'

const NOTES = [{ id: 1, title: 'First note' }]

beforeEach(() => vi.useFakeTimers())
afterEach(() => vi.useRealTimers())

describe('notes server link', () => {
  it('sends a numbered request and settles with the reply of the same number', async () => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).listNotes()
    expect(transport.sent).toEqual([{ eventName: NotesEvent.ListNotes, args: [1] }])
    transport.reply(1, { notes: NOTES })
    await expect(pending).resolves.toEqual({ notes: NOTES })
  })

  it('numbers the requests one after the other and carries their arguments', () => {
    const transport = createFakeServerTransport()
    const link = createNotesServerLink(transport)
    void link.addNote('First note')
    void link.deleteNote(7)
    expect(transport.sent).toEqual([
      { eventName: NotesEvent.AddNote, args: [1, 'First note'] },
      { eventName: NotesEvent.DeleteNote, args: [2, 7] },
    ])
  })

  it('gives each reply to its own request, whatever the order', async () => {
    const transport = createFakeServerTransport()
    const link = createNotesServerLink(transport)
    const list = link.listNotes()
    const removal = link.deleteNote(1)
    transport.reply(2, { deleted: true, notes: [] })
    transport.reply(1, { notes: NOTES })
    await expect(list).resolves.toEqual({ notes: NOTES })
    await expect(removal).resolves.toEqual({ deleted: true, notes: [] })
  })

  it('settles an add request with the outcome of the server', async () => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).addNote('First note')
    transport.reply(1, { outcome: FormOutcome.Accepted, notes: NOTES })
    await expect(pending).resolves.toEqual({ outcome: FormOutcome.Accepted, notes: NOTES })
  })

  it.each([42, '1', undefined, null])('ignores a reply that names an unknown request (%j)', async (requestId) => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).listNotes()
    transport.reply(requestId, { notes: NOTES })
    vi.advanceTimersByTime(REPLY_TIMEOUT_MS)
    await expect(pending).resolves.toBeUndefined()
  })

  it('ignores a second reply to a request that was already settled', async () => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).listNotes()
    transport.reply(1, { notes: NOTES })
    transport.reply(1, { notes: [] })
    await expect(pending).resolves.toEqual({ notes: NOTES })
  })

  it.each([undefined, 'text', { notes: 'none' }, { notes: [{ id: '1', title: 'x' }] }, { notes: [{ id: 1 }] }, { notes: [{ id: 1.5, title: 'x' }] }])('ignores a reply with the wrong shape (%j)', async (result) => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).listNotes()
    transport.reply(1, result)
    vi.advanceTimersByTime(REPLY_TIMEOUT_MS)
    await expect(pending).resolves.toBeUndefined()
  })

  it.each([{ notes: [] }, { outcome: 'maybe', notes: [] }, { outcome: FormOutcome.Accepted }])('ignores an add reply with the wrong shape (%j)', async (result) => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).addNote('First note')
    transport.reply(1, result)
    vi.advanceTimersByTime(REPLY_TIMEOUT_MS)
    await expect(pending).resolves.toBeUndefined()
  })

  it.each([{ notes: [] }, { deleted: 'yes', notes: [] }, { deleted: true }])('ignores a delete reply with the wrong shape (%j)', async (result) => {
    const transport = createFakeServerTransport()
    const pending = createNotesServerLink(transport).deleteNote(1)
    transport.reply(1, result)
    vi.advanceTimersByTime(REPLY_TIMEOUT_MS)
    await expect(pending).resolves.toBeUndefined()
  })

  it('settles with nothing when the server does not answer within the delay', async () => {
    const pending = createNotesServerLink(createFakeServerTransport()).deleteNote(1)
    vi.advanceTimersByTime(REPLY_TIMEOUT_MS - 1)
    let settled = false
    void pending.then(() => { settled = true })
    await Promise.resolve()
    expect(settled).toBe(false)
    vi.advanceTimersByTime(1)
    await expect(pending).resolves.toBeUndefined()
  })

  it('ignores a reply that comes after the delay', async () => {
    const transport = createFakeServerTransport()
    const link = createNotesServerLink(transport)
    const late = link.listNotes()
    vi.advanceTimersByTime(REPLY_TIMEOUT_MS)
    await late
    transport.reply(1, { notes: NOTES })
    const next = link.listNotes()
    transport.reply(2, { notes: [] })
    await expect(next).resolves.toEqual({ notes: [] })
  })
})
