-- The "Notes" entry of the radial menu: selecting it opens the list.
local screen_ids = NotesExample.notes_shared.screen_ids

local function register()
  OmkUi.addRadialEntry({
    version = OmkUi.ContractVersion.V1,
    id = screen_ids.radial_entry,
    label = 'Notes',
    description = 'Your notes',
    icon = OmkUi.IconName.List,
  }, function()
    NotesExample.notes_list.open()
  end)
end

NotesExample.notes_radial = { register = register }
