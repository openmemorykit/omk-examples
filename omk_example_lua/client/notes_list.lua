-- The list of notes: a toggle for the prompt, an Add action, one link per
-- note, ten notes per page. The notes and the page being shown are one value,
-- `view`, replaced as a whole and never changed in place.
local shared = NotesExample.notes_shared
local screen_ids = shared.screen_ids
local limits = shared.limits
local value_types = shared.value_types
local notes_notify = NotesExample.notes_notify

local list_item_id = {
  prompt_toggle = 'prompt',
  add = 'add',
  previous_page = 'previous-page',
  next_page = 'next-page',
}

local first_page = 1

local function note_item_id(note)
  return 'note.' .. note.id
end

local function page_count_of(view)
  return math.max(1, (#view.notes + limits.notes_per_page - 1) // limits.notes_per_page)
end

local function notes_on_page(view)
  local notes = {}
  local first = (view.page - 1) * limits.notes_per_page + 1
  local last = math.min(#view.notes, view.page * limits.notes_per_page)
  for position = first, last do notes[#notes + 1] = view.notes[position] end
  return notes
end

local function note_item(note)
  return { kind = OmkUi.ItemKind.Link, id = note_item_id(note), label = note.title, value = '#' .. note.id }
end

local function page_link(id, label, target_page, page_count)
  return {
    kind = OmkUi.ItemKind.Link,
    id = id,
    label = label,
    value = string.format('%d/%d', target_page, page_count),
  }
end

local function previous_page_links(view)
  if view.page <= first_page then return {} end
  return { page_link(list_item_id.previous_page, 'Previous page', view.page - 1, page_count_of(view)) }
end

local function next_page_links(view)
  if view.page >= page_count_of(view) then return {} end
  return { page_link(list_item_id.next_page, 'Next page', view.page + 1, page_count_of(view)) }
end

local function append_all(items, more_items)
  table.move(more_items, 1, #more_items, #items + 1, items)
end

local function list_panel(view, prompt_shown)
  local items = {
    { kind = OmkUi.ItemKind.Toggle, id = list_item_id.prompt_toggle, label = 'Show prompt', value = prompt_shown },
    {
      kind = OmkUi.ItemKind.Action,
      id = list_item_id.add,
      label = 'Add a note',
      icon = OmkUi.IconName.Plus,
      variant = OmkUi.ActionVariant.Primary,
    },
  }
  append_all(items, previous_page_links(view))
  for _, note in ipairs(notes_on_page(view)) do items[#items + 1] = note_item(note) end
  append_all(items, next_page_links(view))
  return {
    version = OmkUi.ContractVersion.V1,
    kind = OmkUi.PanelKind.Menu,
    id = screen_ids.list,
    title = 'Notes',
    subtitle = string.format('Page %d of %d, %s', view.page, page_count_of(view), shared.note_count_text(#view.notes)),
    items = items,
  }
end

local view = { notes = {}, page = first_page }

local function panel_now()
  return list_panel(view, NotesExample.notes_prompt.is_shown())
end

-- Keeps the page the player is on, unless the notes no longer reach it.
local function remember(notes)
  view = { notes = notes, page = math.min(view.page, page_count_of({ notes = notes, page = view.page })) }
end

local function refresh(notes)
  remember(notes)
  OmkUi.updatePanel(panel_now())
end

local function go_to_page(page)
  view = { notes = view.notes, page = page }
  OmkUi.updatePanel(panel_now())
end

-- select_item opens the form, whose close calls reopen, which sets select_item as the handler.
local reopen

local function find_chosen_note(item_id)
  for _, note in ipairs(notes_on_page(view)) do
    if note_item_id(note) == item_id then return note end
  end
  return nil
end

local selection_by_item_id = {
  [list_item_id.add] = function()
    NotesExample.notes_form.open({ on_added = remember, on_closed = reopen })
  end,
  [list_item_id.previous_page] = function() go_to_page(view.page - 1) end,
  [list_item_id.next_page] = function() go_to_page(view.page + 1) end,
}

local function select_item(item_id)
  local selection = selection_by_item_id[item_id]
  if selection then return selection() end
  local chosen = find_chosen_note(item_id)
  if chosen then NotesExample.note_detail.open(chosen, refresh) end
end

local function change_item(item_id, value)
  if item_id == list_item_id.prompt_toggle and type(value) == value_types.Boolean then
    NotesExample.notes_prompt.set_shown(value)
  end
end

function reopen()
  OmkUi.openMenu(panel_now(), { onSelect = select_item, onChange = change_item })
end

local function open()
  local result = NotesExample.notes_server_link.list_notes()
  if result == nil then
    notes_notify.notify_server_did_not_answer()
    return
  end
  view = { notes = result.notes, page = first_page }
  reopen()
end

NotesExample.notes_list = {
  open = open,
  reopen = reopen,
  remember = remember,
  refresh = refresh,
}
