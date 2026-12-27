-- Settings from include files (ui/included.luau): shown read-only with their file, set in the open config on
-- request, and the file list on Home.
-- Usage: lua included_test.lua PLUGIN_DIR FIXTURE_DIR [panel|app]   (fixtures: test_panel.py's split config)
local H = dofile((arg[0]:match("^(.*)/") or ".") .. "/harness.lua")
local layout = arg[3] or "panel"
local entry = H.start(layout .. ".luau", layout == "app" and { isApp = true } or nil)
local json, replies, loaded, pluginDir = H.json, H.replies, H.loaded, H.pluginDir
local flushReads, hasText, clickText, screen, byKey, lastCall =
  H.flushReads, H.hasText, H.clickText, H.screen, H.byKey, H.lastCall
local function shows(text) return H.fullScreen():find(text, 1, true) ~= nil end

entry.onOpen()
flushReads()
local store = loaded[pluginDir .. "/lib/store.luau"]
local parent = store.state.path

-- ------------------------------------------------------------------ Home lists the files
assert(hasText("Included files") and hasText("config/binds.toml") and hasText("config/look.toml"), H.fullScreen())
assert(hasText("Not there yet (optional)"), "a missing optional file is no problem: " .. H.fullScreen())
assert(hasText("Not found") and byKey("inc-file-open-3") == nil, "a missing required file can't be opened")
replies["open-config"] = function() return true, "{}" end
byKey("inc-file-edit-1").props.onClick()
assert(lastCall("open-config").request.config:match("config/binds%.toml$"), "Edit file opens the included file")

-- ------------------------------------------------------------------ keybinds
clickText("Keybinds")
assert(shows("From config/binds.toml") and hasText("Mod+Return") and shows("spawn kitty"), H.fullScreen())
assert(byKey("inc-kb-row-1").props.onClick == nil, "read-only")
assert(byKey("inc-kb-row-2:replaced") and not byKey("inc-kb-row-1:replaced"), "Mod+Q is also set in the config")
assert(#store.keybinds.rows == 1 and store.pendingCount() == 0, "the config's own list stays its own")
H.input("^kbFilter").props.onChange("kitty")
assert(byKey("inc-kb-row-1") and not byKey("inc-kb-row-2"), "the filter covers included shortcuts")
H.input("^kbFilter").props.onChange("")

-- ------------------------------------------------------------------ a setting
-- Home's card in the panel, the sidebar's row in the app
local function openPage(name)
  if layout == "panel" then H.goHome() end
  clickText(name)
end
openPage("Input")
for _, group in ipairs(store.meta.pages.Input.groups) do
  for _, id in ipairs(group.fields) do if id == "input.cursor.size" then clickText(group.title) end end
end
local key = "f:input.cursor.size"
assert(shows("From config/look.toml"), H.fullScreen())
assert(byKey(key .. ":from") and hasText("40"), "the included value is shown")
assert(not byKey(key .. ":reset") and not byKey(key .. ":override"), "nothing to reset here")
assert(H.walk(byKey(key), function(n) return n.kind == "input" or n.kind == "slider" end) == nil, "read-only")
byKey(key .. ":sethere").props.onClick()
assert(store.pendingCount() == 1 and store.value("input.cursor.size") == 40, "Set here copies the value into the draft")
assert(not byKey(key .. ":from") and H.walk(byKey(key), function(n) return n.kind == "input" end), "now editable")
assert(byKey(key .. ":reset").props.tooltip:find("config/look.toml", 1, true), "Reset names what comes back")
byKey(key .. ":undo").props.onClick()
assert(byKey(key .. ":from") and store.pendingCount() == 0, "undo shows the included value again")

-- ------------------------------------------------------------------ entries and maps
openPage("Window rules")
local rule = byKey("inc-window_rule-row-1")
assert(rule and shows("mpv (app id)") and shows("From config/look.toml"), H.fullScreen())
assert(not byKey("inc-window_rule-row-1:details"))
rule.props.onClick()
assert(byKey("inc-window_rule-row-1:details") and hasText("0.9"), "a click unfolds what the rule sets: " .. H.fullScreen())
assert(#store.entryItems("window_rule") == 0 and store.pendingCount() == 0)
openPage("Environment")
assert(hasText("INCLUDED_VAR") and hasText("yes"), H.fullScreen())
-- a long list of included curves starts folded: a playing preview redraws the page every frame
local springs = {}
for i = 1, 21 do springs[i] = { name = "inc_spring_" .. i, value = "{ damping = 1.0, stiffness = 900 }", file = 2 } end
store.state.includes.maps.springs = springs
openPage("Animation curves")
assert(not hasText("inc_spring_1") and shows("From included files  ·  21"), H.fullScreen())
byKey("inc-map-springs-fold").props.onClick()
assert(hasText("inc_spring_1") and hasText("inc_spring_21"), "Show unfolds it")
byKey("inc-map-springs-fold").props.onClick()
assert(not hasText("inc_spring_1"), "Hide folds it again")
store.state.includes.maps.springs = {}

-- ------------------------------------------------------------------ opening an included file and going back
if layout == "panel" then H.goHome() else clickText("Home") end
local child = json.decode(H.fixtures.state)
local look = json.decode(H.fixtures.state)
local files = child.includes.files
local NOTHING = { files = {}, fields = {}, editors = {}, maps = {}, keybinds = {} }
child.path, child.includes, child.fields = files[1].path, NOTHING, {}
look.path, look.includes, look.fields = files[2].path, NOTHING, { ["input.cursor.size"] = 40 }
look.keybinds = { rows = {}, groups = {}, other = {} }
replies.read = function(request)
  local state = request.config == child.path and child or request.config == look.path and look or nil
  return true, state and json.encode(state) or H.fixtures.state
end
byKey("inc-file-open-1").props.onClick()
flushReads()
assert(store.state.path == child.path and lastCall("set-config") == nil, "opened, but not remembered for the next start")
assert(shows("Opened from " .. parent), H.fullScreen())

-- only the pages the file has: a file of shortcuts shows Keybinds and nothing else
local function pageShown(name) return byKey((layout == "app" and "nav-" or "card-") .. name) ~= nil end
local function pagesShown()
  local names = {}
  for name in pairs(store.meta.pages) do if pageShown(name) then table.insert(names, name) end end
  table.sort(names)
  return table.concat(names, ", ")
end
assert(pagesShown() == "Keybinds", pagesShown())
H.input("^search:").props.onChange("cursor")
flushReads()
assert(shows("Nothing matches"), "search finds only what the file has: " .. H.fullScreen())
H.input("^search:").props.onChange("")
byKey("inc-only").props.onChange("false")
assert(pageShown("Input") and pageShown("User folders") and pageShown("Keybinds"), "the switch shows every page")
byKey("inc-only").props.onChange("true")
assert(pagesShown() == "Keybinds", pagesShown())
-- deleting the last shortcut keeps the page
store.keybinds.rows = {}
store.keybindsChanged()
if layout == "panel" then H.goHome() else clickText("Home") end
assert(pagesShown() == "Keybinds", pagesShown())
store.discardAll()
if layout == "panel" then H.goHome() else clickText("Home") end
byKey("inc-back").props.onClick()
flushReads()
assert(pageShown("Input") and pageShown("User folders"), "back in the whole config")

-- a settings page: only the group and setting the file sets
byKey("inc-file-open-2").props.onClick()
flushReads()
assert(pagesShown() == "Input", pagesShown())
openPage("Input")
local groupsShown = 0
for _, group in ipairs(store.meta.pages.Input.groups) do
  if byKey("group-" .. group.title) then groupsShown = groupsShown + 1 end
end
assert(groupsShown == 1 and byKey("group-Cursor"), H.fullScreen())  -- and open: it is the only one
assert(byKey(key) and not byKey("f:input.cursor.theme"), "only the cursor size: " .. H.fullScreen())
byKey("part-all").props.onClick()
assert(byKey("f:input.cursor.theme") and byKey("group-Keyboard"), "Show all settings brings back the rest")
if layout == "panel" then H.goHome() else clickText("Home") end
byKey("inc-back").props.onClick()
flushReads()
assert(store.state.path == parent and lastCall("set-config") == nil and hasText("Included files"), screen())

-- a config without includes shows nothing about them
child.path = parent
replies.read = function() return true, json.encode(child) end
store.load(child)
entry.onClose()
entry.onOpen()
flushReads()
assert(not hasText("Included files") and byKey("inc-back") == nil, H.fullScreen())
print("included ok")
