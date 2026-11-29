import { NotesEvent } from '../shared/notes-shared'
import { createNotesStore } from './notes-store'

const store = createNotesStore()

type Answer = (owner: string, argument: unknown) => unknown

function answerPlayer(answer: Answer): (requestId: unknown, argument: unknown) => void {
  return (requestId, argument) => {
    const player = source
    if (!Number.isSafeInteger(requestId) || !Number.isSafeInteger(player) || player <= 0) return
    emitNet(NotesEvent.Reply, player, requestId, answer(String(player), argument))
  }
}

onNet(NotesEvent.ListNotes, answerPlayer((owner) => store.list(owner)))
onNet(NotesEvent.AddNote, answerPlayer((owner, title) => store.add(owner, title)))
onNet(NotesEvent.DeleteNote, answerPlayer((owner, noteId) => store.remove(owner, noteId)))
on('playerDropped', () => store.purge(String(source)))
