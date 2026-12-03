--!nonstrict
-- Settings whose values the system can list (meta `choices_from`: fonts, input devices, GPU paths…): the list comes
-- from helper `list-choices` once per panel open. A short list is a select (with Custom…), a long one a text box
-- with a **Choose…** button (route `sourcePicker`, pages/sourcepicker.luau). With no list (loading, failed, empty)
-- the setting stays a plain text box, so typing always works.
local M = {}

local SMALL = 40  -- up to this many items a select is enough
local TITLES = {
  fonts = "Choose a font", ["input-devices"] = "Choose an input device", ["keyboard-models"] = "Choose a keyboard model",
  ["drm-paths"] = "Choose a GPU device", ["pci-addresses"] = "Choose a GPU", ["icc-profiles"] = "Choose an ICC profile",
  ["mime-types"] = "Choose a MIME type", ["xdg-tags"] = "Choose an XDG tag of an open window",
  ["output-patterns"] = "Choose a connected output",
}
M.TITLES = TITLES

-- { loading } | { error } | { items = { { value, label, detail } } }; asked once, forgotten by ctx.clearPickerBusy().
function M.state(ctx, source)
  local view = ctx.view
  view.sources = view.sources or {}
  local state = view.sources[source]
  if state == nil then
    state = { loading = true }
    view.sources[source] = state
    ctx.helper.call("list-choices", { source = source }, function(err, data)
      if view.sources == nil or view.sources[source] ~= state then return end  -- the panel was reopened meanwhile
      if err then
        view.sources[source] = { error = err.error or "The list is not available." }
      else
        view.sources[source] = { items = type(data.items) == "table" and data.items or {} }
      end
      ctx.render()
    end)
  end
  return state
end

local function hasItems(state) return state.items ~= nil and #state.items > 0 end

-- "Noto Sans" + the size of what the field has now ("Fira Sans 11") → "Noto Sans 11" (10 when it has none)
local function withSize(source, picked, current)
  if source ~= "fonts" then return picked end
  local size = type(current) == "string" and string.match(current, "%s(%d+%.?%d*)%s*$") or "10"
  return picked .. " " .. size
end

function M.open(ctx, source, title, onChosen)
  ctx.view.sourcePick, ctx.view.sourceQuery = { source = source, title = title, onChosen = onChosen }, ""
  ctx.go({ name = "sourcePicker" })
end

-- The **Choose…** button; nil while there is nothing to choose from.
function M.chooseButton(ctx, key, source, onChosen)
  if not hasItems(M.state(ctx, source)) then return nil end
  return ui.button({ key = key .. ":choose", text = "Choose…", glyph = "list-search", controlSize = "sm",
    variant = "outline", tooltip = TITLES[source], onClick = function()
      M.open(ctx, source, TITLES[source], onChosen)
    end })
end

local function quote(text)
  if not string.find(text, "'", 1, true) then return "'" .. text .. "'" end  -- a literal string keeps regex backslashes
  return '"' .. string.gsub(string.gsub(text, "\\", "\\\\"), '"', '\\"') .. '"'
end

-- A picked pattern added to a regex-or-array box: the first one is the text, later ones make it an array.
function M.addPattern(current, picked)
  local text = noctalia.string.trim(current or "")
  if text == "" then return picked end
  if string.sub(text, 1, 1) == "[" and string.sub(text, -1) == "]" then
    local inner = noctalia.string.trim(string.sub(text, 2, -2))
    return "[" .. (inner ~= "" and (inner .. ", ") or "") .. quote(picked) .. "]"
  end
  return "[" .. quote(text) .. ", " .. quote(picked) .. "]"
end

-- The Choose… button of a pattern box (meta `picker = "pattern"`): adds the picked pattern to the box.
function M.patternButton(ctx, spec)
  return M.chooseButton(ctx, spec.key, spec.field.choices_from, function(picked)
    spec.onSet(M.addPattern(spec.set and spec.value or nil, picked))
    ctx.bump(spec.key)
  end)
end

-- Controls of a text/combo field with `choices_from`; `choiceControl`/`textControl` are fields.luau's.
function M.control(ctx, spec, effective, choiceControl, textControl)
  local field, key = spec.field, spec.key
  local source = field.choices_from
  local state = M.state(ctx, source)
  local text = spec.set and spec.value or nil
  if not hasItems(state) then return textControl(ctx, spec, text, field.placeholder or "") end
  if #state.items <= SMALL and #(field.choices or {}) <= SMALL and source ~= "fonts" then
    local values, labels = {}, {}
    for index, choice in ipairs(field.choices or {}) do  -- the field's own first (none, edid)
      values[index] = choice
      labels[index] = field.choice_labels and field.choice_labels[index] or choice
    end
    for _, item in ipairs(state.items) do
      table.insert(values, item.value)
      table.insert(labels, item.label)
    end
    local derived, copy = {}, {}
    for name, value in pairs(field) do derived[name] = value end
    derived.choices, derived.choice_labels = values, labels
    for name, value in pairs(spec) do copy[name] = value end
    copy.field = derived
    return choiceControl(ctx, copy, effective)
  end
  local controls = textControl(ctx, spec, text, field.placeholder or "")
  table.insert(controls, M.chooseButton(ctx, key, source, function(picked)
    spec.onSet(withSize(source, picked, effective))
    ctx.bump(key)
  end))
  return controls
end

-- Rows of the page the Choose… button opens.
function M.items(ctx)
  local pick = ctx.view.sourcePick
  local state = pick and M.state(ctx, pick.source) or { items = {} }
  return pick, state
end

return M
