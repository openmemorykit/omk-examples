-- Asks the server and waits for the answer. One request id per request, so
-- an answer finds its request; no valid answer within the limit gives nil.
local shared = NotesExample.notes_shared
local events = shared.event_names
local limits = shared.limits
local value_types = shared.value_types

local function is_record(candidate)
  return type(candidate) == value_types.Table
end

local function is_note(candidate)
  return is_record(candidate)
    and math.type(candidate.id) == value_types.Integer
    and type(candidate.title) == value_types.String
end

local function has_notes(candidate)
  if not is_record(candidate) or not is_record(candidate.notes) then return false end
  for position, note in pairs(candidate.notes) do
    if math.type(position) ~= value_types.Integer or not is_note(note) then return false end
  end
  return true
end

local function is_form_outcome(candidate)
  for _, outcome in pairs(OmkUi.FormOutcome) do
    if outcome == candidate then return true end
  end
  return false
end

local function is_list_notes_result(candidate)
  return has_notes(candidate)
end

local function is_add_note_result(candidate)
  return has_notes(candidate) and is_form_outcome(candidate.outcome)
end

local function is_delete_note_result(candidate)
  return has_notes(candidate) and type(candidate.deleted) == value_types.Boolean
end

local waiting = {}
local last_request_id = 0

RegisterNetEvent(events.reply)
AddEventHandler(events.reply, function(request_id, result)
  local pending = waiting[request_id]
  if pending == nil or not pending.check(result) then return end
  waiting[request_id] = nil
  pending.answer:resolve(result)
end)

local function give_up_after_the_limit(request_id)
  Citizen.SetTimeout(limits.reply_timeout_ms, function()
    local pending = waiting[request_id]
    if pending == nil then return end
    waiting[request_id] = nil
    pending.answer:resolve(nil)
  end)
end

-- Returns the server's answer if it passes `check`, or nil when none came in time.
local function request(check, event_name, ...)
  last_request_id = last_request_id + 1
  local request_id = last_request_id
  local answer = promise.new()
  waiting[request_id] = { check = check, answer = answer }
  give_up_after_the_limit(request_id)
  TriggerServerEvent(event_name, request_id, ...)
  return Citizen.Await(answer)
end

NotesExample.notes_server_link = {
  list_notes = function() return request(is_list_notes_result, events.list_notes) end,
  add_note = function(title) return request(is_add_note_result, events.add_note, title) end,
  delete_note = function(note_id) return request(is_delete_note_result, events.delete_note, note_id) end,
}
