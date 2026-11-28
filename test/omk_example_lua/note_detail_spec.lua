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
    control.select(detail_id, helpers.item_ids.delete)
    world.run_threads()
  end

  it('is a submenu of the list with a danger Delete action', function()
    local call = control.last_call('pushMenu')
    local panel, parent_id = call.arguments[1], call.arguments[2]

    assert.equal(OmkUi.PanelKind.Menu, panel.kind)
    assert.equal(list_id, parent_id)
    assert.same({ helpers.item_ids.delete }, helpers.item_ids_of(panel))
    assert.is_nil(panel.subtitle)
    local delete = panel.items[1]
    assert.same({ OmkUi.ItemKind.Action, OmkUi.ActionVariant.Danger, OmkUi.IconName.Trash }, { delete.kind, delete.variant, delete.icon })
  end)

  it('asks a danger confirmation naming the note before anything is sent', function()
    select_delete()

    assert.same({
      version = OmkUi.ContractVersion.V1,
      id = shared.screen_ids.delete_confirmation,
      title = 'Delete this note?',
      text = 'Delete "Buy bread"? This cannot be undone.',
      confirmLabel = 'Delete',
      cancelLabel = 'Keep',
      danger = true,
    }, control.last_call('confirm').arguments[1])
    assert.equal(1, #world.sent_to_server)
  end)

  it('ignores an item that is not the delete action', function()
    control.select(detail_id, 'other')
    world.run_threads()

    assert.equal(0, #control.calls_named('confirm'))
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

    it('closes the detail, updates the list and notifies, in that order, once the server answered', function()
      helpers.reply_to_last_request(world, shared, { deleted = true, notes = { { id = 6, title = 'Call Sam' } } })
      world.run_threads()

      local order = {}
      for _, call in ipairs(control.calls) do
        if call.name == 'closePanel' or call.name == 'updatePanel' or call.name == 'notify' then
          order[#order + 1] = call.name
        end
      end
      assert.same({ 'closePanel', 'updatePanel', 'notify' }, order)
      local notification = control.last_call('notify').arguments[1]
      assert.equal(OmkUi.NotificationTone.Success, notification.tone)
      assert.equal('Note deleted', notification.title)
      local panel = control.last_call('updatePanel').arguments[1]
      assert.equal(list_id, panel.id)
      assert.same({ helpers.item_ids.prompt_toggle, helpers.item_ids.add, 'note.6' }, helpers.item_ids_of(panel))
      assert.equal(detail_id, control.last_call('closePanel').arguments[1])
    end)

    it('says the note was not found when the server could not delete it', function()
      helpers.reply_to_last_request(world, shared, { deleted = false, notes = notes })
      world.run_threads()

      local notification = control.last_call('notify').arguments[1]
      assert.equal(OmkUi.NotificationTone.Warning, notification.tone)
      assert.equal('Note not found', notification.title)
    end)

    it('only shows the timeout notification when the server does not answer, and keeps the detail and the list', function()
      world.advance_clock(shared.limits.reply_timeout_ms)

      local notifications = control.calls_named('notify')
      assert.equal(1, #notifications)
      assert.equal('Server did not answer', notifications[1].arguments[1].title)
      assert.equal(OmkUi.NotificationTone.Error, notifications[1].arguments[1].tone)
      assert.equal(0, #control.calls_named('updatePanel'))
      assert.equal(0, #control.calls_named('closePanel'))
    end)
  end)
end)
