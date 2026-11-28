local helpers = require('test.omk_example_lua.helpers')

describe('notes_radial (registered by client/main.lua)', function()
  local world, control, shared, OmkUi

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
  end)

  it('registers one radial entry titled Notes when the resource starts', function()
    local calls = control.calls_named('addRadialEntry')

    assert.equal(1, #calls)
    assert.same({
      version = OmkUi.ContractVersion.V1,
      id = shared.screen_ids.radial_entry,
      label = 'Notes',
      description = 'Your notes',
      icon = OmkUi.IconName.List,
    }, calls[1].arguments[1])
  end)

  it('asks the server for the notes when the entry is selected', function()
    control.select_radial(shared.screen_ids.radial_entry)
    world.run_threads()

    assert.equal(shared.event_names.list_notes, world.sent_to_server[1].name)
  end)

  it('opens the list only once the server has answered', function()
    control.select_radial(shared.screen_ids.radial_entry)
    world.run_threads()
    assert.equal(0, #control.calls_named('openMenu'))

    helpers.reply_to_last_request(world, shared, { notes = {} })
    world.run_threads()

    assert.equal(shared.screen_ids.list, control.last_call('openMenu').arguments[1].id)
  end)
end)
