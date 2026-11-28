import { ContractVersion, NotificationTone } from '@openmemorykit/ui/contract'
import type { UiClient } from '@openmemorykit/ui/sdk/core'
import { SERVER_DID_NOT_ANSWER } from '../shared/notes-shared'

export function notifyTitle(ui: UiClient, tone: NotificationTone, title: string): void {
  ui.notify({ version: ContractVersion.V1, tone, title })
}

export function notifyServerDidNotAnswer(ui: UiClient): void {
  notifyTitle(ui, NotificationTone.Error, SERVER_DID_NOT_ANSWER)
}
