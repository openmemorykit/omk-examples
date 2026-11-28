import { FormOutcome } from '@openmemorykit/ui/contract'
import { describe, expect, it } from 'vitest'
import { createNotesStore, TitleError } from '../../src/omk_example_ts/server/notes-store'
import { NOTES_PER_PAGE, NOTES_PER_PLAYER_MAX, TITLE_MAX_LENGTH } from '../../src/omk_example_ts/shared/notes-shared'

const ALICE = '1'
const BOB = '2'

describe('notes store', () => {
  it('starts with an empty list for every player', () => {
    expect(createNotesStore().list(ALICE)).toEqual({ notes: [] })
  })

  it('adds a note with an id of the player and returns the whole list', () => {
    const store = createNotesStore()
    expect(store.add(ALICE, 'First note')).toEqual({ outcome: FormOutcome.Accepted, notes: [{ id: 1, title: 'First note' }] })
    expect(store.add(ALICE, 'Second note').notes).toEqual([{ id: 1, title: 'First note' }, { id: 2, title: 'Second note' }])
  })

  it('numbers the notes of each player on its own', () => {
    const store = createNotesStore()
    store.add(ALICE, 'First note')
    expect(store.add(BOB, 'Bob note').notes).toEqual([{ id: 1, title: 'Bob note' }])
  })

  it('refuses a title that is too short', () => {
    const store = createNotesStore()
    expect(store.add(ALICE, 'ab')).toEqual({ outcome: FormOutcome.Rejected, fieldErrors: { title: TitleError.WrongLength }, notes: [] })
  })

  it('refuses a title that is too long and accepts the longest one', () => {
    const store = createNotesStore()
    expect(store.add(ALICE, 'x'.repeat(TITLE_MAX_LENGTH + 1)).outcome).toBe(FormOutcome.Rejected)
    expect(store.add(ALICE, 'x'.repeat(TITLE_MAX_LENGTH)).outcome).toBe(FormOutcome.Accepted)
  })

  it('counts the length like the kit, in UTF-16 units', () => {
    const store = createNotesStore()
    expect(store.add(ALICE, 'Réunion d\'été').outcome).toBe(FormOutcome.Accepted)
    expect(store.add(ALICE, '😀'.repeat(TITLE_MAX_LENGTH / 2 + 1)).outcome).toBe(FormOutcome.Rejected)
    expect(store.add(ALICE, '😀'.repeat(TITLE_MAX_LENGTH / 2)).outcome).toBe(FormOutcome.Accepted)
  })

  it.each([undefined, null, 42, { title: 'a title' }, ['a title']])('refuses a title that is not a string (%j)', (title) => {
    expect(createNotesStore().add(ALICE, title).outcome).toBe(FormOutcome.Rejected)
  })

  it('refuses a duplicate title of the same player only', () => {
    const store = createNotesStore()
    store.add(ALICE, 'First note')
    expect(store.add(ALICE, 'First note')).toEqual({
      outcome: FormOutcome.Rejected,
      fieldErrors: { title: TitleError.AlreadyUsed },
      notes: [{ id: 1, title: 'First note' }],
    })
    expect(store.add(BOB, 'First note').outcome).toBe(FormOutcome.Accepted)
  })

  it('refuses the note after the last one allowed', () => {
    const store = createNotesStore()
    for (let index = 0; index < NOTES_PER_PLAYER_MAX; index += 1) store.add(ALICE, `Note ${index}`)
    const refused = store.add(ALICE, 'One too many')
    expect(refused.outcome).toBe(FormOutcome.Rejected)
    expect(refused.fieldErrors).toEqual({ title: TitleError.TooManyNotes })
    expect(store.list(ALICE).notes).toHaveLength(NOTES_PER_PLAYER_MAX)
  })

  it('deletes a note of the player and returns the remaining list', () => {
    const store = createNotesStore()
    store.add(ALICE, 'First note')
    store.add(ALICE, 'Second note')
    expect(store.remove(ALICE, 1)).toEqual({ deleted: true, notes: [{ id: 2, title: 'Second note' }] })
  })

  it('does not reuse the id of a deleted note', () => {
    const store = createNotesStore()
    store.add(ALICE, 'First note')
    store.remove(ALICE, 1)
    expect(store.add(ALICE, 'Second note').notes).toEqual([{ id: 2, title: 'Second note' }])
  })

  it('does not find a note that belongs to another player', () => {
    const store = createNotesStore()
    store.add(ALICE, 'Alice note')
    expect(store.remove(BOB, 1)).toEqual({ deleted: false, notes: [] })
    expect(store.list(ALICE).notes).toHaveLength(1)
  })

  it.each([undefined, '1', 1.5, 99])('does not find the note %j', (noteId) => {
    const store = createNotesStore()
    store.add(ALICE, 'First note')
    expect(store.remove(ALICE, noteId)).toEqual({ deleted: false, notes: [{ id: 1, title: 'First note' }] })
  })

  it('forgets the notes of a player who left, and only his', () => {
    const store = createNotesStore()
    store.add(ALICE, 'Alice note')
    store.add(BOB, 'Bob note')
    store.purge(ALICE)
    expect(store.list(ALICE).notes).toEqual([])
    expect(store.list(BOB).notes).toHaveLength(1)
  })

  it('holds eleven notes, which the list screen shows on two pages', () => {
    const store = createNotesStore()
    for (let index = 0; index <= NOTES_PER_PAGE; index += 1) store.add(ALICE, `Note ${index}`)
    expect(Math.ceil(store.list(ALICE).notes.length / NOTES_PER_PAGE)).toBe(2)
  })
})
