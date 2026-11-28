-- The "Add note" form. The server checks the title again and answers.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local item_ids = shared.item_ids
local limits = shared.limits

-- After these the player left the menu on purpose: do not bring the list back.
local reasons_that_end_the_menu = {
  [OmkUi.CloseReason.CloseAll] = true,
  [OmkUi.CloseReason.KitStopped] = true,
  [OmkUi.CloseReason.RadialSelection] = true,
  [OmkUi.CloseReason.Discarded] = true,
}

local function build_panel()
  return {
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Form,
    id = screen_ids.add_form,
    title = 'Add note',
    submitLabel = 'Save',
    items = {
      {
        kind = OmkUi.ItemKind.Text,
        id = item_ids.title_field,
        label = 'Title',
        value = '',
        maxLength = limits.title_max,
        rules = {
          { kind = OmkUi.RuleKind.Required },
          { kind = OmkUi.RuleKind.MinLength, min = limits.title_min },
        },
      },
    },
  }
end

-- The kit only accepts its own fields in a form result: the notes stay here.
local function submit(values)
  local result = NotesExample.notes_server_link.add_note(values[item_ids.title_field])
  if result.outcome == OmkUi.FormOutcome.Accepted then
    NotesExample.notes_list.remember(result.notes)
    OmkUi.notify({
      version = OmkUi.ContractVersion.V1,
      tone = OmkUi.NotificationTone.Success,
      title = 'Note added',
    })
  end
  return { outcome = result.outcome, fieldErrors = result.fieldErrors, message = result.message }
end

local function show_list_again(reason)
  if reasons_that_end_the_menu[reason] then return end
  NotesExample.notes_list.reopen()
end

local function open()
  OmkUi.openForm(build_panel(), { onSubmit = submit, onClose = show_list_again })
end

NotesExample.notes_form = { open = open }
