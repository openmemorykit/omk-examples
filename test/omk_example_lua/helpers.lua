-- Shared setup for the specs: a fake FiveM world with the example loaded.
local fivem_fake = require('test.support.fivem_fake')
local fake_omk_ui = require('test.support.fake_omk_ui')

local helpers = {}

-- The element ids each screen agreed on with the TypeScript example; the
-- alignment test compares them to the ones in the source.
helpers.item_ids = {
  prompt_toggle = 'prompt',
  add = 'add',
  previous_page = 'previous-page',
  next_page = 'next-page',
  delete = 'delete',
  title = 'title',
}

-- Client side: the fake OmkUi takes the place of '@omk_ui/lib/client.lua'.
-- Returns the world, the OmkUi control (calls, simulated replies) and the
-- NotesExample table the scripts built.
function helpers.load_client()
  local world = fivem_fake.new_world()
  local OmkUi, control = fake_omk_ui.new(world)
  world.environment.OmkUi = OmkUi
  world.load_resource('client')
  world.forbid_new_globals()
  return world, control, world.environment.NotesExample
end

function helpers.load_server()
  local world = fivem_fake.new_world()
  world.load_resource('server')
  world.forbid_new_globals()
  return world, world.environment.NotesExample
end

-- Sends the server's answer to the last request the client made.
function helpers.reply_to_last_request(world, shared, result)
  local request = world.sent_to_server[#world.sent_to_server]
  world.receive_network_event(0, shared.event_names.reply, request.arguments[1], result)
end

function helpers.titles_of(notes)
  local titles = {}
  for _, note in ipairs(notes) do titles[#titles + 1] = note.title end
  return titles
end

function helpers.make_notes(count)
  local notes = {}
  for number = 1, count do notes[number] = { id = number, title = 'Note ' .. number } end
  return notes
end

-- Walks the real path: radial entry, request to the server, answer. Returns
-- the list panel the player sees.
function helpers.open_list(world, control, shared, notes)
  control.select_radial(shared.screen_ids.main)
  world.run_threads()
  helpers.reply_to_last_request(world, shared, { notes = notes })
  world.run_threads()
  return control.last_call('openMenu').arguments[1]
end

function helpers.item_ids_of(panel)
  local ids = {}
  for _, item in ipairs(panel.items) do ids[#ids + 1] = item.id end
  return ids
end

function helpers.find_item(panel, item_id)
  for _, item in ipairs(panel.items) do
    if item.id == item_id then return item end
  end
end

return helpers
