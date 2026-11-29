import type { FormOutcome } from '@openmemorykit/ui/contract'

const RESOURCE_NAME = 'omk_example_ts'

export const NotesId = {
  Main: 'notes.main',
  List: 'notes.list',
  Add: 'notes.add',
  Detail: 'notes.detail',
  Prompt: 'notes.prompt',
  DeleteConfirmation: 'notes.delete',
} as const

export const NotesEvent = {
  ListNotes: `${RESOURCE_NAME}:listNotes`,
  AddNote: `${RESOURCE_NAME}:addNote`,
  DeleteNote: `${RESOURCE_NAME}:deleteNote`,
  Reply: `${RESOURCE_NAME}:reply`,
} as const

export const TITLE_MIN_LENGTH = 3
export const TITLE_MAX_LENGTH = 40
export const NOTES_PER_PLAYER_MAX = 50
export const NOTES_PER_PAGE = 10
export const REPLY_TIMEOUT_MS = 5000

export interface Note {
  readonly id: number
  readonly title: string
}

export interface ListNotesResult {
  readonly notes: readonly Note[]
}

export interface AddNoteResult {
  readonly outcome: FormOutcome
  readonly fieldErrors?: Readonly<Record<string, string>>
  readonly notes: readonly Note[]
}

export interface DeleteNoteResult {
  readonly deleted: boolean
  readonly notes: readonly Note[]
}

export const SERVER_DID_NOT_ANSWER = 'Server did not answer'

export function noteCountText(count: number): string {
  return count === 1 ? '1 note' : `${count} notes`
}
