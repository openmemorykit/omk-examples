import { ContractVersion, IconName, type RadialEntry } from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId } from '../shared/notes-shared'

const NOTES_ENTRY: RadialEntry = {
  version: ContractVersion.V1,
  id: NotesId.Main,
  label: 'Notes',
  description: 'Your notes',
  icon: IconName.List,
}

export function addNotesRadialEntry(ui: UiClient, openList: () => void): void {
  ui.addRadialEntry(NOTES_ENTRY, () => openList())
}
