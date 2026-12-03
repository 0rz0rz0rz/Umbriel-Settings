--!nonstrict
-- The list behind a **Choose…** button (route `sourcePicker`, `view.sourcePick = {source, title, onChosen}`): fonts,
-- input devices, keyboard models, GPU paths… from helper `list-choices` (ui/sourcepick.luau). A pick goes back.
local kit = require("../ui/kit.luau")
local sourcepick = require("../ui/sourcepick.luau")

local M = {}

function M.render(ctx)
  local pick, state = sourcepick.items(ctx)
  if not pick then
    return { header = { kit.header(ctx, "Choose") }, content = { kit.empty("Nothing to choose.") } }
  end
  local header = {
    kit.header(ctx, pick.title or "Choose"),
    kit.filterBox(ctx, "sourceQuery", { focus = true, placeholder = "Filter the list" }),
  }
  local content = {}
  if state.loading then return { header = header, content = { kit.loading() } } end
  if state.error then return { header = header, content = { kit.notice(state.error, "error", nil, "source-error") } } end
  local query = kit.filterText(ctx, "sourceQuery")
  local shown, matches = 0, 0
  for index, item in ipairs(state.items or {}) do
    if query == "" or kit.contains(item.label, query) or kit.contains(item.value, query)
       or kit.contains(item.detail or "", query) then
      matches = matches + 1
      if shown < kit.LIST_CAP then
        shown = shown + 1
        table.insert(content, kit.navRow({ key = "source-" .. index, title = item.label, subtitle = item.detail,
          trailing = "corner-down-left", onClick = function()
            ctx.view.sourcePick = nil
            ctx.back()  -- first: a pick may open another page (a MIME type goes on to the app list)
            pick.onChosen(item.value)
            ctx.render()
          end }))
      end
    end
  end
  if matches > shown then
    table.insert(content, kit.muted((matches - shown) .. " more: type to narrow the list."))
  end
  if matches == 0 then table.insert(content, kit.empty("Nothing matches.", "search")) end
  return { header = header, content = content }
end

return M
