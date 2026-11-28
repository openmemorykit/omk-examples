import { FormOutcome } from '@openmemorykit/ui/contract'
import { vi, type Mock } from 'vitest'
import type { NotesServerLink } from '../../src/omk_example_ts/client/notes-server-link'
import type { Note } from '../../src/omk_example_ts/shared/notes-shared'

export interface FakeNotesServerLink extends NotesServerLink {
  listNotes: Mock<NotesServerLink['listNotes']>
  addNote: Mock<NotesServerLink['addNote']>
  deleteNote: Mock<NotesServerLink['deleteNote']>
}

export function createFakeNotesServerLink(): FakeNotesServerLink {
  return {
    listNotes: vi.fn<NotesServerLink['listNotes']>(() => Promise.resolve({ notes: [] })),
    addNote: vi.fn<NotesServerLink['addNote']>(() => Promise.resolve({ outcome: FormOutcome.Accepted, notes: [] })),
    deleteNote: vi.fn<NotesServerLink['deleteNote']>(() => Promise.resolve({ deleted: true, notes: [] })),
  }
}

export function notesNamed(count: number): Note[] {
  return Array.from({ length: count }, (_unused, index) => ({ id: index + 1, title: `Note ${index + 1}` }))
}
