-- Wires the network events to the store. The player is always `source`,
-- the id FiveM gives the event, never something the client sent.
local shared = NotesExample.notes_shared
local events = shared.event_names
local store = NotesExample.notes_store
local value_types = shared.value_types

local player_dropped_event = 'playerDropped'

local function on_net(event_name, handler)
  RegisterNetEvent(event_name)
  AddEventHandler(event_name, handler)
end

-- answer(owner, argument) returns the result sent back with the request id.
local function answer_player(answer)
  return function(request_id, argument)
    local player = source
    if math.type(request_id) ~= value_types.Integer then return end
    if math.type(player) ~= value_types.Integer or player <= 0 then return end
    TriggerClientEvent(events.reply, player, request_id, answer(tostring(player), argument))
  end
end

on_net(events.list_notes, answer_player(function(owner) return store.list(owner) end))
on_net(events.add_note, answer_player(function(owner, title) return store.add(owner, title) end))
on_net(events.delete_note, answer_player(function(owner, note_id) return store.remove(owner, note_id) end))
AddEventHandler(player_dropped_event, function() store.purge(tostring(source)) end)
