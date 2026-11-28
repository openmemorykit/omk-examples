import { CloseReason, FormOutcome, ItemKind, NotificationTone, PanelKind, RuleKind } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi, type Mock } from 'vitest'
import { createNotesForm } from '../../src/omk_example_ts/client/notes-form'
import { NotesId, TITLE_MAX_LENGTH, TITLE_MIN_LENGTH } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeNotesServerLink, notesNamed } from '../support/fake-notes-server-link'
import { createFakeUiClient } from '../support/fake-ui-client'

function setup(): { ui: ReturnType<typeof createFakeUiClient>; link: ReturnType<typeof createFakeNotesServerLink>; onAdded: Mock; onClosed: Mock } {
  const ui = createFakeUiClient()
  const link = createFakeNotesServerLink()
  const onAdded = vi.fn()
  const onClosed = vi.fn()
  createNotesForm(ui, link).open({ onAdded, onClosed })
  return { ui, link, onAdded, onClosed }
}

describe('notes form', () => {
  it('opens one form with a required title of 3 to 40 characters', () => {
    const { ui } = setup()
    const panel = ui.callsNamed('openForm')[0]?.args[0]
    expect(panel).toMatchObject({ kind: PanelKind.Form, id: NotesId.Add, title: 'Add a note', submitLabel: 'Add' })
    expect(panel).toMatchObject({
      items: [
        {
          id: 'title',
          kind: ItemKind.Text,
          label: 'Title',
          placeholder: 'Shopping list',
          maxLength: TITLE_MAX_LENGTH,
          rules: [{ kind: RuleKind.Required }, { kind: RuleKind.MinLength, min: TITLE_MIN_LENGTH }],
        },
      ],
    })
  })

  it('sends the title to the server and hands the new list to the caller when accepted', async () => {
    const { ui, link, onAdded } = setup()
    link.addNote.mockResolvedValue({ outcome: FormOutcome.Accepted, notes: notesNamed(1) })
    await expect(ui.submit(NotesId.Add, { title: 'Note 1' })).resolves.toEqual({ outcome: FormOutcome.Accepted })
    expect(link.addNote).toHaveBeenCalledWith('Note 1')
    expect(onAdded).toHaveBeenCalledWith(notesNamed(1))
  })

  it('notifies the player that the note was added', async () => {
    const { ui, link } = setup()
    link.addNote.mockResolvedValue({ outcome: FormOutcome.Accepted, notes: notesNamed(1) })
    await ui.submit(NotesId.Add, { title: 'Note 1' })
    expect(ui.callsNamed('notify').map((call) => call.args[0])).toEqual([{ version: 1, tone: NotificationTone.Success, title: 'Note added' }])
  })

  it('does not notify a success when the note is rejected or the server does not answer', async () => {
    const { ui, link } = setup()
    link.addNote.mockResolvedValueOnce({ outcome: FormOutcome.Rejected, notes: [] })
    await ui.submit(NotesId.Add, { title: 'Note 1' })
    link.addNote.mockResolvedValueOnce(undefined)
    await ui.submit(NotesId.Add, { title: 'Note 1' })
    expect(ui.callsNamed('notify')).toHaveLength(0)
  })

  it('rejects with the field errors of the server and leaves the list alone', async () => {
    const { ui, link, onAdded } = setup()
    link.addNote.mockResolvedValue({ outcome: FormOutcome.Rejected, fieldErrors: { title: 'Title already used' }, notes: notesNamed(1) })
    await expect(ui.submit(NotesId.Add, { title: 'Note 1' })).resolves.toEqual({ outcome: FormOutcome.Rejected, fieldErrors: { title: 'Title already used' } })
    expect(onAdded).not.toHaveBeenCalled()
  })

  it('rejects without field errors when the server gives none', async () => {
    const { ui, link } = setup()
    link.addNote.mockResolvedValue({ outcome: FormOutcome.Rejected, notes: [] })
    await expect(ui.submit(NotesId.Add, { title: 'Note 1' })).resolves.toEqual({ outcome: FormOutcome.Rejected })
  })

  it('rejects with a message when the server does not answer', async () => {
    const { ui, link, onAdded } = setup()
    link.addNote.mockResolvedValue(undefined)
    await expect(ui.submit(NotesId.Add, { title: 'Note 1' })).resolves.toEqual({ outcome: FormOutcome.Rejected, message: 'Server did not answer' })
    expect(onAdded).not.toHaveBeenCalled()
  })

  it('sends an empty title when the value is not text, and lets the server refuse it', async () => {
    const { ui, link } = setup()
    await ui.submit(NotesId.Add, { title: true })
    expect(link.addNote).toHaveBeenCalledWith('')
  })

  it('asks for the list again when the kit closes the form after the player was accepted', () => {
    const { ui, onClosed } = setup()
    ui.closeFromKit(NotesId.Add, CloseReason.ClosedByOwner)
    expect(onClosed).toHaveBeenCalledTimes(1)
  })

  it.each([CloseReason.Back, CloseReason.CloseAll, CloseReason.RadialSelection, CloseReason.Discarded, CloseReason.KitStopped])(
    'does not ask for the list again after %s',
    (reason) => {
      const { ui, onClosed } = setup()
      ui.closeFromKit(NotesId.Add, reason)
      expect(onClosed).not.toHaveBeenCalled()
    },
  )
})
