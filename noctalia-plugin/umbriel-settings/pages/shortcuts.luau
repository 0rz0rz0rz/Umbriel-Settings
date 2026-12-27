--!nonstrict
-- Application shortcut overrides: [global_shortcuts."<application>"] "<shortcut>" = "<chord>". Applications register
-- their shortcuts with Umbriel; the keys here replace the ones they ask for. An empty key disables a shortcut.
-- The applications and shortcut IDs Umbriel knows come from helper `global-shortcuts` (dropdowns; typing stays possible).
local kit = require("../ui/kit.luau")
local included = require("../ui/included.luau")
local ops = require("../lib/shortcut_ops.luau")

local M = {}

local EDITOR = "global_shortcuts"
local CUSTOM = "Custom…"

-- What Umbriel reports, asked once per open (the shell forgets it in ctx.clearPickerBusy):
-- { loading } | { error } | { apps = { { app, live, shortcuts = { { id, description, trigger } } } } }.
local function discovery(ctx)
  local view = ctx.view
  if view.shortcutList == nil then
    view.shortcutList = { loading = true }
    ctx.helper.call("global-shortcuts", {}, function(err, data)
      if err then
        view.shortcutList = { error = err.error or "Umbriel did not answer." }
      else
        view.shortcutList = { apps = type(data["global-shortcuts"]) == "table" and data["global-shortcuts"] or {} }
      end
      ctx.render()
    end)
  end
  return view.shortcutList
end

local function known(list)
  local apps = {}
  for _, entry in ipairs(list.apps or {}) do apps[entry.app] = entry end
  return apps
end

-- A select of `items` ({ value, label }) plus "Custom…"; a typed value shows its text box under it (returned second).
-- `state` = { value, custom } is the draft; `onChange()` runs after it changed.
local function chooser(ctx, key, items, state, placeholder, onChange)
  local options, selected = { placeholder }, 0
  for index, item in ipairs(items) do
    table.insert(options, item.label)
    if not state.custom and state.value == item.value then selected = index end
  end
  table.insert(options, CUSTOM)
  if state.custom then selected = #options - 1 end
  local select = ui.select({
    key = key .. ":select", options = options, selectedIndex = selected, flexGrow = 1, controlSize = "sm",
    onChange = function(text)
      local chosen = tonumber(text) or 0
      if chosen == 0 then
        state.value, state.custom = nil, false
      elseif chosen == #options - 1 then
        state.value, state.custom = nil, true
      else
        state.value, state.custom = items[chosen].value, false
      end
      onChange()
      ctx.render()
    end })
  local box = nil
  if state.custom then
    box = ui.input({ key = key .. ":custom:" .. ctx.gen(key), value = state.value or "", controlSize = "sm", focus = true,
                     placeholder = "Type the exact ID", onChange = function(text) state.value = text end })
  end
  return select, box
end

local function chordInput(ctx, key, value, onChange, onSubmit)
  return ui.input({ key = key .. ":" .. ctx.gen(key), value = value, controlSize = "sm", width = 190,
                    placeholder = "Disabled (empty)", onChange = onChange, onSubmit = onSubmit })
end

local function limits(store) return store.meta.shortcuts or {} end

-- One configured shortcut: its ID (and what Umbriel knows about it), the key box, Apply while edited, remove.
local function shortcutRow(ctx, app, row, info)
  local store, view = ctx.store, ctx.view
  local id, stored = row[1], row[2]
  local key = "sc-" .. app .. "/" .. id
  local draft = view.sc.edit[key]
  local text = draft ~= nil and draft or stored
  local problem = ops.checkChord(limits(store), text)
  local changed = draft ~= nil and draft ~= stored
  local function apply()
    if view.sc.edit[key] == nil then return end
    local typed = noctalia.string.trim(view.sc.edit[key])
    local why = ops.checkChord(limits(store), typed)
    if why then ctx.flash(why, "warning"); return end
    view.sc.edit[key] = nil
    if typed ~= stored then store.shortcutSet(app, id, typed, nil) end
    ctx.bump(key)
    ctx.render()
  end
  local details = {}
  if info and info.description ~= "" then table.insert(details, info.description) end
  if info and info.trigger ~= "" then table.insert(details, "now " .. info.trigger) end
  local left = { ui.label({ text = id, fontSize = kit.FONT.body, fontWeight = "bold" }) }
  if #details > 0 then table.insert(left, kit.muted(table.concat(details, " · "), { maxLines = 2 })) end
  if text == "" then table.insert(left, kit.muted("Disabled", { fontSize = kit.FONT.caption })) end
  local controls = {
    ui.column({ gap = 2, flexGrow = 1 }, left),
    chordInput(ctx, key, text, function(typed) view.sc.edit[key] = typed; ctx.render() end,
               function(typed) view.sc.edit[key] = typed; apply() end),
  }
  if changed then
    table.insert(controls, kit.iconButton("check", problem or "Apply", apply, problem == nil, key .. ":apply"))
  end
  table.insert(controls, kit.iconButton("trash", "Remove this shortcut", function()
    view.sc.edit[key] = nil
    store.shortcutRemove(app, id)
    ctx.render()
  end, true, key .. ":rm"))
  local rows = { ui.row({ key = key, gap = 8, align = "center" }, controls) }
  if problem and changed then
    table.insert(rows, kit.muted(problem, { color = "error", fontSize = kit.FONT.caption }))
  end
  return rows
end

-- IDs Umbriel knows for `app` that the config doesn't set yet, as chooser items.
local function unsetIds(info, taken)
  local items = {}
  for _, shortcut in ipairs(info and info.shortcuts or {}) do
    if not taken[shortcut.id] then
      local label = shortcut.description ~= "" and (shortcut.id .. " — " .. shortcut.description) or shortcut.id
      table.insert(items, { value = shortcut.id, label = label })
    end
  end
  return items
end

local function addForm(ctx, key, draft, app, items, apps, after)
  local store = ctx.store
  local function add()
    local id, chord = noctalia.string.trim(draft.id.value or ""), noctalia.string.trim(draft.chord or "")
    local why = ops.checkId(limits(store), "shortcut", id) or ops.checkChord(limits(store), chord)
    if why then ctx.flash(why, "warning"); return end
    for _, row in ipairs(store.mapRows(EDITOR)) do
      if row[1] == app then
        for _, item in ipairs(row[2]) do
          if item[1] == id then ctx.flash("“" .. id .. "” is already set for this application.", "warning"); return end
        end
      end
    end
    store.shortcutSet(app, id, chord, nil)
    after()
    ctx.bump(key)
    ctx.render()
  end
  local select, box = chooser(ctx, key .. ":id", items, draft.id, "Shortcut ID…", function() ctx.bump(key .. ":id") end)
  local children = { select, chordInput(ctx, key .. ":chord", draft.chord or "",
                                       function(typed) draft.chord = typed end, function(typed) draft.chord = typed; add() end),
                     ui.button({ text = "Add", glyph = "plus", variant = "outline", controlSize = "sm", onClick = add }) }
  local rows = { ui.row({ key = key, gap = 6, align = "center" }, children) }
  if box then table.insert(rows, box) end
  return rows
end

local function applicationCard(ctx, entry, apps)
  local store, view = ctx.store, ctx.view
  local app, shortcuts = entry[1], entry[2]
  local info = apps[app]
  local key = "scapp-" .. app
  local head = { ui.label({ text = app, fontSize = kit.FONT.item, fontWeight = "bold", flexGrow = 1, maxLines = 2 }) }
  if info and info.live then table.insert(head, kit.badge("running", "primary", key .. ":live")) end
  table.insert(head, kit.confirmButton(ctx, { key = key .. ":rm", text = "Remove", armedText = "Click again to remove",
                                              glyph = "trash", controlSize = "sm" }, function()
    store.shortcutRemove(app, nil)
    ctx.render()
  end))
  local children = { ui.row({ gap = 8, align = "center" }, head) }
  local byId, taken = {}, {}
  for _, shortcut in ipairs(info and info.shortcuts or {}) do byId[shortcut.id] = shortcut end
  for _, row in ipairs(shortcuts) do
    taken[row[1]] = true
    for _, node in ipairs(shortcutRow(ctx, app, row, byId[row[1]])) do table.insert(children, node) end
  end
  local draft = view.sc.add[app]
  if not draft then
    draft = { id = {}, chord = "" }
    view.sc.add[app] = draft
  end
  for _, node in ipairs(addForm(ctx, "scadd-" .. app, draft, app, unsetIds(info, taken), apps,
                                function() view.sc.add[app] = nil end)) do
    table.insert(children, node)
  end
  return kit.card({ key = key, gap = 8 }, children)
end

-- Start of a new application: its ID (from the ones Umbriel knows, or typed), then the first shortcut.
local function newApplication(ctx, list, apps)
  local store, view = ctx.store, ctx.view
  local draft = view.sc.new
  local configured = {}
  for _, row in ipairs(store.mapRows(EDITOR)) do configured[row[1]] = true end
  local items = {}
  for _, entry in ipairs(list.apps or {}) do
    if not configured[entry.app] then
      table.insert(items, { value = entry.app, label = entry.app .. (entry.live and " (running)" or "") })
    end
  end
  local rows = { kit.section("Add an application") }
  local select, box = chooser(ctx, "scnew:app", items, draft.app, "Application…", function()
    draft.id = {}
    ctx.bump("scnew:id")
  end)
  table.insert(rows, select)
  if box then table.insert(rows, box) end
  local app = noctalia.string.trim(draft.app.value or "")
  if app ~= "" then
    local why = ops.checkId(limits(store), "application", app)
    if configured[app] then why = "“" .. app .. "” is listed above: add its shortcut there." end
    if why then
      table.insert(rows, kit.muted(why, { color = "error", fontSize = kit.FONT.caption }))
    else
      for _, node in ipairs(addForm(ctx, "scnew", draft, app, unsetIds(apps[app], {}), apps, function()
        view.sc.new = { app = {}, id = {}, chord = "" }
      end)) do
        table.insert(rows, node)
      end
    end
  end
  return rows
end

function M.render(ctx, route)
  local store, view = ctx.store, ctx.view
  local page = store.meta.pages[route.page]
  local header = { kit.header(ctx, route.page, page.help) }
  if not store.state then return { header = header, content = { kit.loading("Loading config…") } } end
  view.sc = view.sc or { edit = {}, add = {}, new = { app = {}, id = {}, chord = "" } }
  local list = discovery(ctx)
  local apps = known(list)
  local content = {
    kit.muted("Applications register global shortcuts (push-to-talk, overlay toggles…) with Umbriel. Set the key an "
      .. "application's shortcut should use, written like Mod+Shift+M (Mod is Super, or Alt when Umbriel runs inside "
      .. "another session); an empty key disables it. A shortcut an application hasn't registered before still needs "
      .. "your approval the first time. Keys of your own keybinds, Ctrl+Alt+Escape and the VT switches stay reserved.",
      { maxLines = 6 }),
  }
  if list.loading then
    table.insert(content, kit.muted("Looking for applications that registered shortcuts…"))
  elseif list.error then
    table.insert(content, kit.notice(list.error .. " You can still type application and shortcut IDs.", "info", nil,
                                     "sc-discovery"))
  end
  local configured = store.mapRows(EDITOR)
  for index, entry in ipairs(configured) do
    if index > kit.LIST_CAP then
      table.insert(content, kit.muted((#configured - kit.LIST_CAP) .. " more applications are set in the file."))
      break
    end
    table.insert(content, applicationCard(ctx, entry, apps))
  end
  if #configured == 0 then table.insert(content, kit.muted("No application shortcuts are set.")) end
  for _, node in ipairs(newApplication(ctx, list, apps)) do table.insert(content, node) end
  for _, node in ipairs(included.maps(ctx, EDITOR)) do table.insert(content, node) end
  return { header = header, content = content }
end

return M
