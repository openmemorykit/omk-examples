-- The list of notes: a toggle for the prompt, an Add action, one link per
-- note, ten notes per page. The page being shown is kept in this file.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local item_ids = shared.item_ids
local limits = shared.limits

local notes_shown = {}
local page_shown = 1
local note_by_item_id = {}

local function page_count(notes)
  return math.max(1, (#notes + limits.notes_per_page - 1) // limits.notes_per_page)
end

local function note_links(notes, page)
  local links, notes_by_id = {}, {}
  local first = (page - 1) * limits.notes_per_page + 1
  local last = math.min(#notes, page * limits.notes_per_page)
  for position = first, last do
    local note = notes[position]
    local item_id = item_ids.note_prefix .. note.id
    notes_by_id[item_id] = note
    links[#links + 1] = {
      kind = OmkUi.ItemKind.Link,
      id = item_id,
      label = note.title,
      value = '#' .. note.id,
    }
  end
  return links, notes_by_id
end

local function paging_link(item_id, label, target_page, total_pages)
  return {
    kind = OmkUi.ItemKind.Link,
    id = item_id,
    label = label,
    value = string.format('%d/%d', target_page, total_pages),
  }
end

local function fixed_items(prompt_visible)
  return {
    { kind = OmkUi.ItemKind.Toggle, id = item_ids.show_prompt, label = 'Show prompt', value = prompt_visible },
    {
      kind = OmkUi.ItemKind.Action,
      id = item_ids.add_note,
      label = 'Add note',
      icon = OmkUi.IconName.Plus,
      variant = OmkUi.ActionVariant.Primary,
    },
  }
end

-- Pure: the panel for these notes and this page, and which note each link opens.
local function build_panel(notes, page, prompt_visible)
  local total_pages = page_count(notes)
  local items = fixed_items(prompt_visible)
  if page > 1 then
    items[#items + 1] = paging_link(item_ids.previous_page, 'Previous page', page - 1, total_pages)
  end
  local links, notes_by_id = note_links(notes, page)
  table.move(links, 1, #links, #items + 1, items)
  if page < total_pages then
    items[#items + 1] = paging_link(item_ids.next_page, 'Next page', page + 1, total_pages)
  end
  return {
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Menu,
    id = screen_ids.list,
    title = 'Notes',
    subtitle = string.format('Page %d of %d, %d notes', page, total_pages, #notes),
    items = items,
  }, notes_by_id
end

local function panel_to_show()
  local panel, notes_by_id = build_panel(notes_shown, page_shown, NotesExample.notes_prompt.is_visible())
  note_by_item_id = notes_by_id
  return panel
end

local function go_to_page(page)
  page_shown = page
  OmkUi.updatePanel(panel_to_show())
end

local selection_by_item_id = {
  [item_ids.add_note] = function() NotesExample.notes_form.open() end,
  [item_ids.previous_page] = function() go_to_page(page_shown - 1) end,
  [item_ids.next_page] = function() go_to_page(page_shown + 1) end,
}

local function select_item(item_id)
  local selection = selection_by_item_id[item_id]
  if selection then return selection() end
  local note = note_by_item_id[item_id]
  if note then NotesExample.note_detail.open(note) end
end

local function change_item(item_id, value)
  if item_id == item_ids.show_prompt then NotesExample.notes_prompt.set_visible(value) end
end

-- Keeps the page the player is on, unless the notes no longer reach it.
local function remember(notes)
  notes_shown = notes
  page_shown = math.min(page_shown, page_count(notes))
end

local function reopen()
  OmkUi.openMenu(panel_to_show(), { onSelect = select_item, onChange = change_item })
end

local function open()
  local result = NotesExample.notes_server_link.list_notes()
  page_shown = 1
  remember(result.notes)
  reopen()
end

local function refresh(notes)
  remember(notes)
  OmkUi.updatePanel(panel_to_show())
end

NotesExample.notes_list = {
  open = open,
  reopen = reopen,
  remember = remember,
  refresh = refresh,
}
