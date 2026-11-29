import { CALL_DONE, ContractErrorCode, ContractVersion, ItemKind, NotificationTone, PanelKind, PromptMode, refusedCall, type MenuPanel, type Prompt } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi } from 'vitest'
import { NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeUiClient } from './fake-ui-client'

const PROMPT: Prompt = { version: ContractVersion.V1, id: NotesId.Prompt, label: 'Hold [E]: count notes', mode: PromptMode.Hold }
const MENU: MenuPanel = {
  version: ContractVersion.V1,
  kind: PanelKind.Menu,
  id: NotesId.List,
  title: 'Notes',
  items: [{ id: 'info', kind: ItemKind.Info, label: 'Notes', value: '0' }],
}
const OCCUPIED = refusedCall([{ path: 'panel', code: ContractErrorCode.Occupied }])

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

  it('answers done to every call until a result is set for a call name', () => {
    const ui = createFakeUiClient()
    expect(ui.openMenu(MENU, {})).toEqual(CALL_DONE)
    expect(ui.resultByCallName.size).toBe(0)
  })

  it('returns the result set for a call name to every later call of that name, and to no other', () => {
    const ui = createFakeUiClient()
    ui.resultByCallName.set('openMenu', OCCUPIED)
    expect(ui.openMenu(MENU, {})).toEqual(OCCUPIED)
    expect(ui.openMenu(MENU, {})).toEqual(OCCUPIED)
    expect(ui.notify({ version: ContractVersion.V1, tone: NotificationTone.Info, title: 'Hello' })).toEqual(CALL_DONE)
  })

  it('still records a call that the kit refuses', () => {
    const ui = createFakeUiClient()
    ui.resultByCallName.set('showPrompt', OCCUPIED)
    ui.showPrompt(PROMPT, vi.fn())
    expect(ui.callsNamed('showPrompt')).toHaveLength(1)
  })

  it('answers version() with versionAnswer, the kit answering by default and not answering when null', () => {
    const ui = createFakeUiClient()
    expect(ui.version()).toEqual({ kit: '0.4.0', contract: [ContractVersion.V1] })
    ui.versionAnswer = null
    expect(ui.version()).toBeNull()
    ui.versionAnswer = { kit: '0.5.0', contract: [ContractVersion.V1] }
    expect(ui.version()?.kit).toBe('0.5.0')
  })
})
