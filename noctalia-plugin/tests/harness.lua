-- Mocked Noctalia API shared by panel_test.lua and app_test.lua (plain Lua, fixtures from the real helper).
-- H.start(entryFile, appOptions) loads an entry script; the returned table exposes the helpers.
local pluginDir, fixtureDir = arg[1], arg[2]
local H = { env = {}, clock = 1000, liveWaits = {}, held = {} }  -- clock: what noctalia.nowMs() returns (tests advance it)
H.settings = {}  -- shell config by dotted path: what noctalia.getSetting(path) returns

-- ------------------------------------------------------------------ JSON
local json = {}
local function encodeString(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
    return map[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end
function json.encode(value)
  local kind = type(value)
  if kind == "nil" then return "null" end
  if kind == "boolean" then return tostring(value) end
  if kind == "number" then
    if math.type(value) == "integer" then return tostring(value) end
    return string.format("%.17g", value)
  end
  if kind == "string" then return encodeString(value) end
  local count = 0
  for _ in pairs(value) do count = count + 1 end
  if count == #value then
    local parts = {}
    for _, item in ipairs(value) do table.insert(parts, json.encode(item)) end
    return "[" .. table.concat(parts, ",") .. "]"
  end
  local keys = {}
  for key in pairs(value) do table.insert(keys, tostring(key)) end
  table.sort(keys)
  local parts = {}
  for _, key in ipairs(keys) do table.insert(parts, encodeString(key) .. ":" .. json.encode(value[key])) end
  return "{" .. table.concat(parts, ",") .. "}"
end
function json.decode(text)
  local pos = 1
  local function ws() pos = text:find("[^ \t\r\n]", pos) or #text + 1 end
  local value
  local function str()
    local out, i = {}, pos + 1
    while true do
      local c = text:sub(i, i)
      if c == '"' then pos = i + 1; return table.concat(out) end
      if c == "\\" then
        local e = text:sub(i + 1, i + 1)
        if e == "u" then
          table.insert(out, utf8.char(tonumber(text:sub(i + 2, i + 5), 16)))
          i = i + 6
        else
          table.insert(out, ({ n = "\n", r = "\r", t = "\t", b = "\b", f = "\f" })[e] or e)
          i = i + 2
        end
      else
        table.insert(out, c)
        i = i + 1
      end
    end
  end
  function value()
    ws()
    local c = text:sub(pos, pos)
    if c == "{" then
      local result = {}
      pos = pos + 1; ws()
      if text:sub(pos, pos) == "}" then pos = pos + 1; return result end
      while true do
        ws(); local key = str(); ws(); pos = pos + 1
        result[key] = value(); ws()
        local sep = text:sub(pos, pos); pos = pos + 1
        if sep == "}" then return result end
      end
    elseif c == "[" then
      local result = {}
      pos = pos + 1; ws()
      if text:sub(pos, pos) == "]" then pos = pos + 1; return result end
      while true do
        table.insert(result, value()); ws()
        local sep = text:sub(pos, pos); pos = pos + 1
        if sep == "]" then return result end
      end
    elseif c == '"' then return str()
    elseif text:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif text:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif text:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil
    else
      local number = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
      pos = pos + #number
      return math.tointeger(tonumber(number)) or tonumber(number)
    end
  end
  local ok, result = pcall(value)
  if not ok then return nil, result end
  return result
end

local function readFile(path)
  local handle = io.open(path, "rb")
  if not handle then return nil end
  local data = handle:read("a")
  handle:close()
  return data
end

local fixtures = {}
for _, name in ipairs({ "meta", "search", "state", "desktop", "saved" }) do
  fixtures[name] = assert(readFile(fixtureDir .. "/" .. name .. ".json"), name)
end

-- ------------------------------------------------------------------ callback timing
-- Noctalia stops a plugin after repeated callbacks over 25 ms of CPU. Every callback the UI hands to the
-- mocked API is timed; nested callbacks (the mock runs helper replies synchronously) are subtracted from
-- the outer one, so each entry measures what Noctalia would see as one callback.
local timing = { max = 0, name = "none", count = 0, stack = {}, top = {} }
-- `name` may be a function (called only when the callback ranks), so the many UI handlers cost no string work.
local function timed(name, fn)
  return function(...)
    local frame = { start = os.clock(), nested = 0 }
    table.insert(timing.stack, frame)
    local results = table.pack(pcall(fn, ...))
    table.remove(timing.stack)
    local total = os.clock() - frame.start
    local own = total - frame.nested
    local parent = timing.stack[#timing.stack]
    if parent then parent.nested = parent.nested + total end
    timing.count = timing.count + 1
    local top = timing.top  -- the slowest few callbacks, each name once
    if own > timing.max or #top < 8 or own > top[#top].own then
      if type(name) == "function" then name = name() end
      if own > timing.max then timing.max, timing.name = own, name end
      for i = #top, 1, -1 do if top[i].name == name then table.remove(top, i) end end
      table.insert(top, { name = name, own = own })
      table.sort(top, function(a, b) return a.own > b.own end)
      while #top > 8 do table.remove(top) end
    end
    if not results[1] then error(results[2], 0) end
    return table.unpack(results, 2, results.n)
  end
end
-- Mocked API functions that are native in Noctalia (JSON): their time is not charged to the caller.
local function native(fn)
  return function(...)
    local parent = timing.stack[#timing.stack]
    local before = parent and parent.nested or 0
    local start = os.clock()
    local results = table.pack(fn(...))
    -- the elapsed time covers any callback timed inside (it already added itself to `nested`): replace, don't add
    if parent then parent.nested = before + (os.clock() - start) end
    return table.unpack(results, 1, results.n)
  end
end

-- ------------------------------------------------------------------ mocks
local tree
local files = {}
local calls = {}        -- helper commands in order: { command, request }
local replies = {}      -- command -> function(request) -> ok, data or error text
local reads = {}        -- pending readFileAsync callbacks
local notifications = {}
local frameTick = false

ui = {}
for _, kind in ipairs({ "column", "row", "scroll", "label", "input", "button", "select", "separator", "toggle",
                        "slider", "colorPicker", "glyph", "box", "spacer", "markdown", "image", "dragSource",
                        "dropZone" }) do
  ui[kind] = function(props, children)
    assert(type(props) == "table", "ui." .. kind .. " needs props")
    -- Noctalia disables a drag source or drop zone whose required props are missing, empty or too long.
    local function required(name, limit)
      local value = props[name]
      assert(type(value) == "string" and value ~= "" and #value <= limit, "ui." .. kind .. " needs a " .. name)
    end
    if kind == "dragSource" then required("dragType", 256); required("payload", 16384) end
    if kind == "dropZone" then
      required("value", 256); required("onDrop", 256)
      assert(type(props.accepts) == "table" and #props.accepts <= 16, "ui.dropZone needs accepts")
    end
    for key, value in pairs(props) do
      if type(value) == "function" and key:match("^on") then
        props[key] = timed(function() return kind .. "." .. key .. " " .. tostring(props.key or props.text or "") end, value)
      end
    end
    return { kind = kind, props = props, children = children or {} }
  end
end
-- Noctalia keeps a keyed slider across renders and applies a changed `value` with Slider::setValue, which
-- reports it through the slider's onValueChanged, i.e. the previous render's onChange, as if it was moved.
local function echoSliderValues(old, new)
  local before = {}
  local function collect(node)
    if node.kind == "slider" and node.props.key then before[node.props.key] = node end
    for _, child in ipairs(node.children or {}) do collect(child) end
  end
  if old then collect(old) end
  local function visit(node)
    local previous = node.kind == "slider" and before[node.props.key]
    if previous and previous.props.value ~= node.props.value and node.props.value ~= nil and previous.props.onChange then
      previous.props.onChange(tostring(node.props.value))
    end
    for _, child in ipairs(node.children or {}) do visit(child) end
  end
  visit(new)
end

panel = {
  render = native(function(value)  -- Noctalia's own work (the slider echo is its native behavior)
    local old = tree
    tree = value
    echoSliderValues(old, value)
  end),
  close = function() end,
  setNeedsFrameTick = function(value) frameTick = value end,
  openContextMenu = function() return true end,
}

noctalia = {
  pluginDir = function() return pluginDir end,
  pluginDataDir = function() return "/data" end,
  mkdirAll = function() return true end,
  writeFile = function(path, content) files[path] = content; return true end,
  readFile = function(path) return files[path] end,
  fileExists = function(path) return files[path] ~= nil end,
  removeFile = function(path) files[path] = nil; return true end,
  notify = function(_, body) table.insert(notifications, body) end,
  getColor = function() return "#336699" end,
  nowMs = function() return H.clock end,
  copyToClipboard = function(text, mime) H.clipboard = { text = text, mime = mime }; return true end,
  getenv = function(name) return H.env[name] end,
  getSetting = function(path) return H.settings[path] end,
  fuzzyScore = function(query, text) return text:lower():find(query:lower(), 1, true) and 10 or 1 end,
  appIconPath = function() return nil end,
  json = { encode = native(json.encode), decode = native(json.decode) },
  string = { trim = function(value) return (value:gsub("^%s+", ""):gsub("%s+$", "")) end },
  state = { set = function() end },
  readFileAsync = function(path, callback)
    table.insert(reads, { path = path, callback = timed("readFileAsync " .. path, callback) })
    return true
  end,
  runAsync = function(argv, callback)
    assert(argv[1] == "python3" and argv[3] == pluginDir .. "/umbriel_settings.py", "helper argv")
    local running = #H.liveWaits  -- like Noctalia (kMaxAsyncCommandsPerHost): 8 unanswered commands at most
    for _, waiting in pairs(H.held) do running = running + #waiting end
    if running >= 8 then return false end
    assert(string.match(argv[2], "^%-Xpycache_prefix=.+/pycache$"), "bytecode goes to the data dir")
    local command, requestPath, responsePath = argv[4], argv[6], argv[8]
    local request = json.decode(files[requestPath])
    table.insert(calls, { command = command, request = request })
    if command == "wait-live" and not replies[command] then  -- a long poll: answered by H.liveChange
      H.liveWaits[#H.liveWaits + 1] = { request = request, responsePath = responsePath, callback = callback }
      return true
    end
    if H.held[command] then  -- answered later by H.release(command)
      table.insert(H.held[command], function() return argv, callback end)
      return true
    end
    local reply = replies[command] or function() return true, "{}" end
    local ok, data, code = reply(request)  -- a failing reply may name its code, like the helper's HelperError
    if ok then files[responsePath] = data end
    timed("runAsync " .. command, callback)({ exitCode = 0, stdout = ok and '{"ok":true}'
               or json.encode({ ok = false, error = data, code = code }), stderr = "", timedOut = false })
    return true
  end,
}

-- Lexical relative require with a private global environment per module, like Noctalia.
local loaded = {}
local function makeRequire(dir)
  return function(path)
    assert(path:match("^%.%.?/.*%.luau$"), "relative .luau require: " .. path)
    local full = dir .. "/" .. path
    repeat local before = full; full = full:gsub("/%./", "/") until full == before
    repeat local before = full; full = full:gsub("/[^/]+/%.%./", "/", 1) until full == before
    if loaded[full] == nil then
      local env = setmetatable({}, { __index = _G })
      env.require = makeRequire(full:match("^(.*)/[^/]+$"))
      loaded[full] = assert(loadfile(full, "t", env))()
    end
    return loaded[full]
  end
end
local entry = setmetatable({}, { __index = _G })
entry.require = makeRequire(pluginDir)
function H.start(name, app)
  entry.APP = app
  assert(loadfile(pluginDir .. "/" .. name, "t", entry))()
  for _, global in ipairs({ "onOpen", "onClose", "onFrameTick", "onKey", "onDrop", "onExternalChange", "onConfigChanged",
                          "onExit" }) do
    if type(rawget(entry, global)) == "function" then entry[global] = timed(global, rawget(entry, global)) end
  end
  return entry
end

replies.meta = function() return true, json.encode({ meta = "/data/cache/meta.json", search = "/data/cache/search.json" }) end
replies.read = function() return true, fixtures.state end
replies.desktop = function() return true, fixtures.desktop end

-- Completes queued async reads; fixture paths map to fixture files, other paths to written files.
local function flushReads()
  while #reads > 0 do
    local item = table.remove(reads, 1)
    local content = files[item.path]
    if item.path == "/data/cache/meta.json" then content = fixtures.meta end
    if item.path == "/data/cache/search.json" then content = fixtures.search end
    if content then item.callback(content, nil) else item.callback(nil, "missing " .. item.path) end
  end
  if frameTick then entry.onFrameTick(16) end
end

-- ------------------------------------------------------------------ tree helpers
local function walk(node, visit)
  if visit(node) then return node end
  for _, child in ipairs(node.children or {}) do
    local found = walk(child, visit)
    if found then return found end
  end
end
local function texts(node)
  local out = {}
  walk(node, function(n) if n.props.text then table.insert(out, n.props.text) end end)
  return table.concat(out, " | ")
end
-- The screen's text for a failure message, cut short (check.py cuts long lines anyway).
local SHOWN = 600
local function shown(node)
  local text = texts(node)
  return #text <= SHOWN and text or (string.sub(text, 1, SHOWN) .. " … (+" .. (#text - SHOWN) .. " chars)")
end
local function hasText(text)
  return walk(tree, function(n) return n.props.text == text end) ~= nil
end
local function find(kind, predicate, message)
  local node = walk(tree, function(n) return n.kind == kind and predicate(n) end)
  assert(node, (message or ("no " .. kind)) .. "\nScreen: " .. shown(tree))
  return node
end
local function clickText(text)
  local node = walk(tree, function(n)
    return n.props.onClick and walk(n, function(c) return c.props.text == text end) ~= nil
  end)
  assert(node, "nothing clickable shows " .. text .. "\nScreen: " .. shown(tree))
  node.props.onClick()
  flushReads()
end
-- The keybind list shows shortcuts as key caps: open the row of the shortcut whose key is `key`.
local function clickShortcut(key)
  local suffix = "-" .. key
  local node = walk(tree, function(n)
    local k = tostring(n.props.key or "")
    return n.props.onClick and k:match("^kb%-%d+%-") and k:sub(-#suffix) == suffix
  end)
  assert(node, "no shortcut row for " .. key .. "\nScreen: " .. shown(tree))
  node.props.onClick()
  flushReads()
end
local function lastCall(command)
  for i = #calls, 1, -1 do if calls[i].command == command then return calls[i] end end
end

local function screen() return shown(tree) end
-- All of the screen's text, for searching it.
function H.fullScreen() return texts(tree) end

-- Holds the calls of `command` until H.release(command) answers them (with `replies`, as usual); calls made
-- meanwhile wait for the next release. H.release(command, true) also stops holding.
function H.hold(command) H.held[command] = H.held[command] or {} end
function H.release(command, stop)
  local waiting = H.held[command] or {}
  H.held[command] = not stop and {} or nil
  local saved = H.held[command]
  H.held[command] = nil  -- the answers below go through
  for _, call in ipairs(waiting) do
    local argv, callback = call()
    noctalia.runAsync(argv, function(result)
      H.held[command] = saved  -- what the answer asks next is held again
      callback(result)
    end)
  end
  H.held[command] = saved
  H.flushReads()
  return #waiting
end

-- Answers the pending `wait-live` long polls as Umbriel would when `event` changes (nil: they time out).
function H.liveChange(event)
  local waits = H.liveWaits
  H.liveWaits = {}
  for _, wait in ipairs(waits) do
    files[wait.responsePath] = event and json.encode({ event = event }) or "{}"
    timed("runAsync wait-live", wait.callback)({ exitCode = 0, stdout = '{"ok":true}', stderr = "", timedOut = false })
  end
  H.flushReads()  -- the replies, and what a change asks for
  return #waits
end
H.json, H.fixtures, H.files, H.calls, H.replies, H.loaded, H.pluginDir = json, fixtures, files, calls, replies, loaded, pluginDir
H.flushReads, H.texts, H.hasText, H.find, H.clickText, H.lastCall, H.screen =
  flushReads, texts, hasText, find, clickText, lastCall, screen
H.tree = function() return tree end
H.notifications = notifications  -- bodies of noctalia.notify, in order
H.walk = walk
H.clickShortcut = clickShortcut
-- The input whose key matches the Lua pattern, e.g. H.input("^search:").
function H.input(pattern)
  return find("input", function(n) return tostring(n.props.key):match(pattern) end, "no input " .. pattern)
end
-- Advances the clock by `ms` and runs one frame tick if the panel asked for one; returns whether it did.
function H.tick(ms)
  H.clock = H.clock + (ms or 16)
  if not frameTick then return false end
  entry.onFrameTick(16)
  return true
end
-- The node keyed `key`, or nil.
function H.byKey(key) return walk(tree, function(n) return n.props.key == key end) end
-- Ctrl+F and an empty search: Home, as after opening.
function H.goHome()
  entry.onKey("ctrl+f", true)
  H.input("^search:").props.onChange("")
end
-- Drops the drag source keyed `sourceKey` on the zone keyed `zoneKey`, like a completed pointer drag:
-- Noctalia calls the global the zone names with (payload, value) when the zone accepts the source's type.
function H.drag(sourceKey, zoneKey)
  local source = find("dragSource", function(n) return n.props.key == sourceKey end, "no drag source " .. sourceKey)
  local zone = find("dropZone", function(n) return n.props.key == zoneKey end, "no drop zone " .. zoneKey)
  local accepted = false
  for _, kind in ipairs(zone.props.accepts) do if kind == source.props.dragType then accepted = true end end
  assert(accepted, zoneKey .. " does not accept " .. source.props.dragType)
  -- Noctalia finds a zone by hit testing (the node under the pointer, then its ancestors) unless it has a
  -- hitSlop; a drag source's input area covers its subtree, so a zone inside one is only found with a hitSlop.
  local function inside(node, target, sourceAbove)
    if node == target then return sourceAbove end
    for _, child in ipairs(node.children or {}) do
      local found = inside(child, target, sourceAbove or node.kind == "dragSource")
      if found ~= nil then return found end
    end
    return nil
  end
  assert(not inside(tree, zone, false) or (tonumber(zone.props.hitSlop) or 0) > 0,
    zoneKey .. " sits inside a drag source without a hitSlop: Noctalia never hits it")
  entry[zone.props.onDrop](source.props.payload, zone.props.value)
  flushReads()
end
-- Moves a slider like the pointer does: changes, then releases.
function H.slide(node, value)
  node.props.onChange(tostring(value))
  node.props.onDragEnd()
end
H.timing = timing
-- Prints the slowest callback; fails when it exceeds `limit` seconds of CPU.
function H.checkBudget(label, limit)
  print(string.format("%s: %d callbacks, slowest %.1f ms (%s)", label, timing.count, timing.max * 1000, timing.name))
  for _, entry in ipairs(timing.top) do print(string.format("  %6.1f ms  %s", entry.own * 1000, entry.name)) end
  assert(timing.max <= limit, string.format("%s over the %.0f ms callback budget: %.1f ms in %s",
    label, limit * 1000, timing.max * 1000, timing.name))
end
return H
