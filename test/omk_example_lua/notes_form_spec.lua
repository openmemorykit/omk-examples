local helpers = require('test.omk_example_lua.helpers')

describe('notes_form', function()
  local world, control, shared, OmkUi, form_id, list_id

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
    form_id = shared.screen_ids.add_form
    list_id = shared.screen_ids.list
    helpers.open_list(world, control, shared, { { id = 1, title = 'Existing' } })
    control.select(list_id, shared.item_ids.add_note)
    world.run_threads()
  end)

  local function submit(title)
    local outcome = control.submit(form_id, { [shared.item_ids.title_field] = title })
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
    assert.equal(1, #panel.items)
    local field = panel.items[1]
    assert.same({ OmkUi.ItemKind.Text, shared.item_ids.title_field, '', 40 }, { field.kind, field.id, field.value, field.maxLength })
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

  it('returns a rejection with a message when the server does not answer', function()
    local outcome = submit('Buy bread')

    world.advance_clock(shared.limits.reply_timeout_ms)

    assert.same({ outcome = OmkUi.FormOutcome.Rejected, message = 'Server did not answer' }, outcome.result)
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
    assert.same({ shared.item_ids.show_prompt, shared.item_ids.add_note, 'note.1', 'note.2' }, helpers.item_ids_of(panel))
  end)

  it('shows the list again when the player goes back from the form', function()
    control.close(form_id, OmkUi.CloseReason.Back)
    world.run_threads()

    assert.equal(list_id, control.last_call('openMenu').arguments[1].id)
  end)

  for _, reason in ipairs({ 'CloseAll', 'KitStopped', 'RadialSelection', 'Discarded' }) do
    it('does not show the list again after ' .. reason, function()
      control.clear_calls()

      control.close(form_id, OmkUi.CloseReason[reason])
      world.run_threads()

      assert.equal(0, #control.calls_named('openMenu'))
    end)
  end
end)
