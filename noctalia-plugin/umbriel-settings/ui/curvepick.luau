--!nonstrict
-- The Curve setting (meta `names_from = "curve"`): a button with the current curve's graph, and under the row a grid
-- of every curve with a small graph each (a select can't draw them). The config's own curves come first.
local kit = require("./kit.luau")
local curves = require("./curves.luau")

local M = {}

local BUTTON_H = 34  -- the same with a graph, "Not set" or "Custom…"
-- A row can't wrap, so the columns are fixed: 7 fill the panel's 980 px; the app's window can be narrow, so 5 there.
-- The tiles also grow to take what is left.
local PANEL_COLUMNS, APP_COLUMNS, TILE_W = 7, 5, 123

local function builtinCurves()
  local map = {}
  for _, group in ipairs(curves.BUILTINS) do
    for _, item in ipairs(group.items) do
      map[item.name] = item.curve
      for _, alias in ipairs(item.aliases or {}) do map[alias] = item.curve end
    end
  end
  return map
end
local BUILTIN = builtinCurves()

-- name -> curve (false: only the name is known) for the config's curves, then those of its include files.
local function ownCurves(ctx)
  local own = {}
  for _, eid in ipairs({ "beziers", "springs" }) do
    for _, row in ipairs(ctx.store.mapRows(eid)) do own[row[1]] = curves.parse(eid, row[2]) or false end
  end
  local included = ctx.store.state and ctx.store.state.included
  for _, eid in ipairs({ "beziers", "springs" }) do
    for _, name in ipairs(included and included[eid] or {}) do
      if own[name] == nil then own[name] = false end
    end
  end
  return own
end

-- The curve a value stands for: a name, "spring:damping,stiffness" or four Bézier numbers; nil when unknown.
local function resolve(own, value)
  if type(value) ~= "string" or value == "" then return nil end
  if own[value] ~= nil then return own[value] or nil end
  local spring = string.match(value, "^%s*spring:(.*)$")
  if spring then return curves.parse("springs", spring) end
  if BUILTIN[value] then return BUILTIN[value] end
  if string.match(value, "^[%d%s%.,+-]+$") then return curves.parse("beziers", value) end
  return nil
end

local function listed(choices, value)
  for _, choice in ipairs(choices) do
    if choice == value then return true end
  end
  return false
end

local function isCustom(ctx, spec, choices, effective)
  return ctx.view.custom[spec.key] == true or (effective ~= nil and not listed(choices, effective))
end

local function choicesOf(ctx, spec)
  return ctx.store.namedChoices("curve", spec.field.choices or {})
end

-- The closed dropdown.
function M.control(ctx, spec, effective)
  local view, key = ctx.view, spec.key
  local open = view.openCurve == key
  local choices = choicesOf(ctx, spec)
  local custom = isCustom(ctx, spec, choices, effective)
  local curve = not custom and resolve(ownCurves(ctx), effective) or nil
  local children = {}
  if curve then table.insert(children, curves.graph(key .. ":curve-current", curve)) end
  table.insert(children, ui.label({ text = custom and "Custom…" or effective or "Not set", fontSize = kit.FONT.body,
                                    flexGrow = 1, maxLines = 1 }))
  table.insert(children, ui.glyph({ name = open and "chevron-up" or "chevron-down", size = kit.GLYPH.body,
                                    color = kit.MUTED }))
  local controls = { ui.row({
    key = key .. ":curve", flexGrow = 1, height = BUTTON_H, gap = 8, align = "center", paddingH = 10, paddingV = 2,
    radius = kit.RADIUS.md, border = kit.CARD_BORDER, borderWidth = kit.CARD_BORDER_WIDTH,
    fill = open and "surface_container_high" or "surface_container",
    tooltip = open and "Close the curve list" or "Choose a curve", onClick = function()
      view.openCurve = (not open) and key or nil
      view.curveFilter = nil
      ctx.bump("curveFilter")
      ctx.render()
    end }, children) }
  return controls
end

-- The text box of a typed value (Custom…), nil otherwise. It gets a line of its own under the button.
function M.customInput(ctx, spec, effective)
  local key = spec.key
  local choices = choicesOf(ctx, spec)
  if not isCustom(ctx, spec, choices, effective) then return nil end
  return ui.input({
    key = key .. ":custom:" .. ctx.gen(key),
    value = (effective ~= nil and not listed(choices, effective)) and effective or "",
    flexGrow = 1, controlSize = "sm", placeholder = "spring:1,900", focus = true,
    onChange = function(text) spec.onSet(text); ctx.render() end,
  })
end

local function tile(key, name, curve, chosen, tooltip, onClick)
  local children = { ui.label({ text = name, fontSize = kit.FONT.caption, maxLines = 1,
                                fontWeight = chosen and "bold" or nil, color = chosen and "primary" or nil }) }
  if curve then table.insert(children, curves.graph(key .. ":graph", curve)) end
  return ui.column({ key = key, width = TILE_W, flexGrow = 1, gap = 2, padding = 2, align = "center", justify = "center",
                     radius = kit.RADIUS.sm, fill = chosen and "primary/0.12" or "surface_container",
                     tooltip = tooltip, onClick = onClick }, children)
end

-- The open grid, under the field's row.
function M.dropdown(ctx, spec, effective)
  local view, key, field = ctx.view, spec.key, spec.field
  local choices = choicesOf(ctx, spec)
  local own = ownCurves(ctx)
  local custom = isCustom(ctx, spec, choices, effective)
  local query = kit.filterText(ctx, "curveFilter")
  local function pick(apply)
    return function()
      view.openCurve = nil
      apply()
      ctx.render()
    end
  end
  local tiles, ownShown, ownHidden = {}, 0, 0
  if query == "" and spec.onUnset and (field.default == nil or field.default == "") then
    table.insert(tiles, tile(key .. ":curve-unset", "Not set", nil, effective == nil and not custom,
                             "Leave the curve unset", pick(function() view.custom[key] = nil; spec.onUnset() end)))
  end
  for _, name in ipairs(choices) do
    if query == "" or kit.contains(name, query) then
      local mine = own[name] ~= nil
      if mine and ownShown >= curves.GRAPH_CAP then
        ownHidden = ownHidden + 1
      else
        if mine then ownShown = ownShown + 1 end
        table.insert(tiles, tile(key .. ":curve-" .. name, name, resolve(own, name),
                                 not custom and name == effective, mine and (name .. " (your curve)") or name,
                                 pick(function() view.custom[key] = nil; spec.onSet(name) end)))
      end
    end
  end
  if query == "" then
    table.insert(tiles, tile(key .. ":curve-custom", "Custom…", nil, custom,
                             "Type a spring or Bézier curve", pick(function() view.custom[key] = true end)))
  end
  local content = { kit.filterBox(ctx, "curveFilter", { placeholder = "Filter curves" }) }
  local columns = ctx.isApp and APP_COLUMNS or PANEL_COLUMNS
  for first = 1, #tiles, columns do
    local row = {}
    for i = first, first + columns - 1 do  -- empty places keep a short last row's tiles as wide as the others
      table.insert(row, tiles[i] or ui.column({ width = TILE_W, flexGrow = 1, padding = 2 }, {}))
    end
    table.insert(content, ui.row({ key = key .. ":curve-row-" .. first, gap = 4, align = "stretch" }, row))
  end
  if ownHidden > 0 then
    table.insert(content, kit.muted(ownHidden .. " more of your curves: filter to find them",
                                    { key = key .. ":curve-more" }))
  elseif #tiles == 0 then
    table.insert(content, kit.muted("No curve matches the filter.", { key = key .. ":curve-none" }))
  end
  return kit.card({ key = key .. ":curve-list", padding = 8, gap = 6, radius = kit.RADIUS.md }, content)
end

return M
