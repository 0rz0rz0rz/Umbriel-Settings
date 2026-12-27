--!nonstrict
-- An include file opened with “Open here” (ctx.openConfig, view.includeParent) shows only the pages and settings it
-- has; `parent.all` turns that off, to add others to it.
local search = require("./search.luau")

local M = {}

-- The view.includeParent record while the open file is that include file, else nil.
function M.parent(ctx)
  local parent, state = ctx.view.includeParent, ctx.store.state
  return parent and state and parent.child == state.path and parent or nil
end

local function hasRows(store, page)
  if page.kind == "keybinds" then return #store.keybinds.rows > 0 or #store.state.keybinds.other > 0 end
  for _, eid in ipairs(page.editors or {}) do if #store.entryItems(eid) > 0 then return true end end
  for _, eid in ipairs(page.maps or {}) do if #store.mapRows(eid) > 0 then return true end end
  return false
end

-- What to show: { pages = { name -> true }, fields = { id -> true } }, or nil for everything. It only grows while the
-- file is open, so a setting that is reset or a last shortcut that is deleted doesn't take its page away.
function M.current(ctx)
  local parent, store = M.parent(ctx), ctx.store
  if not parent or not store.meta then return nil end
  local part = parent.part or { pages = {}, fields = {} }
  if part.serial ~= store.serial or part.state ~= store.state then
    part.serial, part.state = store.serial, store.state
    for name, page in pairs(store.meta.pages) do
      if page.kind == "form" then
        for _, group in ipairs(page.groups) do
          for _, fid in ipairs(group.fields) do
            local _, set = store.value(fid)
            if set or store.isChanged(fid) or store.inherited(fid) then
              part.pages[name], part.fields[fid] = true, true
            end
          end
        end
      elseif hasRows(store, page) then
        part.pages[name] = true
      end
    end
    if not parent.part and next(part.pages) == nil then parent.all = true end  -- an empty file: nothing to narrow to
    parent.part = part
  end
  return not parent.all and next(part.pages) ~= nil and part or nil
end

function M.showAll(ctx, all)
  local parent = M.parent(ctx)
  if parent then parent.all = all end
  ctx.render()
end

-- meta.nav with only the sections and pages to show.
function M.nav(ctx)
  local nav, part = ctx.store.meta.nav, M.current(ctx)
  if not part then return nav end
  local result = {}
  for _, section in ipairs(nav) do
    local pages = {}
    for _, name in ipairs(section.pages) do if part.pages[name] then table.insert(pages, name) end end
    if #pages > 0 then table.insert(result, { title = section.title, pages = pages }) end
  end
  return result
end

-- A form page's groups with only the settings to show.
function M.groups(ctx, groups)
  local part = M.current(ctx)
  if not part then return groups end
  local result = {}
  for _, group in ipairs(groups) do
    local fields = {}
    for _, fid in ipairs(group.fields) do if part.fields[fid] then table.insert(fields, fid) end end
    if #fields > 0 then
      local copy = {}
      for key, value in pairs(group) do copy[key] = value end
      copy.fields = fields
      table.insert(result, copy)
    end
  end
  return result
end

-- Filter for search.run: pages and settings to find (entries and shortcuts are always the open file's own).
function M.searchFilter(ctx)
  local part, meta = M.current(ctx), ctx.store.meta
  if not part then return nil end
  return function(kind, id)
    if kind == "page" then return part.pages[id] == true end
    local where = search.locate(meta, id)
    if where and where.editor then return part.pages[where.page] == true end
    return part.fields[id] == true
  end
end

return M
