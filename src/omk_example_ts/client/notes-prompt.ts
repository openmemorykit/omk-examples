import { CallStatus, ContractVersion, NotificationTone, PromptMode, type Prompt } from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { NotesId } from '../shared/notes-shared'
import { notifyServerDidNotAnswer, notifyTitle } from './notes-notify'
import type { NotesServerLink } from './notes-server-link'

export interface NotesPrompt {
  isShown(): boolean
  setShown(shown: boolean): void
}

const COUNT_NOTES_PROMPT: Prompt = {
  version: ContractVersion.V1,
  id: NotesId.Prompt,
  label: 'Hold [E]: count notes',
  mode: PromptMode.Hold,
}

function countTitle(count: number): string {
  return count === 1 ? '1 note' : `${count} notes`
}

export function createNotesPrompt(ui: UiClient, link: NotesServerLink): NotesPrompt {
  let promptShown = false

  async function countNotes(): Promise<void> {
    const result = await link.listNotes()
    if (result === undefined) notifyServerDidNotAnswer(ui)
    else notifyTitle(ui, NotificationTone.Info, countTitle(result.notes.length))
  }

  return {
    isShown: () => promptShown,
    setShown(shown) {
      if (shown) {
        const result = ui.showPrompt(COUNT_NOTES_PROMPT, () => void countNotes())
        promptShown = result.status === CallStatus.Done
      } else {
        ui.hidePrompt(NotesId.Prompt)
        promptShown = false
      }
    },
  }
}
