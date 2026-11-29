local helpers = require('test.omk_example_lua.helpers')

describe('server/main.lua', function()
  local world, store, shared, events, outcomes
  local player = 7
  local other_player = 8
  local owner = tostring(player)
  local other_owner = tostring(other_player)

  before_each(function()
    local notes_example
    world, notes_example = helpers.load_server()
    store = notes_example.notes_store
    shared = notes_example.notes_shared
    events = shared.event_names
    outcomes = shared.form_outcome
  end)

  local function last_answer()
    return world.sent_to_client[#world.sent_to_client]
  end

  it('answers listNotes to the player who asked, with the request id', function()
    store.add(owner, 'Buy bread')

    world.receive_network_event(player, events.list_notes, 3)

    local answer = last_answer()
    assert.equal(events.reply, answer.name)
    assert.equal(player, answer.target)
    assert.equal(3, answer.arguments[1])
    assert.same({ notes = { { id = 1, title = 'Buy bread' } } }, answer.arguments[2])
  end)

  it('answers addNote with the outcome and the notes', function()
    world.receive_network_event(player, events.add_note, 1, 'Buy bread')

    local result = last_answer().arguments[2]
    assert.equal(outcomes.Accepted, result.outcome)
    assert.same({ { id = 1, title = 'Buy bread' } }, result.notes)
  end)

  it('rechecks the title itself: a title the form would never send is rejected', function()
    world.receive_network_event(player, events.add_note, 1, 'x')

    local result = last_answer().arguments[2]
    assert.equal(outcomes.Rejected, result.outcome)
    assert.is_string(result.fieldErrors.title)
  end)

  it('rejects a duplicate title', function()
    world.receive_network_event(player, events.add_note, 1, 'Buy bread')
    world.receive_network_event(player, events.add_note, 2, 'Buy bread')

    assert.equal(outcomes.Rejected, last_answer().arguments[2].outcome)
  end)

  it('answers deleteNote for a note of the player', function()
    store.add(owner, 'Buy bread')

    world.receive_network_event(player, events.delete_note, 4, 1)

    assert.same({ deleted = true, notes = {} }, last_answer().arguments[2])
  end)

  it('does not delete the note of another player', function()
    store.add(owner, 'Buy bread')

    world.receive_network_event(other_player, events.delete_note, 4, 1)

    assert.is_false(last_answer().arguments[2].deleted)
    assert.equal(1, #store.list(owner).notes)
  end)

  it('uses the source of the event, never a player id sent by the client', function()
    world.receive_network_event(player, events.add_note, 1, 'Mine', other_player)

    assert.equal(1, #store.list(owner).notes)
    assert.equal(0, #store.list(other_owner).notes)
  end)

  it('ignores a request whose source is not a player: another resource triggered it locally', function()
    world.trigger_local_event('', events.list_notes, 1)
    world.trigger_local_event(0, events.list_notes, 1)
    world.trigger_local_event(-1, events.add_note, 2, 'Buy bread')
    world.trigger_local_event(1.5, events.add_note, 3, 'Buy bread')

    assert.equal(0, #world.sent_to_client)
    assert.same({}, store.list('').notes)
    assert.same({}, store.list('1.5').notes)
    assert.same({}, store.list('0').notes)
    assert.same({}, store.list('-1').notes)
  end)

  it('ignores a request whose id is not an integer', function()
    world.receive_network_event(player, events.list_notes, 'three')
    world.receive_network_event(player, events.list_notes, 1.5)
    world.receive_network_event(player, events.list_notes, 1e21)
    world.receive_network_event(player, events.list_notes, nil)
    world.receive_network_event(player, events.add_note, {}, 'Buy bread')

    assert.equal(0, #world.sent_to_client)
    assert.equal(0, #store.list(owner).notes)
  end)

  it('answers a request even when its arguments are missing or of the wrong type', function()
    world.receive_network_event(player, events.add_note, 1)
    world.receive_network_event(player, events.delete_note, 2)
    world.receive_network_event(player, events.delete_note, 3, {})

    assert.equal(3, #world.sent_to_client)
    assert.equal(outcomes.Rejected, world.sent_to_client[1].arguments[2].outcome)
    assert.is_false(world.sent_to_client[2].arguments[2].deleted)
    assert.is_false(world.sent_to_client[3].arguments[2].deleted)
  end)

  it('forgets the notes of a player who drops', function()
    store.add(owner, 'Buy bread')

    world.trigger_local_event(player, 'playerDropped', 'Quit')

    assert.same({ notes = {} }, store.list(owner))
  end)

  it('keeps the notes of the players who stay', function()
    store.add(owner, 'Buy bread')
    store.add(other_owner, 'Call Sam')

    world.trigger_local_event(player, 'playerDropped', 'Quit')

    assert.equal(1, #store.list(other_owner).notes)
  end)

  it('registers every request event as a network event and nothing else', function()
    assert.has_no.errors(function()
      world.receive_network_event(player, events.list_notes, 1)
      world.receive_network_event(player, events.add_note, 2, 'Some title')
      world.receive_network_event(player, events.delete_note, 3, 1)
    end)
    assert.has_error(function() world.receive_network_event(player, events.reply, 1, {}) end)
  end)
end)
