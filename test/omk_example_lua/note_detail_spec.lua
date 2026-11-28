local helpers = require('test.omk_example_lua.helpers')

describe('note_detail', function()
  local world, control, shared, OmkUi, detail_id, list_id
  local notes = { { id = 5, title = 'Buy bread' }, { id = 6, title = 'Call Sam' } }

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
    detail_id = shared.screen_ids.detail
    list_id = shared.screen_ids.list
    helpers.open_list(world, control, shared, notes)
    control.select(list_id, 'note.5')
    world.run_threads()
  end)

  local function select_delete()
    control.select(detail_id, shared.item_ids.delete_note)
    world.run_threads()
  end

  it('is a submenu of the list with a danger Delete action', function()
    local call = control.last_call('pushMenu')
    local panel, parent_id = call.arguments[1], call.arguments[2]

    assert.equal(OmkUi.PanelKind.Menu, panel.kind)
    assert.equal(list_id, parent_id)
    assert.same({ shared.item_ids.delete_note }, helpers.item_ids_of(panel))
    local delete = panel.items[1]
    assert.same({ OmkUi.ItemKind.Action, OmkUi.ActionVariant.Danger, OmkUi.IconName.Trash }, { delete.kind, delete.variant, delete.icon })
  end)

  it('asks a danger confirmation naming the note before anything is sent', function()
    select_delete()

    local request = control.last_call('confirm').arguments[1]
    assert.is_true(request.danger)
    assert.equal(OmkUi.ContractVersion.V1, request.version)
    assert.truthy(request.text:find('Buy bread', 1, true))
    assert.equal(1, #world.sent_to_server)
  end)

  it('does nothing more when the player declines', function()
    control.confirm_answer = false

    select_delete()

    assert.equal(1, #world.sent_to_server)
    assert.equal(0, #control.calls_named('notify'))
    assert.equal(0, #control.calls_named('updatePanel'))
  end)

  describe('when the player confirms', function()
    before_each(function()
      control.confirm_answer = true
      select_delete()
    end)

    it('sends deleteNote with the note id', function()
      local sent = world.sent_to_server[#world.sent_to_server]

      assert.equal(shared.event_names.delete_note, sent.name)
      assert.equal(5, sent.arguments[2])
    end)

    it('notifies, updates the list and closes the detail once the server answered', function()
      helpers.reply_to_last_request(world, shared, { deleted = true, notes = { { id = 6, title = 'Call Sam' } } })
      world.run_threads()

      local notification = control.last_call('notify').arguments[1]
      assert.equal(OmkUi.NotificationTone.Success, notification.tone)
      assert.equal('Note deleted', notification.title)
      local panel = control.last_call('updatePanel').arguments[1]
      assert.equal(list_id, panel.id)
      assert.same({ shared.item_ids.show_prompt, shared.item_ids.add_note, 'note.6' }, helpers.item_ids_of(panel))
      assert.equal(detail_id, control.last_call('closePanel').arguments[1])
    end)

    it('says the note was not found when the server could not delete it', function()
      helpers.reply_to_last_request(world, shared, { deleted = false, notes = notes })
      world.run_threads()

      local notification = control.last_call('notify').arguments[1]
      assert.equal(OmkUi.NotificationTone.Warning, notification.tone)
      assert.equal('Note not found', notification.title)
    end)

    it('only shows the timeout notification when the server does not answer, and keeps the list', function()
      world.advance_clock(shared.limits.reply_timeout_ms)

      assert.equal(1, #control.calls_named('notify'))
      assert.equal(0, #control.calls_named('updatePanel'))
    end)
  end)
end)
