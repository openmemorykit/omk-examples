local dkjson = require('dkjson')
local fake_omk_ui = require('test.support.fake_omk_ui')
local fivem_fake = require('test.support.fivem_fake')

local fixture_path = 'node_modules/@openmemorykit/ui/fixtures/vocabularies.json'

local function read_fixture()
  local handle = io.open(fixture_path, 'r')
  assert(handle, 'missing ' .. fixture_path .. ': run npm ci first, the kit ships its fixtures')
  local content = handle:read('a')
  handle:close()
  return assert(dkjson.decode(content))
end

describe('the fake OmkUi', function()
  it('has exactly the vocabularies of the kit fixture, values included', function()
    local fixture = read_fixture()

    assert.same(fixture, fake_omk_ui.vocabularies)
  end)

  describe('forgets handlers like the real SDK', function()
    local world, OmkUi, control

    before_each(function()
      world = fivem_fake.new_world()
      OmkUi, control = fake_omk_ui.new(world)
    end)

    it('runs the handler of a prompt at each completion until hidePrompt', function()
      local completions = 0
      OmkUi.showPrompt({ version = OmkUi.ContractVersion.V1, id = 'notes.prompt', label = 'Hold', mode = OmkUi.PromptMode.Hold }, function()
        completions = completions + 1
      end)

      control.complete_prompt('notes.prompt')
      control.complete_prompt('notes.prompt')
      world.run_threads()

      assert.equal(2, completions)
      OmkUi.hidePrompt('notes.prompt')
      assert.has_error(function() control.complete_prompt('notes.prompt') end)
    end)

    it('drops the handlers of a panel the kit closed', function()
      OmkUi.openMenu({
        version = OmkUi.ContractVersion.V1,
        kind = OmkUi.PanelKind.Menu,
        id = 'notes.list',
        title = 'Notes',
        items = { { kind = OmkUi.ItemKind.Action, id = 'add', label = 'Add' } },
      }, { onSelect = function() end, onClose = function() end })

      control.close('notes.list', OmkUi.CloseReason.Back)
      world.run_threads()

      assert.has_error(function() control.select('notes.list', 'add') end)
    end)
  end)

  describe('refuses what the kit would refuse', function()
    local OmkUi, V

    before_each(function()
      local world = fivem_fake.new_world()
      OmkUi = fake_omk_ui.new(world)
      V = OmkUi
    end)

    local function menu(overrides)
      local panel = {
        version = V.ContractVersion.V1,
        kind = V.PanelKind.Menu,
        id = 'notes.list',
        title = 'Notes',
        items = { { kind = V.ItemKind.Action, id = 'add', label = 'Add' } },
      }
      for key, value in pairs(overrides or {}) do panel[key] = value end
      return panel
    end

    local function form(overrides)
      local panel = menu({
        kind = V.PanelKind.Form,
        submitLabel = 'Save',
        items = {
          { kind = V.ItemKind.Text, id = 'title', label = 'Title', value = '', maxLength = 40 },
        },
      })
      for key, value in pairs(overrides or {}) do panel[key] = value end
      return panel
    end

    local function item_with(fields)
      local item = { kind = V.ItemKind.Action, id = 'add', label = 'Add' }
      for key, value in pairs(fields) do item[key] = value end
      return item
    end

    it('accepts a valid menu, form, notification, prompt, radial entry and confirmation', function()
      assert.has_no.errors(function()
        OmkUi.openMenu(menu(), {})
        OmkUi.openForm(form(), { onSubmit = function() end })
        OmkUi.pushMenu(menu({ id = 'notes.detail' }), 'notes.list', {})
        OmkUi.updatePanel(menu())
        OmkUi.notify({ version = V.ContractVersion.V1, tone = V.NotificationTone.Info, title = 'Hello' })
        OmkUi.showPrompt({ version = V.ContractVersion.V1, id = 'notes.prompt', label = 'Hold', mode = V.PromptMode.Hold }, function() end)
        OmkUi.addRadialEntry({
          version = V.ContractVersion.V1,
          id = 'notes.main',
          label = 'Notes',
          description = 'Your notes',
          icon = V.IconName.List,
        }, function() end)
        OmkUi.closePanel('notes.detail')
        OmkUi.hidePrompt('notes.prompt')
        OmkUi.removeRadialEntry('notes.main')
      end)
    end)

    for _, bad_id in ipairs({ 'Notes.List', 'notes/list', '.notes', '', 'notes list', 'constructor', string.rep('a', 65) }) do
      it('refuses the panel identifier ' .. bad_id:sub(1, 20), function()
        assert.has_error(function() OmkUi.openMenu(menu({ id = bad_id }), {}) end)
      end)
    end

    it('refuses a bad identifier in an item, a parent, a closePanel, a prompt, a radial entry', function()
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({ id = 'Add/Item' }) } }), {}) end)
      assert.has_error(function() OmkUi.pushMenu(menu(), 'Parent', {}) end)
      assert.has_error(function() OmkUi.closePanel('Notes.Detail') end)
      assert.has_error(function() OmkUi.hidePrompt('Prompt') end)
      assert.has_error(function() OmkUi.removeRadialEntry('Entry') end)
    end)

    it('refuses a duplicate item identifier', function()
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({}), item_with({}) } }), {}) end)
    end)

    it('refuses a label of more than 64 UTF-16 units, counting an emoji as two', function()
      assert.has_no.errors(function() OmkUi.openMenu(menu({ title = string.rep('😀', 32) }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ title = string.rep('😀', 33) }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ title = string.rep('a', 65) }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({ label = string.rep('a', 65) }) } }), {}) end)
    end)

    it('refuses a text of more than 240 units and a value of more than 48', function()
      assert.has_error(function() OmkUi.openMenu(menu({ emptyText = string.rep('a', 241) }), {}) end)
      assert.has_error(function()
        OmkUi.confirm({ version = V.ContractVersion.V1, id = 'c', title = 'T', text = string.rep('a', 241), confirmLabel = 'Ok' })
      end)
      local link = { kind = V.ItemKind.Link, id = 'note.1', label = 'Note', value = string.rep('a', 49) }
      assert.has_error(function() OmkUi.openMenu(menu({ items = { link } }), {}) end)
    end)

    it('refuses a kind, tone, icon, variant or mode that is not in the vocabulary', function()
      assert.has_error(function() OmkUi.openMenu(menu({ kind = 'carousel' }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({ kind = 'slider' }) } }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({ icon = 'rocket' }) } }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({ variant = 'huge' }) } }), {}) end)
      assert.has_error(function() OmkUi.notify({ version = V.ContractVersion.V1, tone = 'loud', title = 'x' }) end)
      assert.has_error(function()
        OmkUi.showPrompt({ version = V.ContractVersion.V1, id = 'p', label = 'x', mode = 'tap' }, function() end)
      end)
    end)

    it('refuses a form passed to openMenu and a menu passed to openForm', function()
      assert.has_error(function() OmkUi.openMenu(form(), {}) end)
      assert.has_error(function() OmkUi.openForm(menu(), {}) end)
    end)

    it('refuses a panel without its required fields', function()
      assert.has_error(function() OmkUi.openMenu(menu({ title = false }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ id = false }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ items = false }), {}) end)
      assert.has_error(function() OmkUi.openForm(form({ submitLabel = false }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu({ items = { item_with({ label = false }) } }), {}) end)
      assert.has_error(function()
        OmkUi.addRadialEntry({ version = V.ContractVersion.V1, id = 'e', label = 'E', icon = V.IconName.List }, function() end)
      end)
    end)

    it('refuses an unsupported version', function()
      assert.has_error(function() OmkUi.openMenu(menu({ version = 2 }), {}) end)
      assert.has_error(function() OmkUi.notify({ tone = V.NotificationTone.Info, title = 'x' }) end)
    end)

    it('refuses a function inside a payload, and a handler that is not a function', function()
      assert.has_error(function() OmkUi.openMenu(menu({ title = function() end }), {}) end)
      assert.has_error(function() OmkUi.openMenu(menu(), { onSelect = 'not a function' }) end)
      assert.has_error(function() OmkUi.showPrompt({ version = V.ContractVersion.V1, id = 'p', label = 'x', mode = V.PromptMode.Hold }, nil) end)
    end)

    it('refuses a text field longer than its own maxLength, or with a rule of the wrong kind', function()
      local too_long = { kind = V.ItemKind.Text, id = 'title', label = 'Title', value = 'abcd', maxLength = 3 }
      assert.has_error(function() OmkUi.openForm(form({ items = { too_long } }), {}) end)
      local bad_rule = { kind = V.ItemKind.Text, id = 'title', label = 'Title', value = '', maxLength = 3, rules = { { kind = 'mandatory' } } }
      assert.has_error(function() OmkUi.openForm(form({ items = { bad_rule } }), {}) end)
      local bad_min = { kind = V.ItemKind.Text, id = 'title', label = 'Title', value = '', maxLength = 3, rules = { { kind = V.RuleKind.MinLength } } }
      assert.has_error(function() OmkUi.openForm(form({ items = { bad_min } }), {}) end)
    end)
  end)
end)
