import { IconName } from '@openmemorykit/ui/contract'
import { describe, expect, it, vi } from 'vitest'
import { addNotesRadialEntry } from '../../src/omk_example_ts/client/notes-radial'
import { NotesId } from '../../src/omk_example_ts/shared/notes-shared'
import { createFakeUiClient } from '../support/fake-ui-client'

describe('notes radial entry', () => {
  it('adds one entry titled Notes', () => {
    const ui = createFakeUiClient()
    addNotesRadialEntry(ui, vi.fn())
    expect(ui.callsNamed('addRadialEntry')).toHaveLength(1)
    expect(ui.callsNamed('addRadialEntry')[0]?.args[0]).toEqual({ version: 1, id: NotesId.Main, label: 'Notes', description: 'Your notes', icon: IconName.List })
  })

  it('opens the list when the entry is chosen', () => {
    const ui = createFakeUiClient()
    const openList = vi.fn()
    addNotesRadialEntry(ui, openList)
    ui.selectRadial(NotesId.Main)
    expect(openList).toHaveBeenCalledTimes(1)
  })
})
