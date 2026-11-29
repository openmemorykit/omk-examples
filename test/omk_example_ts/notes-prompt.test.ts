import { ContractErrorCode, NotificationTone, PromptMode, refusedCall } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi } from 'vitest'
import { createNotesPrompt } from '../../src/omk_example_ts/client/notes-prompt'
import { NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeNotesServerLink, notesNamed } from '../support/fake-notes-server-link'
import { createFakeUiClient } from '../support/fake-ui-client'

function setup(): { ui: ReturnType<typeof createFakeUiClient>; link: ReturnType<typeof createFakeNotesServerLink>; prompt: ReturnType<typeof createNotesPrompt> } {
  const ui = createFakeUiClient()
  const link = createFakeNotesServerLink()
  return { ui, link, prompt: createNotesPrompt(ui, link) }
}

describe('notes prompt', () => {
  it('starts hidden', () => {
    expect(setup().prompt.isShown()).toBe(false)
  })

  it('shows a hold prompt that names the key and the action', () => {
    const { ui, prompt } = setup()
    prompt.setShown(true)
    expect(prompt.isShown()).toBe(true)
    expect(ui.callsNamed('showPrompt')[0]?.args[0]).toEqual({ version: 1, id: NotesId.Prompt, label: 'Hold [E]: count notes', mode: PromptMode.Hold })
  })

  it('hides the prompt', () => {
    const { ui, prompt } = setup()
    prompt.setShown(true)
    prompt.setShown(false)
    expect(prompt.isShown()).toBe(false)
    expect(ui.callsNamed('hidePrompt')[0]?.args).toEqual([NotesId.Prompt])
  })

  it('is not shown when the kit refuses the prompt, so the switch does not say "on" with nothing on screen', () => {
    const { ui, prompt } = setup()
    ui.resultByCallName.set('showPrompt', refusedCall([{ path: 'prompt', code: ContractErrorCode.QuotaExceeded }]))
    prompt.setShown(true)
    expect(prompt.isShown()).toBe(false)
  })

  it('is shown again once the kit accepts the prompt after a refusal', () => {
    const { ui, prompt } = setup()
    ui.resultByCallName.set('showPrompt', refusedCall([{ path: 'prompt', code: ContractErrorCode.QuotaExceeded }]))
    prompt.setShown(true)
    ui.resultByCallName.delete('showPrompt')
    prompt.setShown(true)
    expect(prompt.isShown()).toBe(true)
  })

  it('notifies how many notes the player has when the hold completes', async () => {
    const { ui, link, prompt } = setup()
    link.listNotes.mockResolvedValue({ notes: notesNamed(3) })
    prompt.setShown(true)
    ui.completePrompt(NotesId.Prompt)
    await vi.waitFor(() => expect(ui.callsNamed('notify')).toHaveLength(1))
    expect(ui.callsNamed('notify')[0]?.args[0]).toEqual({ version: 1, tone: NotificationTone.Info, title: '3 notes' })
  })

  it.each([
    [0, '0 notes'],
    [1, '1 note'],
    [2, '2 notes'],
  ])('writes %i note(s) as "%s"', async (count, title) => {
    const { ui, link, prompt } = setup()
    link.listNotes.mockResolvedValue({ notes: notesNamed(count) })
    prompt.setShown(true)
    ui.completePrompt(NotesId.Prompt)
    await vi.waitFor(() => expect(ui.callsNamed('notify')).toHaveLength(1))
    expect(ui.callsNamed('notify')[0]?.args[0]).toMatchObject({ title })
  })

  it('tells the player when the server does not answer', async () => {
    const { ui, link, prompt } = setup()
    link.listNotes.mockResolvedValue(undefined)
    prompt.setShown(true)
    ui.completePrompt(NotesId.Prompt)
    await vi.waitFor(() => expect(ui.callsNamed('notify')).toHaveLength(1))
    expect(ui.callsNamed('notify')[0]?.args[0]).toEqual({ version: 1, tone: NotificationTone.Error, title: 'Server did not answer' })
  })
})
