-- The "Add a note" form. Its rules are a comfort for the player: a client can
-- send anything, so the server checks the title again and answers.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local limits = shared.limits
local value_types = shared.value_types
local notes_notify = NotesExample.notes_notify

local form_item_id = { title = 'title' }

-- Back, CloseAll and the other reasons end the menu: only the close that follows an accepted form brings the list back.
local reasons_that_reopen_the_list = { [OmkUi.CloseReason.ClosedByOwner] = true }

local add_note_form = {
  version = OmkUi.ContractVersion.V1,
  kind = OmkUi.PanelKind.Form,
  id = screen_ids.add,
  title = 'Add a note',
  submitLabel = 'Add',
  items = {
    {
      kind = OmkUi.ItemKind.Text,
      id = form_item_id.title,
      label = 'Title',
      value = '',
      maxLength = limits.title_max_length,
      placeholder = 'Shopping list',
      rules = {
        { kind = OmkUi.RuleKind.Required },
        { kind = OmkUi.RuleKind.MinLength, min = limits.title_min_length },
      },
    },
  },
}

local function title_of(values)
  local title = values[form_item_id.title]
  return type(title) == value_types.String and title or ''
end

-- The kit only accepts its own fields in a form result: the notes stay here.
local function submit(values, on_added)
  local result = NotesExample.notes_server_link.add_note(title_of(values))
  if result == nil then
    return { outcome = OmkUi.FormOutcome.Rejected, message = shared.texts.server_did_not_answer }
  end
  if result.outcome == OmkUi.FormOutcome.Accepted then
    on_added(result.notes)
    notes_notify.notify_title(OmkUi.NotificationTone.Success, 'Note added')
    return { outcome = OmkUi.FormOutcome.Accepted }
  end
  return { outcome = OmkUi.FormOutcome.Rejected, fieldErrors = result.fieldErrors }
end

local function open(handlers)
  OmkUi.openForm(add_note_form, {
    onSubmit = function(values) return submit(values, handlers.on_added) end,
    onClose = function(reason)
      if reasons_that_reopen_the_list[reason] then handlers.on_closed() end
    end,
  })
end

NotesExample.notes_form = {
  open = open,
}
