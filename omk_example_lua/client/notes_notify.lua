-- Several screens send these two notifications, so they are written once here.
local shared = NotesExample.notes_shared

local function notify_title(tone, title)
  OmkUi.notify({ version = OmkUi.ContractVersion.V1, tone = tone, title = title })
end

local function notify_server_did_not_answer()
  notify_title(OmkUi.NotificationTone.Error, shared.texts.server_did_not_answer)
end

NotesExample.notes_notify = {
  notify_title = notify_title,
  notify_server_did_not_answer = notify_server_did_not_answer,
}
