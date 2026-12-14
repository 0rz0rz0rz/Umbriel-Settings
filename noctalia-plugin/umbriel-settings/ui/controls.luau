--!nonstrict
-- Controls shared by settings rows: the slider gesture, number parsing, and the compound controls (tables,
-- display modes, Browse…, lists, opacity). One row per field: fields.luau.
local kit = require("./kit.luau")
local format = require("./format.luau")
local displays = require("../lib/displays.luau")
local files = require("../pages/files.luau")
local sourcepick = require("./sourcepick.luau")

local M = {}

local EDITOR_WIDTH = 320
local ACTIONS_WIDTH = 64  -- two small icon buttons: undo, help
local NO_COLOR = "#000000FF"  -- what color controls show for an unset color

local function parseNumber(text, integer)
  local number = format.parseNumber(text)
  if number == nil then return nil end
  if integer then
    if number ~= math.floor(number) then return nil end
  end
  return number
end

-- Sliders commit on onDragEnd, not on every onChange.
-- props: key, min, max, step, value, ...; preview(number) runs on every change; commit(number) once at the end.
-- Noctalia also calls onChange when a render moves the slider (Slider::setValue reports every new value), and it
-- calls the previous render's handler. Without a gesture, a value at the one rendered last is that echo: taking it
-- for a drag would rebuild the number box next to it while someone types there.
local function slider(ctx, props, preview, commit)
  local view, key = ctx.view, props.key
  view.sliding = view.sliding or {}
  view.sliderShown = view.sliderShown or {}
  view.sliderShown[key] = props.value
  props.key = key .. ":" .. ctx.gen(key)
  props.onChange = function(text)
    local number = tonumber(text)
    if number == nil then return end
    local gesture = view.sliding[key]
    local rendered = view.sliderShown[key]
    if not gesture and rendered ~= nil and math.abs(number - rendered) <= (props.step or 0) / 2 + 1e-9 then return end
    if not gesture then
      gesture = {}
      view.sliding[key] = gesture
    end
    gesture.value = number
    if preview then preview(number) end
    ctx.renderSoon()
  end
  props.onDragEnd = function(text)
    local gesture = view.sliding[key]
    view.sliding[key] = nil
    if not gesture then return end
    commit(tonumber(text) or gesture.value)  -- the app passes the final value along
    ctx.render()
  end
  return ui.slider(props)
end

-- The value a slider gesture is previewing, if one is running.
local function sliding(ctx, key)
  local gesture = ctx.view.sliding and ctx.view.sliding[key]
  return gesture and gesture.value
end

-- Select options for `value` among a fixed set: readable labels, and a value from the file that isn't one of
-- them shown as itself (last). Returns the options and the zero-based selected index (0 when `value` is nil).
local function choiceOptions(values, labels, value)
  local options, selected = {}, nil
  for i, item in ipairs(values) do
    options[i] = (labels and labels[i]) or item
    if item == value then selected = i - 1 end
  end
  if selected == nil and value ~= nil then
    table.insert(options, tostring(value) .. " (not a known value)")
    selected = #options - 1
  end
  return options, selected or 0
end

-- One key of a table with a fixed set of values (the floating position's anchor). Unset shows the start value.
local function keySelect(ctx, spec, sub, shown, filled)
  local field, key = spec.field, spec.key
  local choices = field.key_choices[sub]
  local options, selected = choiceOptions(choices, field.key_choice_labels and field.key_choice_labels[sub], shown)
  return ui.select({ key = key .. ":" .. sub .. ":select", options = options, selectedIndex = selected,
                     controlSize = "sm", onChange = function(text)
                       local chosen = choices[(tonumber(text) or 0) + 1]
                       if chosen == nil then return end  -- the value from the file, picked again
                       local next = filled()
                       next[sub] = chosen
                       ctx.view.invalid[spec.key] = nil
                       spec.onSet(next)
                       ctx.render()
                     end })
end

local function keyInput(ctx, spec, sub, current, defaults, filled)
  local key = spec.key
  local numeric = type(defaults[sub]) == "number"
  return ui.input({
    key = key .. ":" .. sub .. ":" .. ctx.gen(key), controlSize = "sm",
    value = (current and current[sub] ~= nil) and format.number(current[sub]) or "",
    placeholder = defaults[sub] ~= nil and format.number(defaults[sub]) or "",
    onChange = function(text)
      local next = filled()
      local trimmed = noctalia.string.trim(text)
      if trimmed == "" then
        -- an emptied box is not an error: unset stays unset, a set value falls back to the hint
        ctx.view.invalid[key] = nil
        if not current then ctx.render(); return end
        next[sub] = defaults[sub]
      elseif numeric then
        local number = format.parseNumber(trimmed)
        if number == nil then ctx.view.invalid[key] = sub .. ": enter a number"; ctx.render(); return end
        next[sub] = number
      else
        next[sub] = text
      end
      ctx.view.invalid[key] = nil
      spec.onSet(next)
      ctx.render()
    end,
  })
end

local function tableControl(ctx, spec, effective)
  local field, key = spec.field, spec.key
  local defaults = type(field.default) == "table" and field.default
    or type(field.initial) == "table" and field.initial or {}
  -- Unset tables show the starting values as hints; typing one part fills the others from them.
  local current = (spec.set and type(effective) == "table") and effective or nil
  local function filled()  -- every key: as set, else its starting value
    local next = {}
    for _, other in ipairs(field.keys) do
      if current and current[other] ~= nil then next[other] = current[other] else next[other] = defaults[other] end
    end
    return next
  end
  local controls = {}
  for index, sub in ipairs(field.keys or {}) do
    local control, grow = nil, 1
    if field.key_choices and field.key_choices[sub] then
      grow = 2  -- room for "Bottom right" beside two number boxes
      local shown = defaults[sub]
      if current and current[sub] ~= nil then shown = current[sub] end
      control = keySelect(ctx, spec, sub, shown, filled)
    else
      control = keyInput(ctx, spec, sub, current, defaults, filled)
    end
    table.insert(controls, ui.column({ key = key .. ":" .. sub, gap = 2, flexGrow = grow }, {
      kit.muted((field.key_labels and field.key_labels[index]) or sub, { fontSize = kit.FONT.tiny }),
      control,
    }))
  end
  return controls
end

-- Mode of a connected output (meta `picker = "mode"`): Resolution and Refresh rate from the modes Umbriel
-- reports. nil (a text box instead) when the entry's output isn't connected or reports no modes.
-- Umbriel picks the mode itself for these (output `mode` keywords).
local AUTO_MODES = { { "highest_refresh", "Highest refresh rate" }, { "highest_resolution", "Highest resolution" } }

local function modeControl(ctx, spec)
  local entry = spec.entry
  if not entry or entry.editor ~= "output" then return nil end
  local item = ctx.store.entryItems("output")[entry.index]
  local display = item and displays.forEntry(displays.list(ctx.connectedOutputs().outputs, {}), item.name)
  if not display then return nil end
  local resolutions = displays.modes(display.live)
  if #resolutions == 0 then return nil end
  local key, value = spec.key, spec.set and spec.value or nil
  local w, h, rate = displays.parseMode(value)
  local resOptions = { "Preferred" }
  local chosen = nil
  for i, res in ipairs(resolutions) do
    table.insert(resOptions, res.label)
    if w and res.width == w and res.height == h then chosen = i end
  end
  local auto = nil
  for _, mode in ipairs(AUTO_MODES) do
    table.insert(resOptions, mode[2] .. " (automatic)")
    if value == mode[1] then auto = #resOptions - 1 end
  end
  local resIndex = 0
  if chosen then
    resIndex = chosen
  elseif auto then
    resIndex = auto
  elseif value ~= nil then
    table.insert(resOptions, tostring(value) .. " (not reported)")
    resIndex = #resOptions - 1
  end
  local function write(res, text)
    spec.onSet(res.width .. "x" .. res.height .. (text and ("@" .. text) or ""))
    ctx.render()
  end
  local resSelect = ui.select({ key = key .. ":resolution", options = resOptions, selectedIndex = resIndex,
    flexGrow = 1, controlSize = "sm", onChange = function(text)
      local i = tonumber(text) or 0
      if i == 0 then
        if spec.onUnset then spec.onUnset(); ctx.render() end
      elseif resolutions[i] then
        write(resolutions[i], resolutions[i].rates[1].text)
      elseif AUTO_MODES[i - #resolutions] then
        spec.onSet(AUTO_MODES[i - #resolutions][1])
        ctx.render()
      end
    end })
  local res = chosen and resolutions[chosen] or nil
  local rateOptions, rateIndex, offset = {}, 0, 0
  if res then
    if rate == nil then table.insert(rateOptions, "Highest"); offset = 1 end
    local found = nil
    for i, r in ipairs(res.rates) do
      table.insert(rateOptions, r.text .. " Hz" .. (r.preferred and " (preferred)" or ""))
      if rate and math.abs(r.mhz / 1000 - rate) < 0.0005 then found = i end
    end
    if found then rateIndex = found - 1 + offset
    elseif rate then
      table.insert(rateOptions, string.format("%g Hz (not reported)", rate))
      rateIndex = #rateOptions - 1
    end
  elseif auto then
    rateOptions = { "Automatic" }
  else  -- unset: Umbriel uses the preferred mode
    local _, _, preferredRate = displays.parseMode(displays.preferredText(display.live))
    rateOptions = { preferredRate and string.format("%g Hz", preferredRate) or "Refresh rate" }
  end
  local rateSelect = ui.select({ key = key .. ":rate", options = rateOptions, selectedIndex = rateIndex,
    enabled = res ~= nil, flexGrow = 1, controlSize = "sm", onChange = function(text)
      local i = (tonumber(text) or 0) + 1 - offset
      if not res then return end
      if i == 0 then write(res, nil)
      elseif res.rates[i] then write(res, res.rates[i].text) end
    end })
  return { resSelect, rateSelect }
end

-- Output `workspaces` (meta `picker = "workspaces"`; the value is TOML text): "dynamic", a count, a list of
-- names or "global" (named workspaces only). A select for which one, then the number or the comma-separated names.
local WORKSPACE_MODES = { "Dynamic", "Fixed number", "Named workspaces", "Global (named only)" }
local function workspaceNames(text)
  local names = {}
  for part in string.gmatch(string.sub(text, 2, -2) .. ",", "([^,]*),") do
    local name = noctalia.string.trim(part)
    name = string.match(name, '^"(.*)"$') or string.match(name, "^'(.*)'$") or name
    if name ~= "" then table.insert(names, name) end
  end
  return names
end
local function quoteName(name)
  return '"' .. string.gsub(string.gsub(name, "\\", "\\\\"), '"', '\\"') .. '"'
end
local function workspacesControl(ctx, spec, effective)
  local key = spec.key
  local text = type(effective) == "string" and noctalia.string.trim(effective) or ""
  local mode = 1
  if string.match(text, "^%d+$") then mode = 2 elseif string.sub(text, 1, 1) == "[" then mode = 3
  elseif string.match(text, "^[\"']global[\"']$") then mode = 4 end
  local select = ui.select({ key = key .. ":select", options = WORKSPACE_MODES, selectedIndex = mode - 1, flexGrow = 1,
    controlSize = "sm", onChange = function(value)
      local chosen = (tonumber(value) or 0) + 1
      if chosen == mode then return end
      spec.onSet(({ '"dynamic"', "4", '["A", "B"]', '"global"' })[chosen])
      ctx.bump(key)
      ctx.render()
    end })
  if mode == 1 or mode == 4 then return { select } end
  if mode == 2 then
    return { select, ui.input({ key = key .. ":count:" .. ctx.gen(key), value = text, width = 80, controlSize = "sm",
      placeholder = "Count", onChange = function(typed)
        typed = noctalia.string.trim(typed)
        if string.match(typed, "^%d+$") then spec.onSet(tostring(math.floor(tonumber(typed)))) end
      end }) }
  end
  return { select, ui.input({ key = key .. ":names:" .. ctx.gen(key), value = table.concat(workspaceNames(text), ", "),
    flexGrow = 1, controlSize = "sm", placeholder = "Names, separated by commas", onChange = function(typed)
      local quoted = {}
      for _, name in ipairs(workspaceNames("[" .. typed .. "]")) do table.insert(quoted, quoteName(name)) end
      spec.onSet("[" .. table.concat(quoted, ", ") .. "]")
    end }) }
end

-- Browse… for path fields (meta `picker = "file"`): `onChosen(value)` gets the chosen file; a `command` field
-- (autostart) first lists the installed apps, like the default apps.
local function browseButton(ctx, spec, onChosen)
  local field, view = spec.field, ctx.view
  local options = field.file or {}
  return ui.button({ key = spec.key .. ":browse", text = "Browse…", glyph = "folder-open", controlSize = "sm",
    variant = "outline", tooltip = options.command and "Choose an app" or options.title,
    onClick = function()
      if options.command then
        view.pick, view.appQuery = { options = options, onChosen = onChosen }, ""
        ctx.go({ name = "appPicker", kind = "command", target = field.label })
      else
        files.open(ctx, options, onChosen)
      end
    end })
end

local function copyList(items)
  local copy = {}
  for i, old in ipairs(items) do copy[i] = old end
  return copy
end

-- Lists get one row per item below the label.
local function listRows(ctx, spec, effective)
  local key = spec.key
  local items = type(effective) == "table" and effective or {}
  local rows = {}
  local function swap(a, b)
    local next = copyList(items)
    next[a], next[b] = next[b], next[a]
    spec.onSet(next); ctx.bump(key); ctx.render()
  end
  local values = spec.field.values  -- a fixed set (title-bar buttons): each may appear once
  local function unused(except)
    local free, freeLabels = {}, {}
    for i, value in ipairs(values) do
      local taken = false
      for at, item in ipairs(items) do
        if item == value and at ~= except then taken = true end
      end
      if not taken then
        table.insert(free, value)
        table.insert(freeLabels, spec.field.value_labels and spec.field.value_labels[i] or value)
      end
    end
    return free, freeLabels
  end
  local function set(index, value)
    local next = copyList(items)
    next[index] = value
    spec.onSet(next)
    ctx.render()
  end
  -- rows that pick a name the config defines (a pool's presets, of the pool's kind): a select per row
  local named = nil
  if spec.field.names_from and not values then
    local kind = spec.field.names_from
    local entry = spec.entry and ctx.store.entryItems(spec.entry.editor)[spec.entry.index]
    local sort = entry and entry.values and entry.values.kind
    named = ctx.store.namedChoices(type(sort) == "string" and sort ~= "" and (kind .. ":" .. sort) or kind, nil, nil)
    if #named == 0 then named = nil end  -- nothing defined yet: plain text rows
  end
  for index, item in ipairs(items) do
    local editor
    if named then
      local options, selected = choiceOptions(named, nil, item)
      editor = ui.select({ key = key .. ":item:" .. index .. ":select", options = options, selectedIndex = selected,
                           flexGrow = 1, controlSize = "sm", onChange = function(text)
                             local chosen = named[(tonumber(text) or 0) + 1]
                             if chosen ~= nil then set(index, chosen) end
                           end })
    elseif values then
      local free, freeLabels = unused(index)
      local options, selected = choiceOptions(free, freeLabels, item)
      editor = ui.select({ key = key .. ":item:" .. index .. ":select", options = options, selectedIndex = selected,
                           flexGrow = 1, controlSize = "sm", onChange = function(text)
                             local chosen = free[(tonumber(text) or 0) + 1]
                             if chosen ~= nil then set(index, chosen) end
                           end })
    else
      editor = ui.input({ key = key .. ":item:" .. index .. ":" .. ctx.gen(key), value = tostring(item), flexGrow = 1,
                          controlSize = "sm", onChange = function(text) set(index, text) end })
    end
    table.insert(rows, ui.row({ key = key .. ":item:" .. index, gap = 6, align = "center" }, {
      editor,
      kit.iconButton("arrow-up", "Move up", function() swap(index, index - 1) end, index > 1),
      kit.iconButton("arrow-down", "Move down", function() swap(index, index + 1) end, index < #items),
      kit.iconButton("trash", "Remove", function()
        local next = copyList(items)
        table.remove(next, index)
        spec.onSet(next); ctx.bump(key); ctx.render()
      end),
    }))
  end
  local function append(value)
    local next = copyList(items)
    table.insert(next, value)
    spec.onSet(next); ctx.bump(key)
  end
  local nextValue = ""
  if values then nextValue = unused(nil)[1] end  -- nil once every value is in the list
  if named then nextValue = named[1] end  -- the first preset not listed yet, else the first
  if named then
    for _, name in ipairs(named) do
      local listed = false
      for _, item in ipairs(items) do if item == name then listed = true end end
      if not listed then nextValue = name; break end
    end
  end
  local addRow = {
    ui.button({ key = key .. ":add-button", text = "Add", glyph = "plus", controlSize = "sm", variant = "outline",
                enabled = nextValue ~= nil, onClick = function()
                  if nextValue == nil then return end
                  append(nextValue); ctx.render()
                end }),
  }
  if spec.field.picker == "file" then table.insert(addRow, browseButton(ctx, spec, append)) end
  if spec.field.choices_from then  -- GPU paths and PCI addresses the system lists
    local choose = sourcepick.chooseButton(ctx, key, spec.field.choices_from, append)
    if choose then table.insert(addRow, choose) end
  end
  table.insert(rows, ui.row({ key = key .. ":add", gap = 6 }, addRow))
  return rows
end

-- Several values of a fixed set (kind enumset: meta `values`, `value_labels`, `empty`): one toggle chip each,
-- below the label, written in the set's order. All off writes [] when that means "none" (`empty = "array"`),
-- else removes the key. A value from the file outside the set is listed and goes with the next change.
local function valuesControl(ctx, spec, effective)
  local field, key = spec.field, spec.key
  local current = type(effective) == "table" and effective or {}
  local picked, strays = {}, {}
  for _, item in ipairs(current) do picked[item] = true end
  for _, item in ipairs(current) do
    local known = false
    for _, value in ipairs(field.values) do if value == item then known = true end end
    if not known then table.insert(strays, tostring(item)) end
  end
  local chips = {}
  for i, value in ipairs(field.values) do
    local on = picked[value] == true
    table.insert(chips, ui.button({
      key = key .. ":val-" .. i, text = (field.value_labels and field.value_labels[i]) or value,
      glyph = on and "check" or nil, controlSize = "sm", variant = on and "primary" or "outline", selected = on,
      onClick = function()
        local next = {}
        for _, item in ipairs(field.values) do
          if (item == value) ~= (picked[item] == true) then table.insert(next, item) end
        end
        if #next == 0 and field.empty ~= "array" and spec.onUnset then spec.onUnset() else spec.onSet(next) end
        ctx.render()
      end,
    }))
  end
  local rows = { ui.row({ key = key .. ":values", gap = 6, align = "center" }, chips) }
  if #strays > 0 then
    table.insert(rows, kit.muted("Not a known value, dropped on the next change: " .. table.concat(strays, ", "),
                                 { key = key .. ":strays", maxLines = 2 }))
  end
  return rows
end

-- Opacity 0-1 for a #RRGGBB(AA) color, written back as its alpha byte (0.84 = D7).
local function opacityRow(ctx, spec, effective)
  local key = spec.key
  local follow = spec.follow
  local color = type(effective) == "string" and effective or spec.field.initial
  if follow then color = "#000000" .. follow.alpha end
  local rgb, alphaHex = string.match(type(color) == "string" and color or NO_COLOR, "^(#%x%x%x%x%x%x)(%x?%x?)$")
  if not rgb then return nil end
  alphaHex = string.upper(alphaHex ~= "" and alphaHex or "FF")
  local alpha = tonumber(alphaHex, 16) / 255
  local shown = sliding(ctx, key .. ":opacity-slider")  -- the value under a running drag
  local valueText = shown == nil and string.format("%.2f · %s", alpha, alphaHex)
                    or string.format("%.2f · ", shown) .. format.alphaByte(shown)
  return ui.row({ key = key .. ":opacity", gap = 12, align = "center" }, {
    ui.column({ flexGrow = 1 }, { kit.muted("Opacity") }),
    ui.row({ width = EDITOR_WIDTH, gap = 6, align = "center", opacity = (spec.set or follow) and 1 or 0.75,
             tooltip = "Opacity (alpha of the color)" }, {  -- sliders take no tooltip in Noctalia
      slider(ctx, { key = key .. ":opacity-slider", min = 0, max = 1, step = 0.01, value = alpha,
                    flexGrow = 1, controlSize = "sm" }, nil,
        function(number)
          number = math.max(0, math.min(1, number))
          if follow then
            spec.onFollow(follow.source, number)
          else
            spec.onSet(rgb .. format.alphaByte(number))
          end
          ctx.bump(key)
        end),
      ui.label({ text = valueText, fontSize = kit.FONT.small }),
    }),
    ui.row({ width = ACTIONS_WIDTH }, {}),
  })
end

M.EDITOR_WIDTH = EDITOR_WIDTH
M.ACTIONS_WIDTH = ACTIONS_WIDTH
M.NO_COLOR = NO_COLOR
M.parseNumber = parseNumber
M.slider = slider
M.sliding = sliding
M.tableControl = tableControl
M.modeControl = modeControl
M.workspacesControl = workspacesControl
M.browseButton = browseButton
M.listRows = listRows
M.valuesControl = valuesControl
M.opacityRow = opacityRow

return M
