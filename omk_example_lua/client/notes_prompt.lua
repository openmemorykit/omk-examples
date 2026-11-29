-- The "Hold [E]: count notes" prompt. It stays on screen after the menu is
-- closed, until the player turns it off in the list.
local screen_ids = NotesExample.notes_shared.screen_ids
local notes_notify = NotesExample.notes_notify

local count_notes_prompt = {
  version = OmkUi.ContractVersion.V1,
  id = screen_ids.prompt,
  label = 'Hold [E]: count notes',
  mode = OmkUi.PromptMode.Hold,
}

local prompt_shown = false

local function count_title(count)
  if count == 1 then return '1 note' end
  return string.format('%d notes', count)
end

local function count_notes()
  local result = NotesExample.notes_server_link.list_notes()
  if result == nil then
    notes_notify.notify_server_did_not_answer()
  else
    notes_notify.notify_title(OmkUi.NotificationTone.Info, count_title(#result.notes))
  end
end

local function set_shown(shown)
  if shown then
    local result = OmkUi.showPrompt(count_notes_prompt, count_notes)
    prompt_shown = result.status == OmkUi.CallStatus.Done
  else
    OmkUi.hidePrompt(screen_ids.prompt)
    prompt_shown = false
  end
end

NotesExample.notes_prompt = {
  is_shown = function() return prompt_shown end,
  set_shown = set_shown,
}
