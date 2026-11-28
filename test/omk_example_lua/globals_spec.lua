local fivem_fake = require('test.support.fivem_fake')
local fake_omk_ui = require('test.support.fake_omk_ui')

describe('globals', function()
  local manifest

  setup(function()
    manifest = fivem_fake.read_manifest('omk_example_lua/fxmanifest.lua')
  end)

  local function new_world_with_omk_ui()
    local world = fivem_fake.new_world()
    world.environment.OmkUi = (fake_omk_ui.new(world))
    return world
  end

  local function files_in_load_order(side)
    local files = {}
    for _, group in ipairs({ manifest.shared, manifest[side] }) do
      for _, file in ipairs(group) do
        if file:sub(1, 1) ~= '@' then files[#files + 1] = file end
      end
    end
    return files
  end

  for _, side in ipairs({ 'client', 'server' }) do
    it('creates no global except NotesExample, on the ' .. side .. ' side, file by file', function()
      local world = new_world_with_omk_ui()
      local real_globals_before = {}
      for name in pairs(_G) do real_globals_before[name] = true end

      local added_by_file = {}
      for _, file in ipairs(files_in_load_order(side)) do
        added_by_file[file] = world.load_file('omk_example_lua/' .. file)
      end

      for file, added in pairs(added_by_file) do
        if file == manifest.shared[1] then
          assert.same({ 'NotesExample' }, added, file)
        else
          assert.same({}, added, file)
        end
      end
      for name in pairs(_G) do assert.is_true(real_globals_before[name], 'real _G gained ' .. name) end
    end)
  end

  it('creates no global while the screens run either', function()
    -- helpers.load_client forbids new globals after loading: any leak throws.
    local helpers = require('test.omk_example_lua.helpers')
    local world, control, notes_example = helpers.load_client()
    local shared = notes_example.notes_shared

    local list_id, form_id = shared.screen_ids.list, shared.screen_ids.add_form
    local function step(action)
      action()
      world.run_threads()
    end

    local function walk_every_screen()
      helpers.open_list(world, control, shared, helpers.make_notes(11))
      step(function() control.select(list_id, shared.item_ids.next_page) end)
      step(function() control.change(list_id, shared.item_ids.show_prompt, true) end)
      step(function() control.select(list_id, shared.item_ids.add_note) end)
      step(function() control.submit(form_id, { [shared.item_ids.title_field] = 'Some title' }) end)
      step(function() control.close(form_id, 'back') end)
      step(function() control.select(list_id, 'note.11') end)
      step(function() control.select(shared.screen_ids.detail, shared.item_ids.delete_note) end)
      step(function() control.complete_prompt(shared.screen_ids.prompt) end)
    end

    assert.has_no.errors(walk_every_screen)
  end)
end)
