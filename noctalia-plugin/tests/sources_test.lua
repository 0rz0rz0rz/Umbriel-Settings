-- Dropdowns for names and system values: effect kinds, source lists (fonts, MIME types), patterns, workspaces,
-- submaps and hot-corner actions (ui/sourcepick.luau, pages/sourcepicker.luau, lib/choices.luau).
-- Usage: lua sources_test.lua PLUGIN_DIR FIXTURE_DIR   (fixtures come from the real helper, see test_panel.py)
local H = dofile((arg[0]:match("^(.*)/") or ".") .. "/harness.lua")
local entry = H.start("panel.luau")
local json, replies, loaded, pluginDir, calls = H.json, H.replies, H.loaded, H.pluginDir, H.calls
local flushReads, hasText, clickText, screen, byKey = H.flushReads, H.hasText, H.clickText, H.screen, H.byKey

local sourcepick = dofile(pluginDir .. "/ui/sourcepick.luau")

-- ------------------------------------------------------------------ patterns added to a regex-or-array box
assert(sourcepick.addPattern("", "^a$") == "^a$")
assert(sourcepick.addPattern("  ", "^a$") == "^a$")
assert(sourcepick.addPattern("^a$", "^b$") == "['^a$', '^b$']")
assert(sourcepick.addPattern("['^a$']", "^b$") == "['^a$', '^b$']")
assert(sourcepick.addPattern("[]", "^b$") == "['^b$']")
assert(sourcepick.addPattern("^a$", "it's") == '["^a$", "it\'s"]' or sourcepick.addPattern("^a$", "it's") == "['^a$', \"it's\"]")

-- ------------------------------------------------------------------ lists asked once per open
local asked = {}
local FONTS = {}
for i = 1, 60 do FONTS[i] = { value = "Font " .. i, label = "Font " .. i, detail = "" } end
replies["list-choices"] = function(request)
  table.insert(asked, request.source)
  if request.source == "fonts" then return true, json.encode({ items = FONTS }) end
  if request.source == "mime-types" then
    return true, json.encode({ items = { { value = "image/png", label = "image/png", detail = "" } } })
  end
  return true, json.encode({ items = {} })
end
entry.onOpen()
flushReads()
local store = loaded[pluginDir .. "/lib/store.luau"]

-- the font box offers Choose… (60 fonts: too many for a select); a pick keeps the size
local search = H.input("^search:")
search.props.onChange("appearance.title_bar.font")
flushReads()
clickText("Font")
flushReads()
local key = "f:appearance.title_bar.font"
assert(byKey(key .. ":choose"), screen())
assert(not byKey(key .. ":select"), "a long list is not a select")
H.input("^" .. key:gsub("%p", "%%%0") .. ":text:").props.onChange("Fira Sans 13")
byKey(key .. ":choose").props.onClick()
flushReads()
assert(hasText("Font 1") and hasText("Font 40") and not hasText("Font 41") and hasText("20 more: type to narrow the list."), screen())
H.input("^sourceQuery:").props.onChange("font 5")
assert(hasText("Font 5") and hasText("Font 59") and not hasText("Font 4"), screen())
clickText("Font 55")
assert(store.value("appearance.title_bar.font") == "Font 55 13", tostring(store.value("appearance.title_bar.font")))
assert(#asked == 1 or asked[1] == "fonts", "the list is asked once: " .. table.concat(asked, ","))
local fontAsks = 0
for _, source in ipairs(asked) do if source == "fonts" then fontAsks = fontAsks + 1 end end
assert(fontAsks == 1, "fonts asked once")

-- a failing list leaves the plain text box
replies["list-choices"] = function() return false, "no fc-list" end
entry.onClose()
entry.onOpen()
flushReads()
H.goHome()
search = H.input("^search:")
search.props.onChange("appearance.title_bar.font")
flushReads()
clickText("Font")
flushReads()
assert(not byKey(key .. ":choose") and H.input("^" .. key:gsub("%p", "%%%0") .. ":text:"), "plain box without a list")

-- ------------------------------------------------------------------ effect kinds
store.entryOp("effect_preset", { op = "add", name = "glow" })
store.entryOp("effect_preset", { op = "set", index = 0, field = "kind", value = "border" })
store.entryOp("effect_preset", { op = "add", name = "blur" })
store.entryOp("effect_preset", { op = "set", index = 1, field = "kind", value = "screen" })
store.entryOp("effect_pool", { op = "add", name = "borders" })
store.entryOp("effect_pool", { op = "set", index = 0, field = "kind", value = "border" })
local function names(kind) return table.concat(store.namedChoices(kind, { "" }), ",") end
assert(names("effect:border") == ",glow,borders", names("effect:border"))
assert(names("effect:screen") == ",blur", names("effect:screen"))
store.entryOp("effect_preset", { op = "add", name = "wobble" })
store.entryOp("effect_preset", { op = "set", index = 2, field = "kind", value = "animation" })
assert(names("effect:animation") == ",wobble", "animations take presets of their kind only: " .. names("effect:animation"))
assert(names("effect") == ",glow,blur,wobble,borders", names("effect"))
assert(table.concat(store.namedChoices("preset:border"), ",") == "glow", "a pool lists presets of its kind")

-- ------------------------------------------------------------------ a window rule's dropdowns
replies["list-choices"] = function(request)
  if request.source == "output-patterns" then
    return true, json.encode({ items = { { value = "^DP\\-1$", label = "DP-1", detail = "Acme 27" } } })
  end
  return true, json.encode({ items = {} })
end
entry.onClose()
entry.onOpen()
flushReads()
H.goHome()
store.entryOp("workspace", { op = "add" })
store.entryOp("workspace", { op = "set", index = #store.entryItems("workspace") - 1, field = "name", value = "music" })
store.entryOp("workspace", { op = "add" })
store.entryOp("workspace", { op = "set", index = #store.entryItems("workspace") - 1, field = "name", value = "7" })
store.entryOp("scratchpad", { op = "add" })
store.entryOp("scratchpad", { op = "set", index = #store.entryItems("scratchpad") - 1, field = "name", value = "term" })
clickText("Window rules")
clickText("1. firefox (app id)")
clickText("Open placement")
flushReads()
local prefix = "e:window_rule:1:window_rule:"
local workspace = byKey(prefix .. "default_workspace:select")
assert(workspace and workspace.props.options[1] == "Not set" or workspace.props.options[1] == "1", json.encode(workspace and workspace.props.options))
local joined = table.concat(workspace.props.options, ",")
assert(joined:find("3,4", 1, true) and joined:find("music", 1, true) and joined:find("Custom…$"), joined)
-- a workspace named "7" is offered quoted: unquoted, 7 is the seventh position
assert(joined:find('"7"', 1, true), joined)
local at
for i, option in ipairs(workspace.props.options) do if option == "music" then at = i - 1 end end
workspace.props.onChange(tostring(at))
assert(store.entryOps[#store.entryOps].field == "default_workspace" and store.entryOps[#store.entryOps].value == "music")
joined = table.concat(byKey(prefix .. "default_scratchpad:select").props.options, ",")
assert(joined:find("term", 1, true), joined)

-- the pattern boxes list connected outputs; a pick joins what is typed into an array
clickText("Match (which windows)")
flushReads()
assert(byKey(prefix .. "match.output:choose"), "Choose… for the connected outputs")
H.input("^" .. (prefix .. "match.output:text:"):gsub("%p", "%%%0")).props.onChange("^HDMI")
byKey(prefix .. "match.output:choose").props.onClick()
flushReads()
clickText("DP-1")
assert(store.entryOps[#store.entryOps].field == "match.output" and store.entryOps[#store.entryOps].value == "['^HDMI', '^DP\\-1$']",
  json.encode(store.entryOps[#store.entryOps]))

-- ------------------------------------------------------------------ an effect pool picks presets of its kind
H.goHome()
clickText("Effects")
flushReads()
store.entryOp("effect_preset", { op = "add", name = "pulse" })
store.entryOp("effect_preset", { op = "set", index = #store.entryItems("effect_preset") - 1, field = "kind", value = "border" })
H.goHome()
clickText("Effects")
flushReads()
clickText("borders")
flushReads()
clickText("Pool")
local pool = "e:effect_pool:1:effect_pool:choose"
byKey(pool .. ":add-button").props.onClick()
local op = store.entryOps[#store.entryOps]
assert(op.field == "choose" and op.value[1] == "glow", "Add takes the first border preset: " .. json.encode(op))
local rowSelect = byKey(pool .. ":item:1:select")
assert(table.concat(rowSelect.props.options, ",") == "glow,pulse", "only presets of the pool's kind: " ..
  table.concat(rowSelect.props.options, ","))
byKey(pool .. ":add-button").props.onClick()
assert(store.entryOps[#store.entryOps].value[2] == "pulse", "the next preset not listed yet")
-- ------------------------------------------------------------------ hot corners pick an action from the list
H.goHome()
clickText("Workspaces")
clickText("Hot corner: top left")
local cornerKey = "f:hot_corners.top_left.action"
byKey(cornerKey .. ":pick").props.onClick()
H.input("^actQuery:").props.onChange("scratchpad-toggle")
local template
H.walk(H.tree(), function(n)
  if n.props.text and n.props.text:match("^scratchpad%-toggle") then template = n.props.text end
end)
assert(template, screen())
clickText(template)
assert(store.value("hot_corners.top_left.action") == "scratchpad-toggle", tostring(store.value("hot_corners.top_left.action")))

-- ------------------------------------------------------------------ an output's workspaces: dynamic, number, names
store.entryOp("output", { op = "add", name = "DP-9" })
H.goHome()
clickText("Outputs")
flushReads()
clickText("DP-9")
for _, group in ipairs(store.meta.editors.output.groups) do
  for _, fid in ipairs(group.fields) do
    if fid == "output:workspaces" then clickText(group.title) end
  end
end
local ws = "e:output:1:output:workspaces"
local modeSelect = byKey(ws .. ":select")
assert(modeSelect and table.concat(modeSelect.props.options, ",")
       == "Dynamic,Fixed number,Named workspaces,Global (named only)", screen())
modeSelect.props.onChange("1")  -- Fixed number
assert(store.entryOps[#store.entryOps].field == "workspaces" and store.entryOps[#store.entryOps].value == "4")
H.input("^" .. ws:gsub("%p", "%%%0") .. ":count:").props.onChange("6")
assert(store.entryOps[#store.entryOps].value == "6")
byKey(ws .. ":select").props.onChange("2")  -- Named workspaces
assert(store.entryOps[#store.entryOps].value == '["A", "B"]', store.entryOps[#store.entryOps].value)
H.input("^" .. ws:gsub("%p", "%%%0") .. ":names:").props.onChange("Web, Chat ,Code")
assert(store.entryOps[#store.entryOps].value == '["Web", "Chat", "Code"]', store.entryOps[#store.entryOps].value)
-- the names of an output's list are workspace names too (keybind arguments, Open on workspace)
local names = table.concat(store.namedChoices("workspace"), ",")
assert(names:find("Web,Chat,Code", 1, true), names)
byKey(ws .. ":select").props.onChange("3")  -- Global
assert(store.entryOps[#store.entryOps].value == '"global"', store.entryOps[#store.entryOps].value)
assert(byKey(ws .. ":select").props.selectedIndex == 3, "global is shown as Global")
byKey(ws .. ":select").props.onChange("0")
assert(store.entryOps[#store.entryOps].value == '"dynamic"')

-- ------------------------------------------------------------------ a keybind's submap: the ones in use, or a new one
H.goHome()
clickText("Keybinds")
local rows = store.keybinds.rows
rows[2].opts.submap = "resize"
store.keybindsChanged()
H.clickShortcut(rows[1].key)
local submap = byKey("opt-submap-select")
assert(submap and table.concat(submap.props.options, ",") == "None,resize,New submap…", screen())
assert(not byKey("opt-submap"), "no box while a known submap or None is chosen")
submap.props.onChange("1")
assert(rows[1].opts.submap == "resize")
byKey("opt-submap-select").props.onChange("2")  -- New submap…
assert(rows[1].opts.submap == nil and byKey("opt-submap"), "the box for a new name")
H.input("^opt%-in%-submap:").props.onChange("gaming")
assert(rows[1].opts.submap == "gaming")
entry.onKey("alt+Left", true)
H.clickShortcut(rows[1].key)
assert(table.concat(byKey("opt-submap-select").props.options, ",") == "None,gaming,resize,New submap…" or
       table.concat(byKey("opt-submap-select").props.options, ",") == "None,resize,gaming,New submap…",
  "the new name is listed once used: " .. table.concat(byKey("opt-submap-select").props.options, ","))

-- ------------------------------------------------------------------ MIME types from the system database
replies["list-choices"] = function(request)
  if request.source == "mime-types" then
    return true, json.encode({ items = { { value = "text/markdown", label = "text/markdown", detail = "" } } })
  end
  return true, json.encode({ items = {} })
end
entry.onClose()
entry.onOpen()
flushReads()
H.goHome()
clickText("Default apps")
flushReads()
assert(byKey("mimeAdd:choose"), "a list of known types next to the box: " .. screen())
byKey("mimeAdd:choose").props.onClick()
flushReads()
clickText("text/markdown")
assert(hasText("Choose an application") or hasText("text/markdown"), screen())

print("sources ok")
