-- Recording stand-in for the OmkUi SDK table (lib/client.lua of omk_ui).
-- Same functions and vocabularies as the real SDK; the vocabulary values are
-- copied from the kit fixture vocabularies.json (fake_omk_ui_spec.lua compares
-- them to the fixture). Every call is checked like the kit would check it, as
-- far as contract_check.lua goes, and an invalid call raises an error.
-- Gaps with the real SDK that are kept on purpose: an invalid call raises here
-- (the real SDK prints the kit's refusal and returns it), confirm answers at
-- once with control.confirm_answer, and closePanel drops the handlers at once
-- (the real SDK waits for the kit's PanelClosed).
local contract_check = require('test.support.contract_check')

local fake_omk_ui = {}

local vocabularies = {
  ActionVariant = {
    Danger = 'danger',
    Primary = 'primary',
    Secondary = 'secondary',
  },
  BadgeTone = {
    Error = 'error',
    Info = 'info',
    Neutral = 'neutral',
    Success = 'success',
    Warning = 'warning',
  },
  CallStatus = {
    Done = 'done',
    Refused = 'refused',
  },
  CloseReason = {
    Back = 'back',
    CloseAll = 'closeAll',
    ClosedByOwner = 'closedByOwner',
    Discarded = 'discarded',
    KitStopped = 'kitStopped',
    RadialSelection = 'radialSelection',
  },
  ContractErrorCode = {
    AlreadyOpen = 'alreadyOpen',
    BadIdentifier = 'badIdentifier',
    DuplicateId = 'duplicateId',
    FunctionNotAllowed = 'functionNotAllowed',
    Missing = 'missing',
    NotOwner = 'notOwner',
    Occupied = 'occupied',
    OpenBlocked = 'openBlocked',
    OutOfRange = 'outOfRange',
    QuotaExceeded = 'quotaExceeded',
    RadialFull = 'radialFull',
    RateLimited = 'rateLimited',
    SparseList = 'sparseList',
    StackFull = 'stackFull',
    TooLarge = 'tooLarge',
    TooLong = 'tooLong',
    TooMany = 'tooMany',
    UnknownPanel = 'unknownPanel',
    UnknownValue = 'unknownValue',
    UnsupportedVersion = 'unsupportedVersion',
    WrongType = 'wrongType',
  },
  ContractVersion = {
    V1 = 1,
  },
  FormOutcome = {
    Accepted = 'accepted',
    Rejected = 'rejected',
  },
  IconName = {
    Check = 'check',
    Close = 'close',
    Info = 'info',
    List = 'list',
    Plus = 'plus',
    Power = 'power',
    Settings = 'settings',
    Shield = 'shield',
    Trash = 'trash',
    User = 'user',
    Users = 'users',
    Warning = 'warning',
  },
  ItemKind = {
    Action = 'action',
    Cycle = 'cycle',
    Info = 'info',
    Link = 'link',
    Section = 'section',
    Text = 'text',
    Toggle = 'toggle',
  },
  NotificationTone = {
    Error = 'error',
    Info = 'info',
    Success = 'success',
    Warning = 'warning',
  },
  OpenBlocker = {
    Cooldown = 'cooldown',
    NoRadialEntry = 'noRadialEntry',
    OtherNuiFocus = 'otherNuiFocus',
    PauseMenu = 'pauseMenu',
    Reserved = 'reserved',
    ScreenFaded = 'screenFaded',
    VehicleMoving = 'vehicleMoving',
  },
  PanelKind = {
    Form = 'form',
    Menu = 'menu',
  },
  PromptMode = {
    Hold = 'hold',
    Press = 'press',
  },
  ReplyKind = {
    ConfirmAnswered = 'confirmAnswered',
    FormSubmitted = 'formSubmitted',
    ItemSelected = 'itemSelected',
    PanelClosed = 'panelClosed',
    PromptCompleted = 'promptCompleted',
    RadialSelected = 'radialSelected',
    ValueChanged = 'valueChanged',
  },
  RuleKind = {
    Format = 'format',
    MinLength = 'minLength',
    Required = 'required',
  },
  SdkWarningKind = {
    CallRefused = 'callRefused',
    InvalidCallResult = 'invalidCallResult',
    InvalidReply = 'invalidReply',
    SubmitFailed = 'submitFailed',
    UnknownTarget = 'unknownTarget',
  },
  TextFormat = {
    Digits = 'digits',
    Hex = 'hex',
    PlayerIdentifier = 'playerIdentifier',
    Slug = 'slug',
  },
}

fake_omk_ui.vocabularies = vocabularies

local function copy_table(source_table)
  local copy = {}
  for key, value in pairs(source_table) do copy[key] = value end
  return copy
end

local function missing_handler_message(kind, identifier, handler_name)
  return string.format('no %s "%s" registered with a %s handler', kind, identifier, handler_name)
end

-- world: the fake FiveM world (test/support/fivem_fake.lua). Returns the OmkUi
-- table to install as a global and a control table to read calls and to
-- simulate what the kit sends back. Every simulated reply runs in its own
-- thread, like the real SDK, so nothing happens before world.run_threads().
function fake_omk_ui.new(world)
  local OmkUi = {}
  for name, values in pairs(vocabularies) do OmkUi[name] = copy_table(values) end

  local check = contract_check.new(vocabularies)

  local control = {
    calls = {},
    confirm_answer = false,
    version_answer = { kit = '0.4.0', contract = { 1 } },
    result_by_call_name = {},
    handlers_by_panel_id = {},
    select_handler_by_radial_id = {},
    complete_handler_by_prompt_id = {},
  }

  local function record(name, ...)
    control.calls[#control.calls + 1] = { name = name, arguments = table.pack(...) }
    return control.result_by_call_name[name] or { status = OmkUi.CallStatus.Done }
  end

  function OmkUi.version() return control.version_answer end

  local panel_handler_names = { 'onSelect', 'onChange', 'onSubmit', 'onClose' }

  local function check_panel_call(call_name, panel, expected_kind, handlers)
    check.panel(call_name .. ' panel', panel, expected_kind)
    check.handlers(call_name .. ' handlers', handlers, panel_handler_names)
  end

  function OmkUi.openMenu(panel, handlers)
    check_panel_call('openMenu', panel, vocabularies.PanelKind.Menu, handlers)
    control.handlers_by_panel_id[panel.id] = handlers
    return record('openMenu', panel, handlers)
  end

  function OmkUi.pushMenu(panel, parent_id, handlers)
    check_panel_call('pushMenu', panel, vocabularies.PanelKind.Menu, handlers)
    check.identifier('pushMenu parentId', parent_id)
    control.handlers_by_panel_id[panel.id] = handlers
    return record('pushMenu', panel, parent_id, handlers)
  end

  function OmkUi.openForm(panel, handlers)
    check_panel_call('openForm', panel, vocabularies.PanelKind.Form, handlers)
    control.handlers_by_panel_id[panel.id] = handlers
    return record('openForm', panel, handlers)
  end

  function OmkUi.updatePanel(panel)
    check.panel('updatePanel panel', panel)
    return record('updatePanel', panel)
  end

  function OmkUi.closePanel(panel_id)
    check.identifier('closePanel panelId', panel_id)
    control.handlers_by_panel_id[panel_id] = nil
    return record('closePanel', panel_id)
  end

  function OmkUi.confirm(request)
    if not coroutine.isyieldable() then
      error('OmkUi.confirm must run inside a thread (CreateThread)')
    end
    check.confirm('confirm request', request)
    record('confirm', request)
    return control.confirm_answer
  end

  function OmkUi.notify(notification)
    check.notification('notify notification', notification)
    return record('notify', notification)
  end

  function OmkUi.addRadialEntry(entry, on_select)
    check.radial_entry('addRadialEntry entry', entry)
    check.callback('addRadialEntry onSelect', on_select)
    control.select_handler_by_radial_id[entry.id] = on_select
    return record('addRadialEntry', entry, on_select)
  end

  function OmkUi.removeRadialEntry(entry_id)
    check.identifier('removeRadialEntry entryId', entry_id)
    control.select_handler_by_radial_id[entry_id] = nil
    return record('removeRadialEntry', entry_id)
  end

  function OmkUi.showPrompt(prompt, on_complete)
    check.prompt('showPrompt prompt', prompt)
    check.callback('showPrompt onComplete', on_complete)
    control.complete_handler_by_prompt_id[prompt.id] = on_complete
    return record('showPrompt', prompt, on_complete)
  end

  function OmkUi.hidePrompt(prompt_id)
    check.identifier('hidePrompt promptId', prompt_id)
    control.complete_handler_by_prompt_id[prompt_id] = nil
    return record('hidePrompt', prompt_id)
  end

  function control.calls_named(name)
    local matching = {}
    for _, call in ipairs(control.calls) do
      if call.name == name then matching[#matching + 1] = call end
    end
    return matching
  end

  function control.last_call(name)
    local matching = control.calls_named(name)
    return matching[#matching]
  end

  function control.clear_calls() control.calls = {} end

  local function panel_handler(panel_id, handler_name)
    local handlers = control.handlers_by_panel_id[panel_id]
    local handler = handlers and handlers[handler_name]
    if not handler then error(missing_handler_message('panel', panel_id, handler_name), 3) end
    return handler
  end

  function control.select(panel_id, item_id)
    local handler = panel_handler(panel_id, 'onSelect')
    world.CreateThread(function() handler(item_id) end)
  end

  function control.change(panel_id, item_id, value)
    local handler = panel_handler(panel_id, 'onChange')
    world.CreateThread(function() handler(item_id, value) end)
  end

  function control.close(panel_id, reason)
    local handler = panel_handler(panel_id, 'onClose')
    control.handlers_by_panel_id[panel_id] = nil
    world.CreateThread(function() handler(reason) end)
  end

  -- The returned table gets its `result` field once the thread has run.
  function control.submit(panel_id, values)
    local handler = panel_handler(panel_id, 'onSubmit')
    local outcome = {}
    world.CreateThread(function() outcome.result = handler(values) end)
    return outcome
  end

  function control.select_radial(entry_id, child_id)
    local handler = control.select_handler_by_radial_id[entry_id]
    if not handler then error(missing_handler_message('radial entry', entry_id, 'onSelect'), 2) end
    world.CreateThread(function() handler(child_id) end)
  end

  function control.complete_prompt(prompt_id)
    local handler = control.complete_handler_by_prompt_id[prompt_id]
    if not handler then error(missing_handler_message('prompt', prompt_id, 'onComplete'), 2) end
    control.complete_handler_by_prompt_id[prompt_id] = nil
    world.CreateThread(function() handler() end)
  end

  return OmkUi, control
end

return fake_omk_ui
