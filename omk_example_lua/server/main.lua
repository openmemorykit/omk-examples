-- Wires the network events to the store. The player is always `source`,
-- the id FiveM gives the event, never something the client sent.
local shared = NotesExample.notes_shared
local events = shared.event_names
local store = NotesExample.notes_store
local value_types = shared.value_types

local player_dropped_event = 'playerDropped'

-- handle(player_source, ...) returns the result sent back with the request id.
local function answer_requests(event_name, handle)
  RegisterNetEvent(event_name)
  AddEventHandler(event_name, function(request_id, ...)
    local player_source = source
    if math.type(request_id) ~= value_types.Integer then return end
    TriggerClientEvent(events.reply, player_source, request_id, handle(player_source, ...))
  end)
end

answer_requests(events.list_notes, function(player_source)
  return { notes = store.list(player_source) }
end)

answer_requests(events.add_note, function(player_source, title)
  return store.add(player_source, title)
end)

answer_requests(events.delete_note, function(player_source, note_id)
  return store.delete(player_source, note_id)
end)

AddEventHandler(player_dropped_event, function()
  store.forget(source)
end)
