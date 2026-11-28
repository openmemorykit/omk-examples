-- The submenu of one note, with a Delete action that asks for confirmation.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local item_ids = shared.item_ids

local function notify(tone, title)
  OmkUi.notify({ version = OmkUi.ContractVersion.V1, tone = tone, title = title })
end

local function tell_what_happened(result)
  if result.deleted then
    notify(OmkUi.NotificationTone.Success, 'Note deleted')
  else
    notify(OmkUi.NotificationTone.Warning, 'Note not found')
  end
end

local function delete_note(note)
  local confirmed = OmkUi.confirm({
    version = OmkUi.ContractVersion.V1,
    id = screen_ids.delete_confirmation,
    title = 'Delete note',
    text = string.format('Delete "%s"? This cannot be undone.', note.title),
    confirmLabel = 'Delete',
    danger = true,
  })
  if not confirmed then return end

  local result = NotesExample.notes_server_link.delete_note(note.id)
  if result.timed_out then return end
  tell_what_happened(result)
  NotesExample.notes_list.refresh(result.notes)
  OmkUi.closePanel(screen_ids.detail)
end

local function open(note)
  OmkUi.pushMenu({
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Menu,
    id = screen_ids.detail,
    title = note.title,
    items = {
      {
        kind = OmkUi.ItemKind.Action,
        id = item_ids.delete_note,
        label = 'Delete',
        icon = OmkUi.IconName.Trash,
        variant = OmkUi.ActionVariant.Danger,
      },
    },
  }, screen_ids.list, {
    onSelect = function(item_id)
      if item_id == item_ids.delete_note then delete_note(note) end
    end,
  })
end

NotesExample.note_detail = { open = open }
