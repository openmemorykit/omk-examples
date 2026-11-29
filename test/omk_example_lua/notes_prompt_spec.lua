local helpers = require('test.omk_example_lua.helpers')

describe('notes_prompt', function()
  local world, control, shared, OmkUi, list_id

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
    list_id = shared.screen_ids.list
    helpers.open_list(world, control, shared, helpers.make_notes(3))
    control.change(list_id, helpers.item_ids.prompt_toggle, true)
    world.run_threads()
  end)

  it('is a hold prompt that says what it does', function()
    local prompt = control.last_call('showPrompt').arguments[1]

    assert.same({
      version = OmkUi.ContractVersion.V1,
      id = shared.screen_ids.prompt,
      label = 'Hold [E]: count notes',
      mode = OmkUi.PromptMode.Hold,
    }, prompt)
  end)

  it('counts the notes on the server and notifies the number when completed', function()
    control.complete_prompt(shared.screen_ids.prompt)
    world.run_threads()
    assert.equal(shared.event_names.list_notes, world.sent_to_server[#world.sent_to_server].name)

    helpers.reply_to_last_request(world, shared, { notes = helpers.make_notes(3) })
    world.run_threads()

    local notification = control.last_call('notify').arguments[1]
    assert.equal(OmkUi.NotificationTone.Info, notification.tone)
    assert.equal('3 notes', notification.title)
  end)

  it('notifies once when the server does not answer, not a second time with a count', function()
    control.complete_prompt(shared.screen_ids.prompt)
    world.run_threads()

    world.advance_clock(shared.limits.reply_timeout_ms)

    local notifications = control.calls_named('notify')
    assert.equal(1, #notifications)
    assert.same({
      version = OmkUi.ContractVersion.V1,
      tone = OmkUi.NotificationTone.Error,
      title = 'Server did not answer',
    }, notifications[1].arguments[1])
  end)

  it('says "1 note" in the singular', function()
    control.complete_prompt(shared.screen_ids.prompt)
    world.run_threads()

    helpers.reply_to_last_request(world, shared, { notes = helpers.make_notes(1) })
    world.run_threads()

    assert.equal('1 note', control.last_call('notify').arguments[1].title)
  end)

  it('counts zero notes', function()
    control.complete_prompt(shared.screen_ids.prompt)
    world.run_threads()

    helpers.reply_to_last_request(world, shared, { notes = {} })
    world.run_threads()

    assert.equal('0 notes', control.last_call('notify').arguments[1].title)
  end)
end)

describe('notes_prompt when the kit refuses the prompt', function()
  local control, notes_prompt

  before_each(function()
    local world, notes_example
    world, control, notes_example = helpers.load_client()
    local OmkUi = world.environment.OmkUi
    control.result_by_call_name.showPrompt = {
      status = OmkUi.CallStatus.Refused,
      errors = { { path = 'prompt', code = OmkUi.ContractErrorCode.QuotaExceeded } },
    }
    notes_prompt = notes_example.notes_prompt
  end)

  it('is not shown, so the switch does not say "on" with nothing on screen', function()
    notes_prompt.set_shown(true)

    assert.equal(1, #control.calls_named('showPrompt'))
    assert.is_false(notes_prompt.is_shown())
  end)

  it('is shown again once the kit accepts the prompt after a refusal', function()
    notes_prompt.set_shown(true)
    control.result_by_call_name.showPrompt = nil

    notes_prompt.set_shown(true)

    assert.is_true(notes_prompt.is_shown())
  end)
end)
