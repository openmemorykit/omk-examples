-- The "Notes" entry of the radial menu: selecting it opens the list.
local screen_ids = NotesExample.notes_shared.screen_ids

local notes_entry = {
  version = OmkUi.ContractVersion.V1,
  id = screen_ids.main,
  label = 'Notes',
  description = 'Your notes',
  icon = OmkUi.IconName.List,
}

local function add_notes_radial_entry(open_list)
  OmkUi.addRadialEntry(notes_entry, function() open_list() end)
end

NotesExample.notes_radial = {
  add_notes_radial_entry = add_notes_radial_entry,
}
