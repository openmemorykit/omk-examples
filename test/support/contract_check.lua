-- What the kit would refuse in a payload, as far as it is cheap to check here:
-- identifiers, lengths in UTF-16 units, members of the vocabularies, required
-- fields, the contract version, and no function inside a payload. The Lua SDK
-- does not validate calls (the kit does, at the export), so this is what stops
-- a screen from sending a panel the kit would turn down.
local contract_check = {}

local identifier_pattern = '^[a-z0-9][a-z0-9_.:%-]*$'
local reserved_names = { constructor = true, prototype = true, __proto__ = true }

contract_check.limits = {
  identifier_length = 64,
  label_length = 64,
  text_length = 240,
  value_length = 48,
  field_length_min = 1,
  field_length_max = 500,
  duration_min_ms = 2000,
  duration_max_ms = 15000,
  hold_min_ms = 500,
  hold_max_ms = 5000,
}

local limits = contract_check.limits

local function refuse(path, why)
  error(string.format('the kit would refuse %s: %s', path, why), 0)
end

local function utf16_length(text)
  local units = 0
  for _, code_point in utf8.codes(text) do
    units = units + (code_point >= 0x10000 and 2 or 1)
  end
  return units
end

local function is_list(candidate)
  if type(candidate) ~= 'table' then return false end
  for key in pairs(candidate) do
    if math.type(key) ~= 'integer' then return false end
  end
  return true
end

-- vocabularies: the OmkUi vocabularies (name -> { Member = value }).
function contract_check.new(vocabularies)
  local check = {}

  local function required(path, value)
    if value == nil then refuse(path, 'missing') end
    return value
  end

  local function bounded_text(path, value, maximum)
    if type(value) ~= 'string' then refuse(path, 'not a string') end
    local length = utf8.len(value) and utf16_length(value) or refuse(path, 'not valid UTF-8')
    if length > maximum then refuse(path, string.format('%d characters, at most %d', length, maximum)) end
  end

  local function integer_between(path, value, minimum, maximum)
    if math.type(value) ~= 'integer' then refuse(path, 'not an integer') end
    if value < minimum or value > maximum then refuse(path, string.format('%d outside %d to %d', value, minimum, maximum)) end
  end

  function check.identifier(path, value)
    if type(value) ~= 'string' or #value > limits.identifier_length or not value:match(identifier_pattern) or reserved_names[value] then
      refuse(path, 'not an identifier of the kit: ' .. tostring(value))
    end
  end

  local function member(path, vocabulary_name, value)
    for _, allowed in pairs(vocabularies[vocabulary_name]) do
      if allowed == value then return end
    end
    refuse(path, string.format('%s is not a member of %s', tostring(value), vocabulary_name))
  end

  local function label(path, value) bounded_text(path, required(path, value), limits.label_length) end
  local function text(path, value) bounded_text(path, required(path, value), limits.text_length) end

  local function optional(path, value, check_value)
    if value ~= nil then check_value(path, value) end
  end

  local function boolean(path, value)
    if type(value) ~= 'boolean' then refuse(path, 'not a boolean') end
  end

  local function version(path, value)
    if value ~= vocabularies.ContractVersion.V1 then refuse(path, 'unsupported version') end
  end

  function check.no_function(path, value)
    if type(value) == 'function' then refuse(path, 'a function cannot cross the boundary') end
    if type(value) ~= 'table' then return end
    for key, inner in pairs(value) do check.no_function(path .. '.' .. tostring(key), inner) end
  end

  local function confirm_content(path, content)
    label(path .. '.title', content.title)
    text(path .. '.text', content.text)
    label(path .. '.confirmLabel', content.confirmLabel)
    optional(path .. '.cancelLabel', content.cancelLabel, label)
    optional(path .. '.danger', content.danger, boolean)
  end

  local function rule(path, candidate)
    member(path .. '.kind', 'RuleKind', candidate.kind)
    if candidate.kind == vocabularies.RuleKind.MinLength then
      integer_between(path .. '.min', candidate.min, limits.field_length_min, limits.field_length_max)
    elseif candidate.kind == vocabularies.RuleKind.Format then
      member(path .. '.format', 'TextFormat', candidate.format)
    end
    optional(path .. '.message', candidate.message, text)
  end

  local function text_field(path, item)
    integer_between(path .. '.maxLength', item.maxLength, limits.field_length_min, limits.field_length_max)
    bounded_text(path .. '.value', item.value, limits.field_length_max)
    if utf16_length(item.value) > item.maxLength then refuse(path .. '.value', 'longer than maxLength') end
    optional(path .. '.placeholder', item.placeholder, label)
    for position, each in ipairs(item.rules or {}) do rule(string.format('%s.rules[%d]', path, position), each) end
  end

  local function cycle_field(path, item)
    if not is_list(item.options) or #item.options == 0 then refuse(path .. '.options', 'not a list with at least one option') end
    local found = false
    for position, option in ipairs(item.options) do
      check.identifier(string.format('%s.options[%d].id', path, position), option.id)
      label(string.format('%s.options[%d].label', path, position), option.label)
      found = found or option.id == item.value
    end
    if not found then refuse(path .. '.value', 'not one of the options') end
  end

  local function item_value(path, item)
    local kinds = vocabularies.ItemKind
    if item.kind == kinds.Link then
      optional(path .. '.value', item.value, function(value_path, value) bounded_text(value_path, value, limits.value_length) end)
    elseif item.kind == kinds.Info then
      bounded_text(path .. '.value', required(path .. '.value', item.value), limits.value_length)
    elseif item.kind == kinds.Toggle then
      boolean(path .. '.value', item.value)
    elseif item.kind == kinds.Text then
      text_field(path, item)
    elseif item.kind == kinds.Cycle then
      cycle_field(path, item)
    end
  end

  local function item(path, candidate)
    if type(candidate) ~= 'table' then refuse(path, 'not a table') end
    member(path .. '.kind', 'ItemKind', candidate.kind)
    check.identifier(path .. '.id', candidate.id)
    label(path .. '.label', candidate.label)
    optional(path .. '.description', candidate.description, text)
    optional(path .. '.icon', candidate.icon, function(icon_path, value) member(icon_path, 'IconName', value) end)
    optional(path .. '.variant', candidate.variant, function(variant_path, value) member(variant_path, 'ActionVariant', value) end)
    optional(path .. '.confirm', candidate.confirm, confirm_content)
    item_value(path, candidate)
  end

  local function items_of(path, items)
    if not is_list(items) then refuse(path, 'not a list') end
    local seen = {}
    for position, each in ipairs(items) do
      item(string.format('%s[%d]', path, position), each)
      if seen[each.id] then refuse(string.format('%s[%d].id', path, position), 'duplicate ' .. each.id) end
      seen[each.id] = true
    end
  end

  -- expected_kind: a PanelKind member, or nil when either kind is fine (updatePanel).
  function check.panel(path, panel, expected_kind)
    if type(panel) ~= 'table' then refuse(path, 'not a table') end
    check.no_function(path, panel)
    version(path .. '.version', panel.version)
    member(path .. '.kind', 'PanelKind', panel.kind)
    if expected_kind and panel.kind ~= expected_kind then refuse(path .. '.kind', 'expected ' .. expected_kind) end
    check.identifier(path .. '.id', panel.id)
    label(path .. '.title', panel.title)
    optional(path .. '.subtitle', panel.subtitle, label)
    optional(path .. '.emptyText', panel.emptyText, text)
    if panel.kind == vocabularies.PanelKind.Form then label(path .. '.submitLabel', panel.submitLabel) end
    items_of(path .. '.items', panel.items)
  end

  function check.confirm(path, request)
    check.no_function(path, request)
    version(path .. '.version', request.version)
    check.identifier(path .. '.id', request.id)
    confirm_content(path, request)
  end

  function check.notification(path, notification)
    check.no_function(path, notification)
    version(path .. '.version', notification.version)
    member(path .. '.tone', 'NotificationTone', notification.tone)
    label(path .. '.title', notification.title)
    optional(path .. '.text', notification.text, text)
    optional(path .. '.key', notification.key, check.identifier)
    optional(path .. '.durationMs', notification.durationMs, function(duration_path, value)
      integer_between(duration_path, value, limits.duration_min_ms, limits.duration_max_ms)
    end)
  end

  function check.prompt(path, prompt)
    check.no_function(path, prompt)
    version(path .. '.version', prompt.version)
    check.identifier(path .. '.id', prompt.id)
    label(path .. '.label', prompt.label)
    member(path .. '.mode', 'PromptMode', prompt.mode)
    optional(path .. '.holdMs', prompt.holdMs, function(hold_path, value)
      integer_between(hold_path, value, limits.hold_min_ms, limits.hold_max_ms)
    end)
  end

  function check.radial_entry(path, entry)
    check.no_function(path, entry)
    version(path .. '.version', entry.version)
    check.identifier(path .. '.id', entry.id)
    label(path .. '.label', entry.label)
    text(path .. '.description', entry.description)
    member(path .. '.icon', 'IconName', required(path .. '.icon', entry.icon))
  end

  function check.handlers(path, handlers, names)
    if type(handlers) ~= 'table' then refuse(path, 'not a table of handlers') end
    for _, name in ipairs(names) do
      if handlers[name] ~= nil and type(handlers[name]) ~= 'function' then refuse(path .. '.' .. name, 'not a function') end
    end
  end

  function check.callback(path, callback)
    if type(callback) ~= 'function' then refuse(path, 'not a function') end
  end

  return check
end

return contract_check
