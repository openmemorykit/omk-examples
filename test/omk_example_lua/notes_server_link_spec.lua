local helpers = require('test.omk_example_lua.helpers')

describe('notes_server_link', function()
  local world, control, link, shared, events, limits, OmkUi

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    link = notes_example.notes_server_link
    shared = notes_example.notes_shared
    events = shared.event_names
    limits = shared.limits
    OmkUi = world.environment.OmkUi
  end)

  -- Runs the call in a thread, as the SDK does for every handler.
  local function start(call)
    local box = {}
    world.CreateThread(function() box.result = call() end)
    world.run_threads()
    return box
  end

  it('registers the reply event as a network event', function()
    assert.has_no.errors(function()
      world.receive_network_event(0, events.reply, 12345, { notes = {} })
    end)
  end)

  it('sends listNotes with an increasing request id and waits for the answer', function()
    local box = start(function() return link.list_notes() end)

    assert.equal(1, #world.sent_to_server)
    assert.equal(events.list_notes, world.sent_to_server[1].name)
    assert.equal(1, world.sent_to_server[1].arguments[1])
    assert.is_nil(box.result)

    helpers.reply_to_last_request(world, shared, { notes = { { id = 1, title = 'Buy bread' } } })
    world.run_threads()

    assert.same({ notes = { { id = 1, title = 'Buy bread' } } }, box.result)
  end)

  it('sends addNote with the request id and the title', function()
    start(function() return link.add_note('Buy bread') end)

    local sent = world.sent_to_server[1]
    assert.equal(events.add_note, sent.name)
    assert.same({ 1, 'Buy bread' }, { sent.arguments[1], sent.arguments[2] })
  end)

  it('sends deleteNote with the request id and the note id', function()
    start(function() return link.delete_note(4) end)

    local sent = world.sent_to_server[1]
    assert.equal(events.delete_note, sent.name)
    assert.same({ 1, 4 }, { sent.arguments[1], sent.arguments[2] })
  end)

  it('uses a new request id for each request', function()
    start(function() return link.list_notes() end)
    start(function() return link.list_notes() end)

    assert.same({ 1, 2 }, { world.sent_to_server[1].arguments[1], world.sent_to_server[2].arguments[1] })
  end)

  it('keeps two requests apart: each reply goes to its own request', function()
    local first = start(function() return link.list_notes() end)
    local second = start(function() return link.delete_note(1) end)

    world.receive_network_event(0, events.reply, 2, { deleted = true, notes = {} })
    world.receive_network_event(0, events.reply, 1, { notes = { { id = 1, title = 'Keep' } } })
    world.run_threads()

    assert.is_true(second.result.deleted)
    assert.equal('Keep', first.result.notes[1].title)
  end)

  it('ignores a reply with an unknown request id', function()
    local box = start(function() return link.list_notes() end)

    world.receive_network_event(0, events.reply, 99, { notes = { { id = 1, title = 'Wrong' } } })
    world.receive_network_event(0, events.reply, 'one', { notes = {} })
    world.receive_network_event(0, events.reply, nil, { notes = {} })
    world.run_threads()

    assert.is_nil(box.result)
    assert.equal(0, #control.calls_named('notify'))
  end)

  it('ignores a reply that is not a table', function()
    local box = start(function() return link.list_notes() end)

    world.receive_network_event(0, events.reply, 1, 'not a table')
    world.run_threads()

    assert.is_nil(box.result)
  end)

  it('uses a reply only once', function()
    local box = start(function() return link.list_notes() end)

    helpers.reply_to_last_request(world, shared, { notes = {} })
    world.run_threads()
    world.receive_network_event(0, events.reply, 1, { notes = { { id = 1, title = 'Late' } } })
    world.run_threads()

    assert.same({ notes = {} }, box.result)
  end)

  describe('when the server does not answer within the delay', function()
    local function wait_for_the_delay() world.advance_clock(limits.reply_timeout_ms) end

    it('waits for the whole delay before giving up', function()
      local box = start(function() return link.add_note('Buy bread') end)

      world.advance_clock(limits.reply_timeout_ms - 1)

      assert.is_nil(box.result)
    end)

    it('answers addNote with a rejected form result and a message', function()
      local box = start(function() return link.add_note('Buy bread') end)

      wait_for_the_delay()

      assert.equal(OmkUi.FormOutcome.Rejected, box.result.outcome)
      assert.equal('Server did not answer', box.result.message)
    end)

    it('answers listNotes with an empty list and notifies', function()
      local box = start(function() return link.list_notes() end)

      wait_for_the_delay()

      assert.same({}, box.result.notes)
      local notification = control.last_call('notify').arguments[1]
      assert.equal(OmkUi.NotificationTone.Error, notification.tone)
      assert.equal('Server did not answer', notification.title)
    end)

    it('answers deleteNote with nothing deleted and notifies', function()
      local box = start(function() return link.delete_note(1) end)

      wait_for_the_delay()

      assert.is_false(box.result.deleted)
      assert.equal(1, #control.calls_named('notify'))
    end)

    it('flags the timed out result so a screen can skip its own message', function()
      local box = start(function() return link.delete_note(1) end)

      wait_for_the_delay()

      assert.is_true(box.result.timed_out)
    end)

    it('ignores the answer that arrives afterwards', function()
      local box = start(function() return link.list_notes() end)
      wait_for_the_delay()
      local result_at_timeout = box.result

      world.receive_network_event(0, shared.event_names.reply, 1, { notes = { { id = 1, title = 'Late' } } })
      world.run_threads()

      assert.equal(result_at_timeout, box.result)
      assert.equal(1, #control.calls_named('notify'))
    end)

    it('does not time out a request that was answered in time', function()
      local box = start(function() return link.list_notes() end)
      helpers.reply_to_last_request(world, shared, { notes = {} })
      world.run_threads()

      wait_for_the_delay()

      assert.same({ notes = {} }, box.result)
      assert.equal(0, #control.calls_named('notify'))
    end)
  end)
end)
