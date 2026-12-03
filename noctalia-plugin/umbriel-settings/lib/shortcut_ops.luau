--!nonstrict
-- Operations on the application shortcut rows ({ application, { { shortcut id, chord }, ... } }), the Luau side of
-- `umbriel_core/shortcuts.py`: the store replays them for undo, drafts and after a save.
local M = {}

local function find(rows, application)
  for index, row in ipairs(rows) do
    if row[1] == application then return index, row end
  end
  return nil, nil
end

-- `set { name = application, key = shortcut id, value = chord, from_key? }` adds or changes a shortcut (from_key:
-- the id it had, a rename inside the application); `remove { name, key? }` drops one shortcut, or the application.
function M.apply(rows, op)
  local index, row = find(rows, op.name)
  if op.op == "set" then
    if not row then
      row = { op.name, {} }
      table.insert(rows, row)
    end
    local old = op.from_key or op.key
    for position, item in ipairs(row[2]) do
      if item[1] == old then
        if old == op.key then
          item[2] = op.value
          return
        end
        table.remove(row[2], position)  -- like the core: a renamed row is re-added at the end
        break
      end
    end
    table.insert(row[2], { op.key, op.value })
    return
  end
  if not row then return end
  if op.key == nil then
    table.remove(rows, index)
    return
  end
  for position, item in ipairs(row[2]) do
    if item[1] == op.key then
      table.remove(row[2], position)
      break
    end
  end
  if #row[2] == 0 then table.remove(rows, index) end
end

-- The message for an ID or chord Umbriel would refuse, nil when it is fine (the rules of `shortcuts.py`, from
-- `meta.shortcuts`; the helper checks again on save).
function M.checkId(limits, kind, text)
  if noctalia.string.trim(text or "") == "" then return "Enter the " .. kind .. " ID." end
  if #text > (limits.max_id_bytes or 256) then
    return "The " .. kind .. " ID can be at most " .. tostring(limits.max_id_bytes or 256) .. " bytes."
  end
  return nil
end

function M.checkChord(limits, chord)
  chord = noctalia.string.trim(chord or "")
  if chord == "" then return nil end
  if string.find(chord, "%s") then return "Write the key like Mod+Shift+M, without spaces." end
  local modifiers, pointer = {}, {}
  for _, name in ipairs(limits.modifiers or {}) do modifiers[name] = true end
  for _, name in ipairs(limits.pointer_keys or {}) do pointer[name] = true end
  local keys = {}
  for part in string.gmatch(chord .. "+", "([^+]*)%+") do
    if part == "" then return "Write the key like Mod+Shift+M." end
    if not modifiers[string.lower(part)] then table.insert(keys, part) end
  end
  if #keys == 0 then return "Add a key to the modifiers, like Mod+Shift+M." end
  if #keys > 1 then return "Use modifiers plus one key." end
  if pointer[string.lower(keys[1])] then return "Mouse buttons and the wheel can't trigger an application shortcut." end
  return nil
end

-- How many shortcuts the rows hold.
function M.count(rows)
  local count = 0
  for _, row in ipairs(rows) do count = count + #row[2] end
  return count
end

return M
