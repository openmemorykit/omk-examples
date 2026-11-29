local helpers = require('test.omk_example_lua.helpers')

describe('notes_list', function()
  local world, control, shared, OmkUi, item_ids, list_id

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
    item_ids = helpers.item_ids
    list_id = shared.screen_ids.list
  end)

  local function open_list(notes)
    return helpers.open_list(world, control, shared, notes)
  end

  local function select_item(item_id)
    control.select(list_id, item_id)
    world.run_threads()
  end

  it('is a menu with a toggle, an Add action and one link per note, the id on the right', function()
    local panel = open_list({ { id = 5, title = 'Buy bread' }, { id = 6, title = 'Call Sam' } })

    assert.equal(OmkUi.PanelKind.Menu, panel.kind)
    assert.equal(OmkUi.ContractVersion.V1, panel.version)
    assert.equal('Notes', panel.title)
    assert.same({ item_ids.prompt_toggle, item_ids.add, 'note.5', 'note.6' }, helpers.item_ids_of(panel))
    assert.equal(OmkUi.ItemKind.Toggle, helpers.find_item(panel, item_ids.prompt_toggle).kind)
    assert.equal('Show prompt', helpers.find_item(panel, item_ids.prompt_toggle).label)
    assert.is_false(helpers.find_item(panel, item_ids.prompt_toggle).value)
    local add = helpers.find_item(panel, item_ids.add)
    assert.same(
      { OmkUi.ItemKind.Action, 'Add a note', OmkUi.ActionVariant.Primary, OmkUi.IconName.Plus },
      { add.kind, add.label, add.variant, add.icon }
    )
    local link = helpers.find_item(panel, 'note.5')
    assert.same({ OmkUi.ItemKind.Link, 'Buy bread', '#5' }, { link.kind, link.label, link.value })
  end)

  it('shows the page and the counter in the subtitle', function()
    local panel = open_list(helpers.make_notes(3))

    assert.equal('Page 1 of 1, 3 notes', panel.subtitle)
  end)

  it('writes the counter of one note in the singular', function()
    local panel = open_list(helpers.make_notes(1))

    assert.equal('Page 1 of 1, 1 note', panel.subtitle)
  end)

  it('with no note still shows one page and no paging link', function()
    local panel = open_list({})

    assert.same({ item_ids.prompt_toggle, item_ids.add }, helpers.item_ids_of(panel))
    assert.equal('Page 1 of 1, 0 notes', panel.subtitle)
  end)

  it('shows ten notes and a next page link when there are eleven: two pages', function()
    local panel = open_list(helpers.make_notes(11))

    local ids = helpers.item_ids_of(panel)
    assert.equal(2 + 10 + 1, #ids)
    assert.equal(item_ids.next_page, ids[#ids])
    local next_page = helpers.find_item(panel, item_ids.next_page)
    assert.same({ OmkUi.ItemKind.Link, 'Next page', '2/2' }, { next_page.kind, next_page.label, next_page.value })
    assert.equal('Page 1 of 2, 11 notes', panel.subtitle)
  end)

  it('shows the same ten notes in one page when there are exactly ten', function()
    local panel = open_list(helpers.make_notes(10))

    assert.is_nil(helpers.find_item(panel, item_ids.next_page))
    assert.equal('Page 1 of 1, 10 notes', panel.subtitle)
  end)

  it('goes to the second page with updatePanel, the previous page link before the last note', function()
    open_list(helpers.make_notes(11))

    select_item(item_ids.next_page)

    local panel = control.last_call('updatePanel').arguments[1]
    assert.equal(list_id, panel.id)
    assert.same({ item_ids.prompt_toggle, item_ids.add, item_ids.previous_page, 'note.11' }, helpers.item_ids_of(panel))
    local previous_page = helpers.find_item(panel, item_ids.previous_page)
    assert.same({ OmkUi.ItemKind.Link, 'Previous page', '1/2' }, { previous_page.kind, previous_page.label, previous_page.value })
    assert.equal('Page 2 of 2, 11 notes', panel.subtitle)
  end)

  it('goes back to the first page', function()
    open_list(helpers.make_notes(11))
    select_item(item_ids.next_page)

    select_item(item_ids.previous_page)

    local panel = control.last_call('updatePanel').arguments[1]
    assert.equal('Page 1 of 2, 11 notes', panel.subtitle)
    assert.is_nil(helpers.find_item(panel, item_ids.previous_page))
  end)

  it('does not ask the server again to turn the page', function()
    open_list(helpers.make_notes(11))

    select_item(item_ids.next_page)

    assert.equal(1, #world.sent_to_server)
  end)

  it('opens the add form when Add is selected', function()
    open_list({})

    select_item(item_ids.add)

    assert.equal(shared.screen_ids.add, control.last_call('openForm').arguments[1].id)
  end)

  it('opens the note detail when a note is selected', function()
    open_list({ { id = 5, title = 'Buy bread' } })

    select_item('note.5')

    local call = control.last_call('pushMenu')
    assert.equal(shared.screen_ids.detail, call.arguments[1].id)
    assert.equal('Buy bread', call.arguments[1].title)
  end)

  it('updates the list with the notes the detail hands back', function()
    open_list({ { id = 5, title = 'Buy bread' } })
    select_item('note.5')
    control.confirm_answer = true
    control.select(shared.screen_ids.detail, item_ids.delete)
    world.run_threads()

    helpers.reply_to_last_request(world, shared, { deleted = true, notes = {} })
    world.run_threads()

    local panel = control.last_call('updatePanel').arguments[1]
    assert.same({ item_ids.prompt_toggle, item_ids.add }, helpers.item_ids_of(panel))
  end)

  it('ignores a selection it does not know', function()
    open_list({ { id = 5, title = 'Buy bread' } })
    local calls_before = #control.calls

    select_item('note.404')
    select_item('whatever')

    assert.equal(calls_before, #control.calls)
  end)

  it('opens again on page one after the player came back from another page', function()
    open_list(helpers.make_notes(11))
    select_item(item_ids.next_page)

    local panel = open_list(helpers.make_notes(11))

    assert.equal('Page 1 of 2, 11 notes', panel.subtitle)
  end)

  it('notifies once and opens nothing when the server does not answer', function()
    control.select_radial(shared.screen_ids.main)
    world.run_threads()
    world.advance_clock(shared.limits.reply_timeout_ms)

    local notifications = control.calls_named('notify')
    assert.equal(1, #notifications)
    assert.same({
      version = OmkUi.ContractVersion.V1,
      tone = OmkUi.NotificationTone.Error,
      title = 'Server did not answer',
    }, notifications[1].arguments[1])
    assert.equal(0, #control.calls_named('openMenu'))
  end)

  describe('remember and reopen', function()
    it('reopens the list with the same panel and the handlers of the first opening', function()
      open_list(helpers.make_notes(2))
      local first = control.last_call('openMenu')

      world.environment.NotesExample.notes_list.reopen()

      local second = control.last_call('openMenu')
      assert.same(first.arguments[1], second.arguments[1])
      assert.is_function(second.arguments[2].onSelect)
      assert.is_function(second.arguments[2].onChange)
    end)

    it('remembers the notes without calling the kit', function()
      open_list(helpers.make_notes(2))
      control.clear_calls()
      local notes_list = world.environment.NotesExample.notes_list

      notes_list.remember(helpers.make_notes(5))

      assert.equal(0, #control.calls)
      notes_list.reopen()
      assert.equal(2 + 5, #control.last_call('openMenu').arguments[1].items)
    end)

    it('falls back to the last page when the remembered notes no longer reach the page', function()
      open_list(helpers.make_notes(11))
      select_item(item_ids.next_page)

      world.environment.NotesExample.notes_list.refresh(helpers.make_notes(10))

      assert.equal('Page 1 of 1, 10 notes', control.last_call('updatePanel').arguments[1].subtitle)
    end)
  end)

  it('shows the prompt when the player switches it on', function()
    open_list({})

    control.change(list_id, item_ids.prompt_toggle, true)
    world.run_threads()

    assert.equal(shared.screen_ids.prompt, control.last_call('showPrompt').arguments[1].id)
  end)

  it('hides the prompt when the player switches it off', function()
    open_list({})
    control.change(list_id, item_ids.prompt_toggle, true)
    control.change(list_id, item_ids.prompt_toggle, false)
    world.run_threads()

    assert.equal(shared.screen_ids.prompt, control.last_call('hidePrompt').arguments[1])
  end)

  it('ignores the change of another item', function()
    open_list({})

    control.change(list_id, 'other', true)
    world.run_threads()

    assert.equal(0, #control.calls_named('showPrompt'))
  end)

  it('ignores a change that is not a flag', function()
    open_list({})

    control.change(list_id, item_ids.prompt_toggle, 'yes')
    world.run_threads()

    assert.equal(0, #control.calls_named('showPrompt'))
  end)

  it('shows the toggle on when the prompt is already shown', function()
    open_list({})
    control.change(list_id, item_ids.prompt_toggle, true)
    world.run_threads()

    local panel = open_list({})

    assert.is_true(helpers.find_item(panel, item_ids.prompt_toggle).value)
  end)
end)
