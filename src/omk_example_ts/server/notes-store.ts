import { FormOutcome } from '@openmemorykit/ui/contract'
import {
  NOTES_PER_PLAYER_MAX,
  TITLE_MAX_LENGTH,
  TITLE_MIN_LENGTH,
  type AddNoteResult,
  type DeleteNoteResult,
  type ListNotesResult,
  type Note,
} from '../shared/notes-shared'

export const TitleError = {
  WrongLength: `Title must have ${TITLE_MIN_LENGTH} to ${TITLE_MAX_LENGTH} characters`,
  AlreadyUsed: 'Title already used',
  TooManyNotes: `At most ${NOTES_PER_PLAYER_MAX} notes`,
} as const
type TitleError = (typeof TitleError)[keyof typeof TitleError]

interface PlayerNotes {
  readonly nextId: number
  readonly notes: readonly Note[]
}

export interface NotesStore {
  list(owner: string): ListNotesResult
  add(owner: string, title: unknown): AddNoteResult
  remove(owner: string, noteId: unknown): DeleteNoteResult
  purge(owner: string): void
}

const FIRST_NOTE_ID = 1
const NOBODY: PlayerNotes = { nextId: FIRST_NOTE_ID, notes: [] }

function hasValidLength(title: unknown): title is string {
  return typeof title === 'string' && title.length >= TITLE_MIN_LENGTH && title.length <= TITLE_MAX_LENGTH
}

function refusalOf(title: string, player: PlayerNotes): TitleError | undefined {
  if (player.notes.some((note) => note.title === title)) return TitleError.AlreadyUsed
  if (player.notes.length >= NOTES_PER_PLAYER_MAX) return TitleError.TooManyNotes
  return undefined
}

function rejected(error: TitleError, player: PlayerNotes): AddNoteResult {
  return { outcome: FormOutcome.Rejected, fieldErrors: { title: error }, notes: player.notes }
}

export function createNotesStore(): NotesStore {
  const players = new Map<string, PlayerNotes>()
  const playerOf = (owner: string): PlayerNotes => players.get(owner) ?? NOBODY

  return {
    list: (owner) => ({ notes: playerOf(owner).notes }),

    add(owner, title) {
      const player = playerOf(owner)
      if (!hasValidLength(title)) return rejected(TitleError.WrongLength, player)
      const refusal = refusalOf(title, player)
      if (refusal !== undefined) return rejected(refusal, player)
      const notes = [...player.notes, { id: player.nextId, title }]
      players.set(owner, { nextId: player.nextId + 1, notes })
      return { outcome: FormOutcome.Accepted, notes }
    },

    remove(owner, noteId) {
      const player = playerOf(owner)
      if (!player.notes.some((note) => note.id === noteId)) return { deleted: false, notes: player.notes }
      const notes = player.notes.filter((note) => note.id !== noteId)
      players.set(owner, { nextId: player.nextId, notes })
      return { deleted: true, notes }
    },

    purge(owner) {
      players.delete(owner)
    },
  }
}
