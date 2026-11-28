local helpers = require('test.omk_example_lua.helpers')

describe('notes_form', function()
  local world, control, shared, OmkUi, form_id, list_id

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
    form_id = shared.screen_ids.add
    list_id = shared.screen_ids.list
    helpers.open_list(world, control, shared, { { id = 1, title = 'Existing' } })
    control.select(list_id, helpers.item_ids.add)
    world.run_threads()
  end)

  local function submit(title)
    local outcome = control.submit(form_id, { [helpers.item_ids.title] = title })
    world.run_threads()
    return outcome
  end

  local function answer_last_request(result)
    helpers.reply_to_last_request(world, shared, result)
    world.run_threads()
  end

  it('is a form with one required text field of 3 to 40 characters', function()
    local panel = control.last_call('openForm').arguments[1]

    assert.equal(OmkUi.PanelKind.Form, panel.kind)
    assert.equal(form_id, panel.id)
    assert.same({ 'Add a note', 'Add' }, { panel.title, panel.submitLabel })
    assert.equal(1, #panel.items)
    local field = panel.items[1]
    assert.same(
      { OmkUi.ItemKind.Text, helpers.item_ids.title, 'Title', 'Shopping list', '', 40 },
      { field.kind, field.id, field.label, field.placeholder, field.value, field.maxLength }
    )
    assert.same({
      { kind = OmkUi.RuleKind.Required },
      { kind = OmkUi.RuleKind.MinLength, min = 3 },
    }, field.rules)
  end)

  it('waits for the server before it answers the kit', function()
    local outcome = submit('Buy bread')

    assert.equal(shared.event_names.add_note, world.sent_to_server[#world.sent_to_server].name)
    assert.is_nil(outcome.result)

    answer_last_request({ outcome = OmkUi.FormOutcome.Accepted, notes = {} })

    assert.same({ outcome = OmkUi.FormOutcome.Accepted }, outcome.result)
  end)

  it('sends the typed title to the server', function()
    submit('Buy bread')

    assert.equal('Buy bread', world.sent_to_server[#world.sent_to_server].arguments[2])
  end)

  it('returns the rejection of the server with its field errors, and only the contract fields', function()
    local outcome = submit('Existing')

    answer_last_request({
      outcome = OmkUi.FormOutcome.Rejected,
      fieldErrors = { title = 'This title already exists' },
      notes = { { id = 1, title = 'Existing' } },
    })

    assert.same({
      outcome = OmkUi.FormOutcome.Rejected,
      fieldErrors = { title = 'This title already exists' },
    }, outcome.result)
  end)

  it('returns a rejection with a message when the server does not answer, and notifies nothing', function()
    local outcome = submit('Buy bread')

    world.advance_clock(shared.limits.reply_timeout_ms)

    assert.same({ outcome = OmkUi.FormOutcome.Rejected, message = 'Server did not answer' }, outcome.result)
    assert.equal(0, #control.calls_named('notify'))
  end)

  it('sends an empty title when the value is not text, and lets the server refuse it', function()
    local outcome = control.submit(form_id, { [helpers.item_ids.title] = true })
    world.run_threads()

    assert.equal('', world.sent_to_server[#world.sent_to_server].arguments[2])
    assert.is_nil(outcome.result)
  end)

  it('returns a plain rejection when the server gives no field error', function()
    local outcome = submit('Buy bread')

    answer_last_request({ outcome = OmkUi.FormOutcome.Rejected, notes = {} })

    assert.same({ outcome = OmkUi.FormOutcome.Rejected }, outcome.result)
  end)

  it('notifies the player when the note was added', function()
    submit('Buy bread')
    answer_last_request({ outcome = OmkUi.FormOutcome.Accepted, notes = {} })

    local notification = control.last_call('notify').arguments[1]
    assert.equal(OmkUi.NotificationTone.Success, notification.tone)
    assert.equal('Note added', notification.title)
  end)

  it('does not notify a success when the note was rejected', function()
    submit('ab')
    answer_last_request({ outcome = OmkUi.FormOutcome.Rejected, fieldErrors = { title = 'Too short' }, notes = {} })

    assert.equal(0, #control.calls_named('notify'))
  end)

  it('shows the list again with the new note once the form is closed', function()
    submit('Buy bread')
    answer_last_request({
      outcome = OmkUi.FormOutcome.Accepted,
      notes = { { id = 1, title = 'Existing' }, { id = 2, title = 'Buy bread' } },
    })
    control.clear_calls()

    control.close(form_id, OmkUi.CloseReason.ClosedByOwner)
    world.run_threads()

    local panel = control.last_call('openMenu').arguments[1]
    assert.same({ helpers.item_ids.prompt_toggle, helpers.item_ids.add, 'note.1', 'note.2' }, helpers.item_ids_of(panel))
  end)

  it('does not show the list again after Back: the kit refuses to open it then', function()
    control.clear_calls()

    control.close(form_id, OmkUi.CloseReason.Back)
    world.run_threads()

    assert.equal(0, #control.calls_named('openMenu'))
  end)

  for _, reason in ipairs({ 'CloseAll', 'KitStopped', 'RadialSelection', 'Discarded' }) do
    it('does not show the list again after ' .. reason, function()
      control.clear_calls()

      control.close(form_id, OmkUi.CloseReason[reason])
      world.run_threads()

      assert.equal(0, #control.calls_named('openMenu'))
    end)
  end

  it('keeps the page of the list when it comes back', function()
    helpers.open_list(world, control, shared, helpers.make_notes(11))
    control.select(list_id, helpers.item_ids.next_page)
    control.select(list_id, helpers.item_ids.add)
    world.run_threads()
    submit('Another note')
    answer_last_request({ outcome = OmkUi.FormOutcome.Accepted, notes = helpers.make_notes(12) })

    control.close(form_id, OmkUi.CloseReason.ClosedByOwner)
    world.run_threads()

    assert.equal('Page 2 of 2, 12 notes', control.last_call('openMenu').arguments[1].subtitle)
  end)
end)
