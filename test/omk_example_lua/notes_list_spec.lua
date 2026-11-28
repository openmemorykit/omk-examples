local helpers = require('test.omk_example_lua.helpers')

describe('notes_list', function()
  local world, control, shared, OmkUi, item_ids, list_id

  before_each(function()
    local notes_example
    world, control, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
    OmkUi = world.environment.OmkUi
    item_ids = shared.item_ids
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
    assert.same({ item_ids.show_prompt, item_ids.add_note, 'note.5', 'note.6' }, helpers.item_ids_of(panel))
    assert.equal(OmkUi.ItemKind.Toggle, helpers.find_item(panel, item_ids.show_prompt).kind)
    assert.is_false(helpers.find_item(panel, item_ids.show_prompt).value)
    local add = helpers.find_item(panel, item_ids.add_note)
    assert.same({ OmkUi.ItemKind.Action, OmkUi.ActionVariant.Primary, OmkUi.IconName.Plus }, { add.kind, add.variant, add.icon })
    local link = helpers.find_item(panel, 'note.5')
    assert.same({ OmkUi.ItemKind.Link, 'Buy bread', '#5' }, { link.kind, link.label, link.value })
  end)

  it('shows the counters in the subtitle', function()
    local panel = open_list(helpers.make_notes(3))

    assert.equal('Page 1 of 1, 3 notes', panel.subtitle)
  end)

  it('with no note still shows one page and no paging link', function()
    local panel = open_list({})

    assert.same({ item_ids.show_prompt, item_ids.add_note }, helpers.item_ids_of(panel))
    assert.equal('Page 1 of 1, 0 notes', panel.subtitle)
  end)

  it('shows ten notes and a next link when there are eleven: two pages', function()
    local panel = open_list(helpers.make_notes(11))

    local ids = helpers.item_ids_of(panel)
    assert.equal(2 + 10 + 1, #ids)
    assert.equal(item_ids.next_page, ids[#ids])
    assert.equal('2/2', helpers.find_item(panel, item_ids.next_page).value)
    assert.equal('Page 1 of 2, 11 notes', panel.subtitle)
  end)

  it('shows the same ten notes in one page when there are exactly ten', function()
    local panel = open_list(helpers.make_notes(10))

    assert.is_nil(helpers.find_item(panel, item_ids.next_page))
    assert.equal('Page 1 of 1, 10 notes', panel.subtitle)
  end)

  it('goes to the second page with updatePanel, with a previous link and the last note', function()
    open_list(helpers.make_notes(11))

    select_item(item_ids.next_page)

    local panel = control.last_call('updatePanel').arguments[1]
    assert.equal(list_id, panel.id)
    assert.same({ item_ids.show_prompt, item_ids.add_note, item_ids.previous_page, 'note.11' }, helpers.item_ids_of(panel))
    assert.equal('1/2', helpers.find_item(panel, item_ids.previous_page).value)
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

    select_item(item_ids.add_note)

    assert.equal(shared.screen_ids.add_form, control.last_call('openForm').arguments[1].id)
  end)

  it('opens the note detail when a note is selected', function()
    open_list({ { id = 5, title = 'Buy bread' } })

    select_item('note.5')

    local call = control.last_call('pushMenu')
    assert.equal(shared.screen_ids.detail, call.arguments[1].id)
    assert.equal('Buy bread', call.arguments[1].title)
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

  it('opens an empty list with a notification when the server does not answer', function()
    control.select_radial(shared.screen_ids.radial_entry)
    world.run_threads()
    world.advance_clock(shared.limits.reply_timeout_ms)

    assert.equal(1, #control.calls_named('notify'))
    assert.equal('Page 1 of 1, 0 notes', control.last_call('openMenu').arguments[1].subtitle)
  end)

  it('shows the prompt when the player switches it on', function()
    open_list({})

    control.change(list_id, item_ids.show_prompt, true)
    world.run_threads()

    assert.equal(shared.screen_ids.prompt, control.last_call('showPrompt').arguments[1].id)
  end)

  it('hides the prompt when the player switches it off', function()
    open_list({})
    control.change(list_id, item_ids.show_prompt, true)
    control.change(list_id, item_ids.show_prompt, false)
    world.run_threads()

    assert.equal(shared.screen_ids.prompt, control.last_call('hidePrompt').arguments[1])
  end)

  it('ignores the change of another item', function()
    open_list({})

    control.change(list_id, 'other', true)
    world.run_threads()

    assert.equal(0, #control.calls_named('showPrompt'))
  end)

  it('shows the toggle on when the prompt is already shown', function()
    open_list({})
    control.change(list_id, item_ids.show_prompt, true)
    world.run_threads()

    local panel = open_list({})

    assert.is_true(helpers.find_item(panel, item_ids.show_prompt).value)
  end)
end)
