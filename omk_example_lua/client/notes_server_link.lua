-- Asks the server and waits for the answer. One request id per request, so
-- an answer finds its request; no answer within the limit gives a fallback.
local shared = NotesExample.notes_shared
local events = shared.event_names
local limits = shared.limits
local value_types = shared.value_types

local timeout_message = 'Server did not answer'

local promises_by_request_id = {}
local last_request_id = 0

local function give_up_after_the_limit(request_id, answer_promise)
  Citizen.SetTimeout(limits.reply_timeout_ms, function()
    if promises_by_request_id[request_id] == nil then return end
    promises_by_request_id[request_id] = nil
    answer_promise:resolve(nil)
  end)
end

-- Returns the server's answer, or nil when it did not come in time.
local function ask_server(event_name, ...)
  last_request_id = last_request_id + 1
  local request_id = last_request_id
  local answer_promise = promise.new()
  promises_by_request_id[request_id] = answer_promise
  give_up_after_the_limit(request_id, answer_promise)
  TriggerServerEvent(event_name, request_id, ...)
  return Citizen.Await(answer_promise)
end

RegisterNetEvent(events.reply)
AddEventHandler(events.reply, function(request_id, result)
  local answer_promise = promises_by_request_id[request_id]
  if answer_promise == nil or type(result) ~= value_types.Table then return end
  promises_by_request_id[request_id] = nil
  answer_promise:resolve(result)
end)

local function notify_timeout()
  OmkUi.notify({
    version = OmkUi.ContractVersion.V1,
    tone = OmkUi.NotificationTone.Error,
    title = timeout_message,
  })
end

local function list_notes()
  local result = ask_server(events.list_notes)
  if result then return result end
  notify_timeout()
  return { notes = {}, timed_out = true }
end

-- The form shows the message itself, so no notification here.
local function add_note(title)
  local result = ask_server(events.add_note, title)
  if result then return result end
  return { outcome = OmkUi.FormOutcome.Rejected, message = timeout_message, timed_out = true }
end

local function delete_note(note_id)
  local result = ask_server(events.delete_note, note_id)
  if result then return result end
  notify_timeout()
  return { deleted = false, notes = {}, timed_out = true }
end

NotesExample.notes_server_link = {
  list_notes = list_notes,
  add_note = add_note,
  delete_note = delete_note,
}
