import { FormOutcome } from '@openmemorykit/ui/contract'
import {
  NotesEvent,
  REPLY_TIMEOUT_MS,
  type AddNoteResult,
  type DeleteNoteResult,
  type ListNotesResult,
  type Note,
} from '../shared/notes-shared'

export interface ServerTransport {
  send(eventName: string, ...args: unknown[]): void
  onReply(listener: (requestId: unknown, result: unknown) => void): void
}

export interface NotesServerLink {
  listNotes(): Promise<ListNotesResult | undefined>
  addNote(title: string): Promise<AddNoteResult | undefined>
  deleteNote(noteId: number): Promise<DeleteNoteResult | undefined>
}

type ResultCheck<Result> = (candidate: unknown) => candidate is Result

function isRecord(candidate: unknown): candidate is Readonly<Record<string, unknown>> {
  return typeof candidate === 'object' && candidate !== null
}

function isNote(candidate: unknown): candidate is Note {
  return isRecord(candidate) && typeof candidate['id'] === 'number' && typeof candidate['title'] === 'string'
}

type ReplyWithNotes = Readonly<Record<string, unknown>> & { readonly notes: readonly Note[] }

function hasNotes(candidate: unknown): candidate is ReplyWithNotes {
  return isRecord(candidate) && Array.isArray(candidate['notes']) && candidate['notes'].every(isNote)
}

function isFormOutcome(candidate: unknown): candidate is FormOutcome {
  return Object.values<unknown>(FormOutcome).includes(candidate)
}

const isListNotesResult: ResultCheck<ListNotesResult> = hasNotes

function isAddNoteResult(candidate: unknown): candidate is AddNoteResult {
  return hasNotes(candidate) && isFormOutcome(candidate['outcome'])
}

function isDeleteNoteResult(candidate: unknown): candidate is DeleteNoteResult {
  return hasNotes(candidate) && typeof candidate['deleted'] === 'boolean'
}

export function createNotesServerLink(transport: ServerTransport): NotesServerLink {
  const waiting = new Map<number, (result: unknown) => void>()
  let lastRequestId = 0

  transport.onReply((requestId, result) => {
    if (typeof requestId === 'number') waiting.get(requestId)?.(result)
  })

  function request<Result>(check: ResultCheck<Result>, eventName: string, ...args: unknown[]): Promise<Result | undefined> {
    lastRequestId += 1
    const requestId = lastRequestId
    return new Promise((settle) => {
      const timer = setTimeout(() => {
        waiting.delete(requestId)
        settle(undefined)
      }, REPLY_TIMEOUT_MS)
      waiting.set(requestId, (result) => {
        if (!check(result)) return
        clearTimeout(timer)
        waiting.delete(requestId)
        settle(result)
      })
      transport.send(eventName, requestId, ...args)
    })
  }

  return {
    listNotes: () => request(isListNotesResult, NotesEvent.ListNotes),
    addNote: (title) => request(isAddNoteResult, NotesEvent.AddNote, title),
    deleteNote: (noteId) => request(isDeleteNoteResult, NotesEvent.DeleteNote, noteId),
  }
}
