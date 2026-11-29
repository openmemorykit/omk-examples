import { ContractVersion, PromptMode, type Prompt } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi } from 'vitest'
import { NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeUiClient } from './fake-ui-client'

const PROMPT: Prompt = { version: ContractVersion.V1, id: NotesId.Prompt, label: 'Hold [E]: count notes', mode: PromptMode.Hold }

describe('the fake UiClient', () => {
  it('runs the handler of a prompt at each completion until hidePrompt, like the real SDK', () => {
    const ui = createFakeUiClient()
    const onComplete = vi.fn()
    ui.showPrompt(PROMPT, onComplete)
    ui.completePrompt(NotesId.Prompt)
    ui.completePrompt(NotesId.Prompt)
    expect(onComplete).toHaveBeenCalledTimes(2)
    ui.hidePrompt(NotesId.Prompt)
    expect(() => ui.completePrompt(NotesId.Prompt)).toThrow()
  })
})
