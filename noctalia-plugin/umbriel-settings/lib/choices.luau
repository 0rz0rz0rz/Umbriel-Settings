--!nonstrict
-- Choice lists of names the config defines (store.namedChoices), cached per store state.
local M = {}

-- Names the config defines, for choices: `base` first (curves: last), then (by kind) curve names (beziers, springs), effect
-- presets and pools ("effect"), pools only ("pool"), outputs ("output": entries plus `extra`, the connected
-- ones), scratchpad and workspace names, or the submaps keybinds use. Unsaved edits count, and so do curves,
-- presets and pools from include files (`state.included`). Cached until those lists can have changed.
local namedCache = {}
-- presets, pools and curves can also come from include files (as of the last read)
local function includedNames(store, add, eid)
  local included = store.state and store.state.included
  for _, name in ipairs(included and included[eid] or {}) do add(name) end
end
-- presets of the community shaders the draft includes (pages/shaders.luau fills store.shaderPresets), before a
-- save puts their files next to the config
local function shaderNames(store, add)
  local presets = store.shaderPresets
  if not presets then return end
  for _, fid in ipairs({ "include.files", "include.optional.files" }) do
    local entries = store.value(fid)
    for _, entry in ipairs(type(entries) == "table" and entries or {}) do
      for _, name in ipairs(presets[entry] or {}) do add(name) end
    end
  end
end
-- `only` = { field, value }: just the entries whose `field` equals `value` (effect presets of one kind)
local function entryNames(store, add, eid, field, only)
  for _, item in ipairs(store.entryItems(eid)) do
    if not only or (item.values and item.values[only[1]] == only[2]) then
      if field then add(item.values and item.values[field]) else add(item.name) end
    end
  end
  includedNames(store, add, eid)
end
-- named workspaces: [[workspace]] names and the names in each output's `workspaces = ["…"]` (TOML text)
local function workspaceNames(store, add)
  entryNames(store, add, "workspace", "name")
  for _, item in ipairs(store.entryItems("output")) do
    local text = item.values and item.values.workspaces
    if type(text) == "string" and string.match(text, "^%s*%[") then
      for name in string.gmatch(text, '"([^"]*)"') do add(name) end
    end
  end
end
function M.named(store, fullKind, base, extra)
  -- "effect:<kind>" = presets and pools of that kind (animation: presets only, pools can't animate);
  -- "workspace:quoted" = workspace names with all-digit ones quoted (`default_workspace`: 4 is a position, "4" a name)
  local kind, only = fullKind, nil
  local main, sub = string.match(fullKind, "^(%a+):(%a+)$")
  if main then kind, only = main, sub end
  local c = namedCache
  if c.serial ~= store.serial or c.state ~= store.state or c.entries ~= store.entries or c.maps ~= store.maps
     or c.keybinds ~= store.keybinds or c.entryOps ~= #store.entryOps or c.mapOps ~= #store.mapOps
     or c.shaders ~= store.shaderPresets then
    namedCache = { serial = store.serial, state = store.state, entries = store.entries, maps = store.maps, keybinds = store.keybinds,
                   entryOps = #store.entryOps, mapOps = #store.mapOps, shaders = store.shaderPresets, lists = {} }
  end
  local cached = namedCache.lists[fullKind]
  if cached and cached.base == base and cached.extra == extra then return cached.list end
  local list, seen = {}, {}
  local function add(name)
    if type(name) == "string" and not seen[name] and (name ~= "" or #list == 0) then
      seen[name] = true
      table.insert(list, name)
    end
  end
  if kind ~= "curve" then
    for _, choice in ipairs(base or {}) do add(choice) end
  end
  if kind == "curve" then
    for _, eid in ipairs({ "beziers", "springs" }) do
      for _, row in ipairs(store.mapRows(eid)) do add(row[1]) end
      includedNames(store, add, eid)
    end
    for _, choice in ipairs(base or {}) do add(choice) end  -- after the config's own: the built-ins are many
  elseif kind == "effect" then
    entryNames(store, add, "effect_preset", nil, only and { "kind", only })
    shaderNames(store, add)  -- the kind of a shader's presets is only known once it is in use
    if only ~= "animation" then entryNames(store, add, "effect_pool", nil, only and { "kind", only }) end
  elseif kind == "preset" then  -- presets only, as a pool lists them ("preset:<kind>": that kind)
    entryNames(store, add, "effect_preset", nil, only and { "kind", only })
    shaderNames(store, add)
  elseif kind == "pool" then
    entryNames(store, add, "effect_pool")
  elseif kind == "output" then
    entryNames(store, add, "output")
    for _, name in ipairs(extra or {}) do add(name) end
  elseif kind == "scratchpad" then
    entryNames(store, add, "scratchpad", "name")
  elseif kind == "column" then
    entryNames(store, add, "window_rule", "default_scrolling_column")
  elseif kind == "workspace" then
    workspaceNames(store, only == "quoted" and function(name)
      if type(name) == "string" and string.match(name, "^%d+$") then name = '"' .. name .. '"' end
      add(name)
    end or add)
  elseif kind == "submap" then
    for _, row in ipairs((store.keybinds or {}).rows or {}) do add(row.opts and row.opts.submap) end
  end
  namedCache.lists[fullKind] = { base = base, extra = extra, list = list }
  return list
end

return M
