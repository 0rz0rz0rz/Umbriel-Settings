--!nonstrict
-- Key/value maps: environment variables and named animation curves.
local kit = require("../ui/kit.luau")
local curves = require("../ui/curves.luau")

local M = {}

local EXAMPLES = {
  environment = { "Variable name, e.g. QT_QPA_PLATFORM", "Value, e.g. wayland" },
  beziers = { "Curve name, e.g. soft", "x1, y1, x2, y2, e.g. 0.05, 0.9, 0.1, 1.0" },
  springs = { "Spring name, e.g. calm", "damping, stiffness, e.g. 1.0, 900" },
}
-- Curves are typed without their brackets (the helper adds them): "[0.1, 0.9, 0.2, 1]" edits as "0.1, 0.9, 0.2, 1".
local BRACKETS = { beziers = { "^%s*%[%s*(.-)%s*%]%s*$" }, springs = { "^%s*{%s*(.-)%s*}%s*$" } }

local function bare(eid, text)
  local pattern = BRACKETS[eid] and BRACKETS[eid][1]
  return pattern and string.match(text, pattern) or text
end

-- Bézier curves run for the animation's Duration (the config's, else Umbriel's default).
local function bezierMs(store)
  local ms = store.value("animation.duration_ms")
  if type(ms) ~= "number" then
    local field = store.meta.fields["animation.duration_ms"]
    ms = field and field.default
  end
  return type(ms) == "number" and ms or curves.DEFAULT_MS
end

-- A curve row's graph and play button, and the preview stage under it while it plays (curve maps only).
local function preview(ctx, eid, key, name, text, trailing, withGraph)
  if eid ~= "beziers" and eid ~= "springs" then return trailing, nil end
  local curve = curves.parse(eid, text)
  local parts = {}
  if curve and withGraph ~= false then
    table.insert(parts, curves.graph(key .. ":graph", curve, nil, function() curves.play(ctx, key) end))
  end
  table.insert(parts, curves.playButton(ctx, key, curve))
  for _, node in ipairs(trailing) do table.insert(parts, node) end
  local stage = nil
  if curve and curves.playing(ctx, key) then stage = curves.stage(ctx, key, name, curve, bezierMs(ctx.store)) end
  return parts, stage
end

-- Umbriel matches curve names lowercased, without "_", "-" and spaces; a config curve with a built-in's name
-- replaces that built-in everywhere.
local function warnBuiltin(ctx, eid, name)
  local spec = ctx.store.meta.maps[eid]
  local normalized = string.lower((string.gsub(name, "[_%- ]", "")))
  for _, builtin in ipairs(spec.builtin or {}) do
    if builtin == normalized then
      ctx.flash("“" .. name .. "” is also the name of a built-in curve: yours replaces Umbriel's everywhere.", "warning")
      return
    end
  end
end

-- Umbriel's own curves, by family (`curves.BUILTINS`): a tile each with its other names and its graph, which plays
-- it. Folded by default: every frame of a preview redraws the open page.
local function builtins(ctx)
  local view = ctx.view
  local open = view.builtinCurves == true
  local count = 0
  for _, group in ipairs(curves.BUILTINS) do count = count + #group.items end
  local rows = {
    ui.row({ key = "builtin-head", gap = 8, align = "center" }, {
      kit.section("Built into Umbriel"),
      kit.muted(count .. " curves, picked by name in an animation's Curve setting", { flexGrow = 1,
                                                                                    fontSize = kit.FONT.caption }),
      ui.button({ key = "builtin-toggle", text = open and "Hide" or "Show", glyph = open and "chevron-up" or "chevron-down",
                  variant = "ghost", controlSize = "sm", onClick = function()
                    view.builtinCurves = not open or nil
                    ctx.render()
                  end }),
    }),
  }
  if not open then return rows end
  for _, group in ipairs(curves.BUILTINS) do
    local tiles, stage = { ui.column({ width = 64 }, { kit.muted(group.title, { fontSize = kit.FONT.caption }) }) }, nil
    for _, item in ipairs(group.items) do
      local key = "builtin-" .. item.name
      local also = item.aliases and #item.aliases > 0 and ("also " .. table.concat(item.aliases, ", ")) or ""
      table.insert(tiles, ui.column({ key = key, gap = 2, width = 204, align = "start" }, {
        ui.label({ text = item.name, fontSize = kit.FONT.small, fontWeight = "bold" }),
        ui.column({ width = 204, height = 15 }, { kit.muted(also, { fontSize = kit.FONT.caption, maxLines = 1 }) }),  -- same height with or without
        curves.graph(key .. ":graph", item.curve, nil, function() curves.play(ctx, key) end),
      }))
      if curves.playing(ctx, key) then stage = curves.stage(ctx, key, item.name, item.curve, bezierMs(ctx.store)) end
    end
    table.insert(rows, ui.row({ key = "builtin-group-" .. group.title, gap = 8, align = "start", paddingH = 12 }, tiles))
    if stage then table.insert(rows, stage) end
  end
  return rows
end

local RESERVED = {
  WAYLAND_DISPLAY = true, WAYLAND_SOCKET = true, DISPLAY = true, UMBRIEL_SOCKET = true, LIBEI_SOCKET = true,
  XDG_CURRENT_DESKTOP = true, XDG_SESSION_DESKTOP = true, XDG_SESSION_TYPE = true,
}

local function check(store, eid, name, from)
  if name == "" then return "Enter a name." end
  if eid == "environment" then
    if not string.match(name, "^[%a_][%w_]*$") then return "“" .. name .. "” is not a valid variable name." end
    if RESERVED[name] then return name .. " is managed by Umbriel and cannot be set here." end
  end
  if name ~= from then
    for _, row in ipairs(store.mapRows(eid)) do
      if row[1] == name then return "“" .. name .. "” already exists." end
    end
  end
  return nil
end

-- Ready-made curves (meta `maps.<eid>.examples`): one row each with what it does and an Add button, which turns
-- into “Added” once a curve of that name exists.
local function examples(ctx, eid, list)
  if not list or #list == 0 then return {} end
  local taken = {}
  for _, row in ipairs(ctx.store.mapRows(eid)) do taken[row[1]] = true end
  local rows = { kit.muted("Examples", { key = "examples-" .. eid, fontSize = kit.FONT.caption }) }
  for i, example in ipairs(list) do
    local added = taken[example.name] == true
    local key = "example-" .. eid .. "-" .. i
    local addButton = ui.button({
      key = key .. ":add", text = added and "Added" or "Add", glyph = added and "check" or "plus", variant = "ghost",
      controlSize = "sm", enabled = not added,
      tooltip = added and ("“" .. example.name .. "” already exists") or ("Add “" .. example.name .. "”"),
      onClick = function()
        if taken[example.name] then return end
        ctx.store.mapSet(eid, example.name, example.value, nil)
        ctx.flash("Added “" .. example.name .. "”: pick it in an animation's Curve setting.", "info")
        ctx.render()
      end })
    local trailing, stage = preview(ctx, eid, key, example.name, example.value, { addButton })
    local children = {
      ui.column({ width = 110 }, { ui.label({ text = example.name, fontSize = kit.FONT.small, fontWeight = "bold" }) }),
      ui.label({ text = example.help, fontSize = kit.FONT.small, flexGrow = 1, maxLines = 2 }),
      kit.muted(bare(eid, example.value), { fontSize = kit.FONT.caption }),
    }
    for _, node in ipairs(trailing) do table.insert(children, node) end
    table.insert(rows, ui.row({ key = key, gap = 8, align = "center", paddingH = 12 }, children))
    if stage then table.insert(rows, stage) end
  end
  return rows
end

local function editor(ctx, eid)
  local store, view = ctx.store, ctx.view
  local spec = store.meta.maps[eid]
  local rows = { kit.section(spec.title) }
  local editing = view.mapEdit
  for index, row in ipairs(store.mapRows(eid)) do
    local key = "map-" .. eid .. "-" .. row[1]
    if editing and editing.editor == eid and editing.from == row[1] then
      local gen = ctx.gen(key)
      table.insert(rows, kit.card({ key = key, fill = "surface_container_high" }, {
        ui.input({ key = key .. ":n:" .. gen, value = row[1], controlSize = "sm", placeholder = EXAMPLES[eid][1],
                   onChange = function(text) editing.name = text end }),
        ui.input({ key = key .. ":v:" .. gen, value = bare(eid, row[2]), controlSize = "sm", placeholder = EXAMPLES[eid][2],
                   focus = true, onChange = function(text) editing.value = text end,
                   onSubmit = function(text) editing.value = text; editing.apply() end }),
        ui.row({ gap = 6 }, {
          ui.button({ text = "Apply", glyph = "check", variant = "primary", controlSize = "sm",
                      onClick = function() editing.apply() end }),
          ui.button({ text = "Cancel", variant = "ghost", controlSize = "sm",
                      onClick = function() view.mapEdit = nil; ctx.render() end }),
        }),
      }))
      editing.apply = function()
        local name = noctalia.string.trim(editing.name or row[1])
        local problem = check(store, eid, name, row[1])
        if problem then ctx.flash(problem, "warning"); return end
        store.mapSet(eid, name, editing.value or bare(eid, row[2]), name ~= row[1] and row[1] or nil)
        if name ~= row[1] then warnBuiltin(ctx, eid, name) end
        view.mapEdit = nil
        ctx.render()
      end
    else
      local trailing, stage = preview(ctx, eid, key, row[1], row[2], {
        kit.iconButton("pencil", "Edit", function() view.mapEdit = { editor = eid, from = row[1] }; ctx.render() end),
        kit.iconButton("trash", "Remove", function() store.mapRemove(eid, row[1]); ctx.render() end),
      }, index <= curves.GRAPH_CAP)
      local children = {
        ui.column({ gap = 2, flexGrow = 1 }, {
          ui.label({ text = row[1], fontSize = kit.FONT.body, fontWeight = "bold" }),
          kit.muted(row[2], { maxLines = 2 }),
        }),
      }
      for _, node in ipairs(trailing) do table.insert(children, node) end
      table.insert(rows, ui.row({ key = key, gap = 8, align = "center", paddingH = 12, paddingV = 8,
                                  radius = kit.RADIUS.md, fill = "surface_container" }, children))
      if stage then table.insert(rows, stage) end
    end
  end
  if #store.mapRows(eid) == 0 then table.insert(rows, kit.muted("Nothing defined yet.")) end
  for _, row in ipairs(examples(ctx, eid, spec.examples)) do table.insert(rows, row) end
  local addKey = "add-" .. eid
  local draft = view[addKey] or {}
  view[addKey] = draft
  local gen = ctx.gen(addKey)
  local function add()
    local name = noctalia.string.trim(draft.name or "")
    local problem = check(store, eid, name, nil)
    if problem then ctx.flash(problem, "warning"); return end
    if noctalia.string.trim(draft.value or "") == "" and eid ~= "environment" then
      ctx.flash("Enter a value.", "warning")
      return
    end
    store.mapSet(eid, name, draft.value or "", nil)
    warnBuiltin(ctx, eid, name)
    view[addKey] = {}
    ctx.bump(addKey)
    ctx.render()
  end
  table.insert(rows, ui.row({ key = addKey, gap = 6, align = "center" }, {
    ui.input({ key = addKey .. ":n:" .. gen, value = "", width = 220, controlSize = "sm", placeholder = EXAMPLES[eid][1],
               onChange = function(text) draft.name = text end }),
    ui.input({ key = addKey .. ":v:" .. gen, value = "", flexGrow = 1, controlSize = "sm", placeholder = EXAMPLES[eid][2],
               onChange = function(text) draft.value = text end,
               onSubmit = function(text) draft.value = text; add() end }),
    ui.button({ text = "Add", glyph = "plus", variant = "outline", controlSize = "sm", onClick = add }),
  }))
  return rows
end

function M.render(ctx, route)
  local store = ctx.store
  local page = store.meta.pages[route.page]
  local header = { kit.header(ctx, route.page, page.help) }
  if not store.state then return { header = header, content = { kit.loading("Loading config…") } } end
  local content = {}
  if route.page == "Animation curves" then
    table.insert(content, kit.muted("Name a curve here, then pick it in an animation's Curve setting. "
      .. "Bézier: four numbers x1, y1, x2, y2; the x values (first and third) must be between 0 and 1, y values above 1 "
      .. "overshoot. Spring: damping and stiffness; damping below 1 overshoots, 1 settles without overshoot, above 1 "
      .. "is slower, and higher stiffness is faster. No brackets needed. Click a graph (or ▶) to play the curve.",
      { maxLines = 4 }))
  end
  for _, eid in ipairs(page.maps) do
    for _, row in ipairs(editor(ctx, eid)) do table.insert(content, row) end
  end
  if route.page == "Animation curves" then
    for _, row in ipairs(builtins(ctx)) do table.insert(content, row) end
  end
  return { header = header, content = content }
end

return M
