-- The notes of each player, in memory. Lost when the resource restarts.
local shared = NotesExample.notes_shared
local limits = shared.limits
local form_outcome = shared.form_outcome
local value_types = shared.value_types

local notes_by_player = {}

local function copy_notes(notes)
  local copies = {}
  for position, note in ipairs(notes) do
    copies[position] = { id = note.id, title = note.title }
  end
  return copies
end

local function title_exists(record, title)
  for _, note in ipairs(record.notes) do
    if note.title == title then return true end
  end
  return false
end

-- Returns the text of the first problem with the title, or nil.
local function title_problem(record, title)
  if type(title) ~= value_types.String then return 'Title is required' end
  local length = utf8.len(title)
  if length == nil then return 'Title is not valid text' end
  if length < limits.title_min or length > limits.title_max then
    return string.format('Title must be %d to %d characters', limits.title_min, limits.title_max)
  end
  if #record.notes >= limits.notes_per_player then
    return string.format('You already have %d notes', limits.notes_per_player)
  end
  if title_exists(record, title) then return 'This title already exists' end
  return nil
end

local function record_of(player_source)
  local record = notes_by_player[player_source]
  if record == nil then
    record = { next_id = 1, notes = {} }
    notes_by_player[player_source] = record
  end
  return record
end

local function notes_of(player_source)
  local record = notes_by_player[player_source]
  return record and copy_notes(record.notes) or {}
end

local function add(player_source, title)
  local record = record_of(player_source)
  local problem = title_problem(record, title)
  if problem then
    return { outcome = form_outcome.Rejected, fieldErrors = { title = problem }, notes = notes_of(player_source) }
  end
  record.notes[#record.notes + 1] = { id = record.next_id, title = title }
  record.next_id = record.next_id + 1
  return { outcome = form_outcome.Accepted, notes = notes_of(player_source) }
end

local function position_of_note(record, note_id)
  for position, note in ipairs(record.notes) do
    if note.id == note_id then return position end
  end
  return nil
end

local function delete(player_source, note_id)
  local record = notes_by_player[player_source]
  local position = record and position_of_note(record, note_id)
  if position == nil then return { deleted = false, notes = notes_of(player_source) } end
  table.remove(record.notes, position)
  return { deleted = true, notes = notes_of(player_source) }
end

NotesExample.notes_store = {
  list = notes_of,
  add = add,
  delete = delete,
  forget = function(player_source) notes_by_player[player_source] = nil end,
}
