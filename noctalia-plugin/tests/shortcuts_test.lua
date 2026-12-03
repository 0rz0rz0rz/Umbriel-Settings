-- The Global shortcuts page (pages/shortcuts.luau, lib/shortcut_ops.luau): discovery dropdowns, adding, editing,
-- removing, undo and the draft.
-- Usage: lua shortcuts_test.lua PLUGIN_DIR FIXTURE_DIR   (fixtures come from the real helper, see test_panel.py)
local H = dofile((arg[0]:match("^(.*)/") or ".") .. "/harness.lua")
local entry = H.start("panel.luau")
local json, replies, loaded, pluginDir = H.json, H.replies, H.loaded, H.pluginDir
local flushReads, hasText, clickText, screen, byKey = H.flushReads, H.hasText, H.clickText, H.screen, H.byKey

local ops = dofile(pluginDir .. "/lib/shortcut_ops.luau")

-- ------------------------------------------------------------------ pure rules
local limits = { max_id_bytes = 8, modifiers = { "mod", "shift", "ctrl", "alt", "super" }, pointer_keys = { "mouseleft", "wheelup" } }
for _, chord in ipairs({ "", "  ", "Mod+Shift+M", "ctrl+Alt+Delete", "XF86AudioMute", "Super+1" }) do
  assert(ops.checkChord(limits, chord) == nil, "valid: " .. chord)
end
for _, chord in ipairs({ "Mod", "Mod+Shift", "Mod+MouseLeft", "WheelUp", "Mod++K", "+K", "Mod+A+B", "Mod + K" }) do
  assert(ops.checkChord(limits, chord) ~= nil, "refused: " .. chord)
end
assert(ops.checkId(limits, "shortcut", "") ~= nil and ops.checkId(limits, "shortcut", "   ") ~= nil)
assert(ops.checkId(limits, "shortcut", "123456789") ~= nil and ops.checkId(limits, "shortcut", "12345678") == nil)

local rows = { { "a.b", { { "one", "Mod+1" }, { "two", "" } } } }
ops.apply(rows, { op = "set", name = "a.b", key = "one", value = "Mod+9" })
assert(rows[1][2][1][2] == "Mod+9")
ops.apply(rows, { op = "set", name = "a.b", key = "uno", value = "Mod+9", from_key = "one" })
assert(rows[1][2][1][1] == "two" and rows[1][2][2][1] == "uno", "a renamed row moves to the end")
ops.apply(rows, { op = "set", name = "c.d", key = "x", value = "" })
assert(#rows == 2 and ops.count(rows) == 3)
ops.apply(rows, { op = "remove", name = "c.d", key = "x" })
assert(#rows == 1, "the emptied application is dropped")
ops.apply(rows, { op = "remove", name = "a.b" })
assert(#rows == 0)

-- ------------------------------------------------------------------ the page
local DISCOVERED = { { app = "org.example.App", live = true, shortcuts = {
  { id = "push-to-talk", description = "Talk", trigger = "Mod+M", source = "stored", conflict = "none" },
  { id = "overlay", description = "", trigger = "", source = "none", conflict = "none" } } } }
replies["global-shortcuts"] = function() return true, json.encode({ ["global-shortcuts"] = DISCOVERED }) end

entry.onOpen()
flushReads()
local store = loaded[pluginDir .. "/lib/store.luau"]
clickText("Global shortcuts")
flushReads()
assert(hasText("No application shortcuts are set."), screen())
assert(store.meta.shortcuts.max_id_bytes == 256 and #store.meta.shortcuts.modifiers > 0)

-- the application dropdown offers what Umbriel knows, then Custom…
local appSelect = byKey("scnew:app:select")
assert(appSelect, screen())
assert(appSelect.props.options[1] == "Application…" and appSelect.props.options[2] == "org.example.App (running)"
  and appSelect.props.options[3] == "Custom…", json.encode(appSelect.props.options))
appSelect.props.onChange("1")
local idSelect = byKey("scnew:id:select")
assert(idSelect and idSelect.props.options[2] == "push-to-talk — Talk" and idSelect.props.options[3] == "overlay",
  json.encode(idSelect and idSelect.props.options))
idSelect.props.onChange("1")
H.input("^scnew:chord:").props.onChange("Mod+Shift+M")
clickText("Add")
assert(#store.mapOps == 1, "one op")
local op = store.mapOps[1]
assert(op.editor == "global_shortcuts" and op.name == "org.example.App" and op.key == "push-to-talk"
  and op.value == "Mod+Shift+M", json.encode(op))
assert(hasText("org.example.App") and hasText("push-to-talk") and hasText("running"), screen())

-- a bad key is refused with a message and nothing changes
H.input("^scadd%-org%.example%.App:chord:").props.onChange("Mod+MouseLeft")
byKey("scadd-org.example.App:id:select").props.onChange("1")  -- "overlay" (push-to-talk is taken)
clickText("Add")
assert(#store.mapOps == 1, "a refused chord changes nothing")

-- edit a key: the draft shows the check mark, Apply writes one op
local rowKey = "sc-org.example.App/push-to-talk"
H.input("^" .. rowKey:gsub("%p", "%%%0") .. ":").props.onChange("Mod+T")
assert(byKey(rowKey .. ":apply"), "the apply button shows while edited")
byKey(rowKey .. ":apply").props.onClick()
assert(#store.mapOps == 2 and store.mapRows("global_shortcuts")[1][2][1][2] == "Mod+T")

-- an empty key disables the shortcut
H.input("^" .. rowKey:gsub("%p", "%%%0") .. ":").props.onChange("")
byKey(rowKey .. ":apply").props.onClick()
assert(store.mapRows("global_shortcuts")[1][2][1][2] == "" and hasText("Disabled"), screen())

-- undo walks back, the change set carries the ops
store.undo()
assert(store.mapRows("global_shortcuts")[1][2][1][2] == "Mod+T")
store.undo(); store.undo()
assert(#store.mapRows("global_shortcuts") == 0 and #store.mapOps == 0)
store.redo(); store.redo()
local set = store.changeSet()
assert(#set.maps == 2 and set.maps[1].editor == "global_shortcuts", json.encode(set.maps))
assert(store.pendingCount() >= 2)

-- remove: one shortcut, then the whole application with a second click
store.shortcutRemove("org.example.App", "push-to-talk")
assert(#store.mapRows("global_shortcuts") == 0, "the emptied application is gone")
store.undo()
clickText("Remove")
clickText("Click again to remove")
assert(#store.mapRows("global_shortcuts") == 0)

-- the draft restores the ops
store.undo()
local drafts = loaded[pluginDir .. "/lib/drafts.luau"]
assert(drafts.save())
store.discardAll()
assert(#store.mapRows("global_shortcuts") == 0)
drafts.restore()
assert(#store.mapRows("global_shortcuts") == 1, "restored from the draft")

-- an old compositor: a readable note, typing stays possible
replies["global-shortcuts"] = function() return false, "Log out and back in to use the newly installed version." end
entry.onClose()
entry.onOpen()
flushReads()
flushReads()
assert(hasText("Log out and back in to use the newly installed version. You can still type application and shortcut IDs."), screen())

print("shortcuts ok")
