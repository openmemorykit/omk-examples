-- The submenu of one note, with a Delete action that asks for confirmation.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local notes_notify = NotesExample.notes_notify

local detail_item_id = { delete = 'delete' }

local function detail_panel(note)
  return {
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Menu,
    id = screen_ids.detail,
    title = note.title,
    items = {
      {
        kind = OmkUi.ItemKind.Action,
        id = detail_item_id.delete,
        label = 'Delete',
        icon = OmkUi.IconName.Trash,
        variant = OmkUi.ActionVariant.Danger,
      },
    },
  }
end

local function delete_confirmation(note)
  return {
    version = OmkUi.ContractVersion.V1,
    id = screen_ids.delete_confirmation,
    title = 'Delete this note?',
    text = string.format('Delete "%s"? This cannot be undone.', note.title),
    confirmLabel = 'Delete',
    cancelLabel = 'Keep',
    danger = true,
  }
end

local function delete_after_confirmation(note, on_notes_changed)
  if not OmkUi.confirm(delete_confirmation(note)) then return end
  local result = NotesExample.notes_server_link.delete_note(note.id)
  if result == nil then
    notes_notify.notify_server_did_not_answer()
    return
  end
  OmkUi.closePanel(screen_ids.detail)
  on_notes_changed(result.notes)
  if result.deleted then
    notes_notify.notify_title(OmkUi.NotificationTone.Success, 'Note deleted')
  else
    notes_notify.notify_title(OmkUi.NotificationTone.Warning, 'Note not found')
  end
end

local function open(note, on_notes_changed)
  OmkUi.pushMenu(detail_panel(note), screen_ids.list, {
    onSelect = function(item_id)
      if item_id == detail_item_id.delete then delete_after_confirmation(note, on_notes_changed) end
    end,
  })
end

NotesExample.note_detail = {
  open = open,
}
