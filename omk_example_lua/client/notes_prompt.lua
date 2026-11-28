-- The "Hold [E]: count notes" prompt. It stays on screen after the menu is
-- closed, until the player turns it off in the list.
local screen_ids = NotesExample.notes_shared.screen_ids

local prompt_visible = false

local function count_notes()
  local result = NotesExample.notes_server_link.list_notes()
  OmkUi.notify({
    version = OmkUi.ContractVersion.V1,
    tone = OmkUi.NotificationTone.Info,
    title = string.format('%d notes', #result.notes),
  })
end

local function show()
  OmkUi.showPrompt({
    version = OmkUi.ContractVersion.V1,
    id = screen_ids.prompt,
    label = 'Hold [E]: count notes',
    mode = OmkUi.PromptMode.Hold,
  }, count_notes)
end

local function set_visible(visible)
  prompt_visible = visible and true or false
  if prompt_visible then
    show()
  else
    OmkUi.hidePrompt(screen_ids.prompt)
  end
end

NotesExample.notes_prompt = {
  is_visible = function() return prompt_visible end,
  set_visible = set_visible,
}
