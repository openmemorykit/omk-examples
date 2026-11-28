-- The notes of each player, in memory. Lost when the resource restarts.
-- A player's record is replaced as a whole, never changed in place.
local shared = NotesExample.notes_shared
local limits = shared.limits
local form_outcome = shared.form_outcome
local value_types = shared.value_types

local title_error = {
  wrong_length = string.format('Title must have %d to %d characters', limits.title_min_length, limits.title_max_length),
  already_used = 'Title already used',
  too_many_notes = string.format('At most %d notes', limits.notes_per_player_max),
}

local first_note_id = 1
local nobody = { next_id = first_note_id, notes = {} }
local players = {}

local function player_of(owner)
  return players[owner] or nobody
end

local function copy_notes(notes)
  local copies = {}
  for position, note in ipairs(notes) do
    copies[position] = { id = note.id, title = note.title }
  end
  return copies
end

local function has_valid_length(title)
  if type(title) ~= value_types.String then return false end
  local length = utf8.len(title)
  return length ~= nil and length >= limits.title_min_length and length <= limits.title_max_length
end

local function refusal_of(title, player)
  for _, note in ipairs(player.notes) do
    if note.title == title then return title_error.already_used end
  end
  if #player.notes >= limits.notes_per_player_max then return title_error.too_many_notes end
  return nil
end

local function rejected(error_text, player)
  return { outcome = form_outcome.Rejected, fieldErrors = { title = error_text }, notes = copy_notes(player.notes) }
end

local function list(owner)
  return { notes = copy_notes(player_of(owner).notes) }
end

local function add(owner, title)
  local player = player_of(owner)
  if not has_valid_length(title) then return rejected(title_error.wrong_length, player) end
  local refusal = refusal_of(title, player)
  if refusal then return rejected(refusal, player) end
  local notes = copy_notes(player.notes)
  notes[#notes + 1] = { id = player.next_id, title = title }
  players[owner] = { next_id = player.next_id + 1, notes = notes }
  return { outcome = form_outcome.Accepted, notes = copy_notes(notes) }
end

local function notes_without(notes, note_id)
  local kept = {}
  for _, note in ipairs(notes) do
    if note.id ~= note_id then kept[#kept + 1] = { id = note.id, title = note.title } end
  end
  return kept
end

local function remove(owner, note_id)
  local player = player_of(owner)
  local notes = notes_without(player.notes, note_id)
  if #notes == #player.notes then return { deleted = false, notes = copy_notes(player.notes) } end
  players[owner] = { next_id = player.next_id, notes = notes }
  return { deleted = true, notes = copy_notes(notes) }
end

local function purge(owner)
  players[owner] = nil
end

NotesExample.notes_store = {
  list = list,
  add = add,
  remove = remove,
  purge = purge,
}
