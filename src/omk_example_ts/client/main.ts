import { createUiClient } from '@openmemorykit/ui/sdk'
import { NotesEvent } from '../shared/notes-shared'
import { createNoteDetail } from './note-detail'
import { createNotesForm } from './notes-form'
import { createNotesList } from './notes-list'
import { createNotesPrompt } from './notes-prompt'
import { addNotesRadialEntry } from './notes-radial'
import { createNotesServerLink } from './notes-server-link'

const ui = createUiClient()
const link = createNotesServerLink({
  send: (eventName, ...args) => emitNet(eventName, ...args),
  onReply: (listener) => onNet(NotesEvent.Reply, listener),
})

const list = createNotesList({
  ui,
  link,
  prompt: createNotesPrompt(ui, link),
  form: createNotesForm(ui, link),
  detail: createNoteDetail(ui, link),
})

addNotesRadialEntry(ui, () => void list.open())
