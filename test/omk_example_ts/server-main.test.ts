import { FormOutcome } from '@openmemorykit/ui/contract'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { NotesEvent } from '../../src/omk_example_ts/shared/notes-shared'

type Handler = (...args: unknown[]) => void

const PLAYER = 7
const OTHER_PLAYER = 8
const PLAYER_DROPPED = 'playerDropped'

interface Sent {
  readonly eventName: string
  readonly args: readonly unknown[]
}

let netHandlers: Map<string, Handler>
let localHandlers: Map<string, Handler>
let sent: Sent[]

async function loadServer(): Promise<void> {
  vi.resetModules()
  await import('../../src/omk_example_ts/server/main')
}

function receive(player: unknown, eventName: string, ...args: unknown[]): void {
  vi.stubGlobal('source', player)
  const handler = netHandlers.get(eventName)
  if (handler === undefined) throw new Error(`${eventName} is not a network event`)
  handler(...args)
}

const answers = (): Sent[] => sent.filter((message) => message.eventName === NotesEvent.Reply)

beforeEach(async () => {
  netHandlers = new Map()
  localHandlers = new Map()
  sent = []
  vi.stubGlobal('onNet', (eventName: string, handler: Handler) => netHandlers.set(eventName, handler))
  vi.stubGlobal('on', (eventName: string, handler: Handler) => localHandlers.set(eventName, handler))
  vi.stubGlobal('emitNet', (eventName: string, ...args: unknown[]) => sent.push({ eventName, args }))
  await loadServer()
})

afterEach(() => vi.unstubAllGlobals())

describe('server main', () => {
  it('registers the three requests as network events and nothing else', () => {
    expect([...netHandlers.keys()].sort()).toEqual([NotesEvent.AddNote, NotesEvent.DeleteNote, NotesEvent.ListNotes].sort())
  })

  it('answers listNotes to the player who asked, with the request id', () => {
    receive(PLAYER, NotesEvent.ListNotes, 3)
    expect(sent).toEqual([{ eventName: NotesEvent.Reply, args: [PLAYER, 3, { notes: [] }] }])
  })

  it('answers addNote with the outcome and the notes, then listNotes with them', () => {
    receive(PLAYER, NotesEvent.AddNote, 1, 'Buy bread')
    expect(answers()[0]?.args).toEqual([PLAYER, 1, { outcome: FormOutcome.Accepted, notes: [{ id: 1, title: 'Buy bread' }] }])
    receive(PLAYER, NotesEvent.ListNotes, 2)
    expect(answers()[1]?.args).toEqual([PLAYER, 2, { notes: [{ id: 1, title: 'Buy bread' }] }])
  })

  it('rechecks the title itself, a duplicate included', () => {
    receive(PLAYER, NotesEvent.AddNote, 1, 'x')
    receive(PLAYER, NotesEvent.AddNote, 2, 'Buy bread')
    receive(PLAYER, NotesEvent.AddNote, 3, 'Buy bread')
    const outcomes = answers().map((answer) => (answer.args[2] as { outcome: string }).outcome)
    expect(outcomes).toEqual([FormOutcome.Rejected, FormOutcome.Accepted, FormOutcome.Rejected])
  })

  it('answers deleteNote for a note of the player, not for the note of another player', () => {
    receive(PLAYER, NotesEvent.AddNote, 1, 'Buy bread')
    receive(OTHER_PLAYER, NotesEvent.DeleteNote, 2, 1)
    receive(PLAYER, NotesEvent.DeleteNote, 3, 1)
    expect(answers()[1]?.args).toEqual([OTHER_PLAYER, 2, { deleted: false, notes: [] }])
    expect(answers()[2]?.args).toEqual([PLAYER, 3, { deleted: true, notes: [] }])
  })

  it('uses the source of the event, never a player id sent by the client', () => {
    receive(PLAYER, NotesEvent.AddNote, 1, 'Mine', OTHER_PLAYER)
    receive(OTHER_PLAYER, NotesEvent.ListNotes, 2)
    expect(answers()[1]?.args).toEqual([OTHER_PLAYER, 2, { notes: [] }])
  })

  it.each(['three', 1.5, 1e21, undefined, null, {}])('ignores a request whose id is not an integer (%j)', (requestId) => {
    receive(PLAYER, NotesEvent.ListNotes, requestId)
    receive(PLAYER, NotesEvent.AddNote, requestId, 'Buy bread')
    expect(sent).toEqual([])
    receive(PLAYER, NotesEvent.ListNotes, 1)
    expect(answers()[0]?.args).toEqual([PLAYER, 1, { notes: [] }])
  })

  it.each([0, -1, Number.NaN, 1.5, 1e21, '7', undefined])('ignores a request whose source is not a player (%j)', (player) => {
    receive(player, NotesEvent.AddNote, 1, 'Buy bread')
    receive(player, NotesEvent.ListNotes, 2)
    expect(sent).toEqual([])
    receive(PLAYER, NotesEvent.ListNotes, 3)
    expect(answers()[0]?.args).toEqual([PLAYER, 3, { notes: [] }])
  })

  it('answers a request whose arguments are missing or of the wrong type', () => {
    receive(PLAYER, NotesEvent.AddNote, 1)
    receive(PLAYER, NotesEvent.DeleteNote, 2)
    receive(PLAYER, NotesEvent.DeleteNote, 3, {})
    const results = answers().map((answer) => answer.args[2] as { outcome?: string; deleted?: boolean })
    expect(results.map((result) => result.outcome ?? result.deleted)).toEqual([FormOutcome.Rejected, false, false])
  })

  it('forgets the notes of a player who drops, and only his', () => {
    receive(PLAYER, NotesEvent.AddNote, 1, 'Buy bread')
    receive(OTHER_PLAYER, NotesEvent.AddNote, 2, 'Call Sam')
    vi.stubGlobal('source', PLAYER)
    localHandlers.get(PLAYER_DROPPED)?.()
    receive(PLAYER, NotesEvent.ListNotes, 3)
    receive(OTHER_PLAYER, NotesEvent.ListNotes, 4)
    expect(answers()[2]?.args[2]).toEqual({ notes: [] })
    expect(answers()[3]?.args[2]).toEqual({ notes: [{ id: 1, title: 'Call Sam' }] })
  })
})
