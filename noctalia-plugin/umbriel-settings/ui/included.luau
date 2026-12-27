--!nonstrict
-- Settings from the config's include files (`store.state.includes`, umbriel_core/include_view.py), shown read-only
-- with the file they come from. Edits go to the open config, which Umbriel applies after its includes.
local kit = require("./kit.luau")
local format = require("./format.luau")
local part = require("../lib/part.luau")

local M = {}

M.CAP = 100  -- included shortcuts, entries or map rows drawn per list
-- Longer lists of included curves start folded, like the built-in ones: a playing preview redraws the page each frame.
M.FOLD = 20
local CURVES = { beziers = true, springs = true }

local function includes(ctx) return ctx.store.state and ctx.store.state.includes or nil end

function M.fileName(ctx, index)
  local data = includes(ctx)
  local file = data and data.files[index]
  return file and file.name or "an included file"
end

-- "config/a.toml" or "config/b.toml (also config/a.toml)" for an item set in several files.
local function origin(ctx, item)
  local text = M.fileName(ctx, item.file)
  local also = {}
  for _, index in ipairs(item.also or {}) do table.insert(also, M.fileName(ctx, index)) end
  return #also > 0 and (text .. " (also " .. table.concat(also, ", ") .. ")") or text
end

local function openInEditor(ctx, path)
  ctx.helper.call("open-config", { config = path }, function(err)
    if err then ctx.flash(err.error, "error"); ctx.render() end
  end)
end

local function editButton(ctx, key, index, iconOnly)
  local file = includes(ctx).files[index]
  return ui.button({ key = key, text = (not iconOnly) and "Edit file" or nil, glyph = "file-text", controlSize = "sm",
                     variant = "ghost", tooltip = "Open " .. file.name .. " in your editor (set under About)",
                     onClick = function() openInEditor(ctx, file.path) end })
end

-- ------------------------------------------------------------------ setting rows (ui/fields.luau)
-- Status line of a setting an included file sets.
function M.status(ctx, item) return "From " .. origin(ctx, item) end

-- In place of the control: the value, its file, and a way to set the key in the open config instead.
function M.fieldControls(ctx, spec, item)
  local key, field = spec.key, spec.field
  local text = format.value(field, item.value)
  local controls = {}
  if field.kind == "color" and type(item.value) == "string" then
    table.insert(controls, ui.box({ width = 34, height = 22, radius = kit.RADIUS.sm, fill = item.value,
                                    border = "outline_variant", borderWidth = 1 }))
  end
  table.insert(controls, ui.row({ key = key .. ":included", flexGrow = 1,
                                  tooltip = text .. " (from " .. origin(ctx, item) .. ")" }, {
    ui.label({ text = text, fontSize = kit.FONT.body, maxLines = 2, flexGrow = 1 }),
  }))
  table.insert(controls, editButton(ctx, key .. ":openfile", item.file, true))
  table.insert(controls, ui.button({ key = key .. ":sethere", text = "Set here", controlSize = "sm", variant = "outline",
    tooltip = "Set this in the open config, which wins over its included files", onClick = function()
      spec.onSet(ctx.store.deepCopy(item.value))
      ctx.bump(key)
      ctx.render()
    end }))
  return controls
end

-- ------------------------------------------------------------------ lists
-- Rows for `items`, a heading per file; `row(item, index)` draws one, nil skips it (filtered out).
local function byFile(ctx, key, items, row)
  local order, groups, shown, hidden = {}, {}, 0, 0
  for index, item in ipairs(items or {}) do
    if shown >= M.CAP then
      hidden = hidden + 1
    else
      local node = row(item, index)
      if node then
        shown = shown + 1
        if not groups[item.file] then groups[item.file] = {}; table.insert(order, item.file) end
        table.insert(groups[item.file], node)
      end
    end
  end
  local rows = {}
  for _, file in ipairs(order) do
    local id = key .. "-" .. file
    table.insert(rows, ui.row({ key = id, gap = 8, align = "center" }, {
      ui.row({ key = id .. ":title", flexGrow = 1, tooltip = includes(ctx).files[file].path }, {
        kit.section("From " .. M.fileName(ctx, file) .. "  ·  " .. #groups[file] .. "  ·  read-only", id .. ":text"),
      }),
      editButton(ctx, id .. ":openfile", file),
    }))
    for _, node in ipairs(groups[file]) do table.insert(rows, node) end
  end
  if hidden > 0 then
    table.insert(rows, kit.muted(kit.plural(hidden, "more included item") .. " not shown.", { key = key .. "-more" }))
  end
  return rows
end

local function infoRow(key, title, subtitle, badges)
  local children = { ui.column({ gap = 2, flexGrow = 1 }, {
    ui.label({ text = title, fontSize = kit.FONT.item, maxLines = 1 }),
    kit.muted(subtitle, { maxLines = 2 }),
  }) }
  for _, badge in ipairs(badges or {}) do table.insert(children, badge) end
  return ui.row({ key = key, gap = 12, align = "center", paddingH = 12, paddingV = 6, radius = kit.RADIUS.md,
                  fill = "surface_container/0.5" }, children)
end

local function replaced(key) return kit.badge("replaced in this config", "secondary", key .. ":replaced") end

-- Included shortcuts; `used` = normalized shortcuts of the open config, which win over the same ones here.
function M.keybinds(ctx, filter, normalize, used, describe)
  local data = includes(ctx)
  return byFile(ctx, "inc-kb", data and data.keybinds, function(item, index)
    if filter ~= "" and not kit.contains(item.key .. " " .. item.action, filter) then return nil end
    local key, desc = "inc-kb-row-" .. index, describe(item.action)
    return infoRow(key, item.key, item.action .. (desc and ("  ·  " .. desc) or ""),
                   used[normalize(item.key)] and { replaced(key) } or nil)
  end)
end

-- Included key/value rows (environment, curves) and application shortcuts of one map editor.
function M.maps(ctx, eid)
  local view, data = ctx.view, includes(ctx)
  local items = data and data.maps[eid] or {}
  local foldKey = "inc-map-" .. eid .. "-fold"
  local folds = CURVES[eid] and #items > M.FOLD
  if folds and view.openCurveList ~= eid then
    return { ui.row({ key = foldKey .. "-row", gap = 8, align = "center" }, {
      kit.section("From included files  ·  " .. #items .. "  ·  read-only", foldKey .. ":text"),
      ui.spacer({ flexGrow = 1 }),
      ui.button({ key = foldKey, text = "Show", glyph = "chevron-down", variant = "ghost", controlSize = "sm",
                  onClick = function() view.openCurveList = eid; ctx.render() end }),
    }) }
  end
  local own = {}
  for _, row in ipairs(ctx.store.mapRows(eid)) do own[row[1]] = true end
  local rows = byFile(ctx, "inc-map-" .. eid, items, function(item, index)
    local key, text = "inc-map-" .. eid .. "-row-" .. index, item.value
    if type(text) == "table" then  -- an application's shortcuts: some may be set here, others not
      local parts = {}
      for _, pair in ipairs(text) do table.insert(parts, pair[1] .. " = " .. (pair[2] ~= "" and pair[2] or "disabled")) end
      return infoRow(key, item.name, table.concat(parts, ", "),
                     own[item.name] and { kit.badge("also in this config", "secondary", key .. ":also") } or nil)
    end
    return infoRow(key, item.name, text, own[item.name] and { replaced(key) } or nil)
  end)
  if folds then
    table.insert(rows, ui.row({ key = foldKey .. "-row" }, {
      ui.button({ key = foldKey, text = "Hide", glyph = "chevron-up", variant = "ghost", controlSize = "sm",
                  onClick = function() view.openCurveList = nil; ctx.render() end }),
    }))
  end
  return rows
end

-- What an included entry sets, one line per setting.
local function entryDetails(ctx, eid, item, key)
  local meta, lines = ctx.store.meta, {}
  for _, group in ipairs(meta.editors[eid].groups) do
    for _, fid in ipairs(group.fields) do
      local value = item.values[string.sub(fid, #eid + 2)]
      if value ~= nil then
        table.insert(lines, ui.row({ key = key .. ":" .. fid, gap = 8 }, {
          ui.column({ width = 220 }, { kit.muted(meta.fields[fid].label, { maxLines = 1 }) }),
          ui.label({ text = format.value(meta.fields[fid], value), fontSize = kit.FONT.small, flexGrow = 1, maxLines = 3 }),
        }))
      end
    end
  end
  return ui.column({ key = key .. ":details", gap = 4, paddingH = 24, paddingV = 4 }, lines)
end

-- Included entries of one editor (rules, outputs, effect presets…); a click unfolds what an entry sets.
-- `matches(title, item)` filters.
function M.entries(ctx, eid, matches)
  local store, view, data = ctx.store, ctx.view, includes(ctx)
  local own = {}
  for _, item in ipairs(store.entryItems(eid)) do if item.name then own[item.name] = true end end
  return byFile(ctx, "inc-" .. eid, data and data.editors[eid], function(item, index)
    local title = store.entryTitle(eid, index, item)
    if matches and not matches(title, item) then return nil end
    local key = "inc-" .. eid .. "-row-" .. index
    local open = view.openIncluded == key
    local count = 0
    for _ in pairs(item.values) do count = count + 1 end
    local subtitle = kit.plural(count, "setting")
    if #(item.also or {}) > 0 then subtitle = subtitle .. " · " .. origin(ctx, item) end
    local row = kit.navRow({ key = key, title = title, subtitle = subtitle, trailing = open and "chevron-up" or "chevron-down",
      fill = "surface_container/0.5", tooltip = "Show what this entry sets",
      badges = item.name and own[item.name] and { kit.badge("also in this config", "secondary", key .. ":also") } or nil,
      onClick = function() view.openIncluded = (not open) and key or nil; ctx.render() end })
    if not open then return row end
    return ui.column({ key = key .. ":open", gap = 2 }, { row, entryDetails(ctx, eid, item, key) })
  end)
end

-- Included items of a page, for its Home card.
function M.pageCount(store, page)
  local data, count = store.state and store.state.includes, 0
  if not data then return 0 end
  for _, group in ipairs(page.kind == "form" and page.groups or {}) do
    for _, fid in ipairs(group.fields) do if store.inherited(fid) then count = count + 1 end end
  end
  for _, eid in ipairs(page.editors or {}) do count = count + #(data.editors[eid] or {}) end
  for _, eid in ipairs(page.maps or {}) do count = count + #(data.maps[eid] or {}) end
  if page.kind == "keybinds" then count = count + #data.keybinds end
  return count
end

-- ------------------------------------------------------------------ Home
local STATUS = { missing = "Not found", error = "Can't be read" }

-- The included files (and the way back from one of them); nothing for a config without includes.
function M.files(ctx)
  local store, view, data = ctx.store, ctx.view, includes(ctx)
  local rows = {}
  local parent = part.parent(ctx)
  if parent then
    table.insert(rows, ui.row({ key = "inc-back-row", gap = 8, align = "center" }, {
      kit.muted("Opened from " .. parent.path .. ", which includes this file.", { flexGrow = 1, maxLines = 2 }),
      ui.button({ key = "inc-back", text = "Back to it", glyph = "arrow-left", controlSize = "sm", variant = "outline",
                  enabled = not ctx.loading.config, onClick = function() ctx.openConfig(parent.path, { parent = parent.up }) end }),
    }))
    local only = part.current(ctx) ~= nil
    table.insert(rows, ui.row({ key = "inc-only-row", gap = 8, align = "center" }, {
      kit.muted("Show only the pages and settings this file has. Turn it off to add others.", { flexGrow = 1, maxLines = 2 }),
      ui.toggle({ key = "inc-only", checked = only, onChange = function(value) part.showAll(ctx, value ~= "true") end }),
    }))
  end
  local listed = {}
  for index, file in ipairs(data and data.files or {}) do
    if not file.managed then  -- community shaders: the Effects page has them
      local problem = file.status == "missing" and file.optional and "Not there yet (optional)" or STATUS[file.status]
      if file.error then problem = problem .. ": " .. file.error end
      local ok = file.status == "ok"
      local bad = file.status == "error" or (file.status == "missing" and not file.optional)
      table.insert(listed, ui.row({ key = "inc-file-" .. index, gap = 8, align = "center", paddingH = 4, tooltip = file.path }, {
        ui.glyph({ name = bad and "alert-triangle" or "file-text", size = kit.GLYPH.body, color = bad and "error" or kit.MUTED }),
        ui.column({ key = "inc-file-text-" .. index, gap = 2, flexGrow = 1 }, {
          kit.label(file.name, { maxLines = 1 }),
          problem and kit.muted(problem, { maxLines = 2, color = bad and "error" or nil }) or nil,
        }),
        file.status ~= "missing" and editButton(ctx, "inc-file-edit-" .. index, index) or nil,
        ok and ui.button({ key = "inc-file-open-" .. index, text = "Open here", controlSize = "sm", variant = "ghost",
          tooltip = "Show and edit only what this file sets", enabled = not ctx.loading.config,
          onClick = function()
            ctx.openConfig(file.path, { parent = { path = store.state.path, child = file.path, up = parent } })
          end }) or nil,
      }))
    end
  end
  if #listed > 0 then
    table.insert(rows, kit.section("Included files", "inc-files"))
    table.insert(rows, kit.muted("Their settings are shown on each page, read-only. This config wins where both set a value.",
                                 { maxLines = 2 }))
    for _, row in ipairs(listed) do table.insert(rows, row) end
  end
  return rows
end

return M
