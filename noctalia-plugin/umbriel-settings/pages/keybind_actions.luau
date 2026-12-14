--!nonstrict
-- The keybind action catalog: describing and running actions, argument help and pickers, and the searchable
-- action picker page (route `actions`).
local kit = require("../ui/kit.luau")

local M = {}

-- Why "Run now" refuses an action (same rules as the helper's `run_block_reason`), or nil.
local function blockReason(meta, action)
  local words = {}
  -- quotes are dropped like `umbriel msg` gets the words, so a quoted action isn't let through
  local plain = string.gsub(action or "", "[\"']", "")
  for word in string.gmatch(plain, "%S+") do table.insert(words, word) end
  if #words == 0 then return "Enter an action first" end
  local blocked = meta.actions.blocked or { heads = {}, spawn = {} }
  local head, rest = words[1], table.concat(words, " ", 2)
  if blocked.heads[head] then return blocked.heads[head] end
  if head == "submap" and rest ~= "reset" then return blocked.submap end
  if head == "spawn" or head == "spawn-floating" then
    for phrase, reason in pairs(blocked.spawn) do
      if string.find(rest, phrase, 1, true) then return reason end
    end
  end
  return nil
end

function M.runButton(ctx, action)
  local reason = blockReason(ctx.store.meta, action)
  local view = ctx.view
  return kit.confirmButton(ctx, { key = "kb-run", text = view.kbRunning and "Running…" or "Run now",
                                  armedText = "Click again to run", glyph = "player-play", controlSize = "sm",
                                  enabled = reason == nil and not view.kbRunning,
                                  tooltip = reason or "Send this action to Umbriel once, to see what it does" },
    function()
      view.kbRunning = true
      ctx.render()
      ctx.helper.call("run-action", { action = action }, function(err)
        view.kbRunning = false
        if err then ctx.flash(err.error, "error") else ctx.flash("Sent “" .. action .. "” to Umbriel.", "info") end
        ctx.render()
      end)
    end)
end

-- The words of a template that are neither placeholders nor optional (`[…]`), in order, and whether a required
-- placeholder comes last: `workspace-switch --index <position> [--output <output>]` → { "--index" }, true.
local function templateLiterals(template)
  local words, depth, endsInPlaceholder = {}, 0, false
  local head = true
  for token in string.gmatch(template or "", "%S+") do
    local opens = select(2, string.gsub(token, "%[", ""))
    if head then
      head = false
    elseif depth == 0 and opens == 0 then
      if string.match(token, "^<.*>$") then endsInPlaceholder = true else
        table.insert(words, token)
        endsInPlaceholder = false
      end
    end
    depth = depth + opens - select(2, string.gsub(token, "%]", ""))
  end
  return words, endsInPlaceholder
end

-- What picking a template writes: its head and fixed words; a trailing space when an argument is still needed.
local function reduceTemplate(text)
  local head = string.match(text, "^(%S+)")
  if not head or not string.find(text, "[<%[]") then return text end
  local words, open = templateLiterals(text)
  return head .. (#words > 0 and " " .. table.concat(words, " ") or "") .. (open and " " or "")
end

-- Action templates by full text and by first word, built once per meta: the list describes every row
-- on every render, and scanning all actions per row is the costliest loop on a large config. One head can have
-- several forms (`workspace-switch <workspace>`, `… --index <position>`): the one whose fixed words the action
-- has, the most of them, wins; else the first.
local actionIndex = { meta = nil, exact = {}, head = {} }
function M.describe(meta, action)
  if actionIndex.meta ~= meta then
    actionIndex = { meta = meta, exact = {}, head = {} }
    for _, category in ipairs(meta.actions.categories) do
      for _, item in ipairs(category[2]) do
        local head = string.match(item[1], "^(%S+)")
        if actionIndex.exact[item[1]] == nil then actionIndex.exact[item[1]] = item end
        if head then
          actionIndex.head[head] = actionIndex.head[head] or {}
          table.insert(actionIndex.head[head], { item = item, words = (templateLiterals(item[1])) })
        end
      end
    end
  end
  local item = actionIndex.exact[action or ""]
  local forms = not item and actionIndex.head[string.match(action or "", "^(%S+)") or ""]
  if forms then
    item = forms[1].item
    if #forms > 1 then
      local has, best = {}, -1
      for word in string.gmatch(action, "%S+") do has[word] = true end
      for _, form in ipairs(forms) do
        local matched = 0
        for _, word in ipairs(form.words) do
          if has[word] then matched = matched + 1 else matched = -1; break end
        end
        if matched > best then item, best = form.item, matched end
      end
    end
  end
  if item then return item[2], item[1] end
  return nil, nil
end

function M.argHelp(meta, template)
  local lines = {}
  for name in string.gmatch(template or "", "<([%w_.-]+)>") do
    local help = meta.actions.args[name] or meta.actions.args[string.gsub(name, "%.%.%.$", "")]
    if help then table.insert(lines, "<" .. name .. ">: " .. help) end
  end
  return table.concat(lines, "\n")
end

-- Choices for an action's arguments, by their placeholders in the catalog template: names the config defines
-- (and the connected outputs), workspace numbers, the anchors. Base lists are module constants so the store's
-- cache can keep them.
local EFFECT_OFF, SUBMAP_RESET = { "off" }, { "reset" }
local WORKSPACE_NUMBERS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" }
local function argumentKind(meta, head, placeholder)
  if placeholder == "output" or placeholder == "destination" then return "output" end
  if placeholder == "workspace" then return "workspace" end  -- names; positions are the `--index <position>` form
  if placeholder == "position" then return "fixed", WORKSPACE_NUMBERS end
  if placeholder == "pool" or placeholder == "scratchpad" then return placeholder end
  if placeholder == "anchor" then return "fixed", meta.actions.anchors end
  if placeholder == "name" and head == "submap" then return "submap", SUBMAP_RESET end
  if placeholder == "name" and string.match(head, "^effect%-") then
    return "effect", string.match(head, "%-set$") and EFFECT_OFF or nil
  end
  return nil
end

-- The arguments a template takes, in order: { name, flag } (`flag` = "--output" for `[--output <output>]`).
local function templateArguments(template)
  local list, flag = {}, nil
  local head = true
  for token in string.gmatch(template or "", "%S+") do
    if head then
      head = false
    else
      local bare = string.gsub(string.gsub(token, "^%[+", ""), "%]+$", "")
      if string.match(bare, "^%-%-") then
        flag = bare
      else
        local name = string.match(bare, "^<([%w.-]+)>$")
        if name then table.insert(list, { name = name, flag = flag }) end
        flag = nil
      end
    end
  end
  return list
end

-- flags that take no value (workspace selectors)
local SWITCHES = { ["--create"] = true, ["--pull"] = true, ["--all"] = true }

-- The action's words after its head, as positional values and `--flag value` pairs, and where each sits.
local function actionWords(action)
  local words = {}
  for word in string.gmatch(action or "", "%S+") do table.insert(words, word) end
  local positional, flags, at = {}, {}, {}
  local i = 2
  while i <= #words do
    if SWITCHES[words[i]] then
      flags[words[i]] = { value = true }
      i = i + 1
    elseif string.match(words[i], "^%-%-") then
      flags[words[i]] = { value = words[i + 1], at = i + 1 }
      i = i + 2
    else
      table.insert(positional, words[i])
      table.insert(at, i)
      i = i + 1
    end
  end
  return words, positional, flags, at
end

local function argumentSelect(ctx, key, label, known, current, enabled, onPick)
  local choices, options, selected = known, { "Choose " .. label .. "…" }, 0
  for i, choice in ipairs(choices) do
    table.insert(options, choice)
    if choice == current then selected = i end
  end
  if current and selected == 0 then  -- a name the config doesn't define (yet) is still shown as chosen
    choices = { table.unpack(known) }
    table.insert(choices, current)
    table.insert(options, current .. " (not defined here)")
    selected = #choices
  end
  return kit.optionRow(key, "<" .. label .. ">", ui.select({
    key = key .. "-select", options = options, selectedIndex = selected, width = 220, controlSize = "sm",
    enabled = enabled, onChange = function(value)
      local choice = choices[tonumber(value) or 0]
      if choice then onPick(choice) end
    end }))
end

-- Since Umbriel 1.0 a bare number picks the workspace with that name, not that position: when no workspace has
-- the name, a notice offers the `--index` form (`--create`/`--pull` go, they only work with a name).
local function bareNumberHint(rows, ctx, words, current, at, known, enabled, onPick)
  if not current or not string.match(current, "^%d+$") then return end
  for _, name in ipairs(known) do
    if name == current then return end
  end
  table.insert(rows, kit.notice("“" .. current .. "” picks the workspace named " .. current
    .. ". For the workspace at that position, use --index " .. current .. ".", "warning", nil, "kb-arg-bare-number"))
  table.insert(rows, ui.row({ key = "kb-arg-index-row" }, {
    ui.button({ key = "kb-arg-use-index", text = "Use --index " .. current, glyph = "hash", controlSize = "sm",
      variant = "outline", enabled = enabled, onClick = function()
        local next = {}
        for i, word in ipairs(words) do
          if i == at then
            table.insert(next, "--index")
            table.insert(next, word)
          elseif word ~= "--create" and word ~= "--pull" then
            table.insert(next, word)
          end
        end
        onPick(table.concat(next, " "))
      end }),
  }))
end

-- Selects that fill in the action's arguments (the rest of the action stays), a list of rows; empty when there
-- is nothing to offer. `spawn <cmd...>` gets a button for the installed apps instead.
function M.argumentPicker(ctx, action, template, enabled, onPick)
  local meta = ctx.store.meta
  local head = string.match(template or "", "^(%S+)")
  local rows = {}
  local words, positional, flags, at = actionWords(action)
  local index = 0
  for _, argument in ipairs(templateArguments(template)) do
    local name, flag = argument.name, argument.flag
    if not flag then index = index + 1 end
    local position = index
    if name == "cmd..." and head then
      table.insert(rows, kit.optionRow("kb-arg-cmd", "<cmd...>", ui.button({
        key = "kb-arg-cmd-apps", text = "Choose an app…", glyph = "apps", controlSize = "sm", variant = "outline",
        enabled = enabled, tooltip = "Fills in the command of an installed app", onClick = function()
          local view = ctx.view
          view.pick, view.appQuery = { options = { title = "Choose a program to start", start = "~", command = true },
            onChosen = function(command) onPick(head .. " " .. command) end }, ""
          ctx.go({ name = "appPicker", kind = "command", target = head })
        end })))
    else
      local kind, base = argumentKind(meta, head or "", name)
      if kind then
        local known = kind == "fixed" and (base or {})
          or ctx.store.namedChoices(kind, base, kind == "output" and ctx.liveOutputs() or nil)
        local current
        if flag then current = flags[flag] and flags[flag].value else
          current = positional[position]
          if current and string.match(current, "^%-") then current = nil end
        end
        if #known > 0 then
          table.insert(rows, argumentSelect(ctx, "kb-arg-" .. (flag and flag:sub(3) or name), name, known, current,
            enabled, function(choice)
              local next = { table.unpack(words) }
              if flag then
                if flags[flag] and flags[flag].at then
                  next[flags[flag].at] = choice
                else
                  table.insert(next, flag)
                  table.insert(next, choice)
                end
              elseif positional[position] then
                next[at[position]] = choice
              else  -- the next positional goes after the ones there are (before any flags)
                table.insert(next, (at[#at] or 1) + 1, choice)
              end
              onPick(table.concat(next, " "))
            end))
        end
        if name == "workspace" and not flag then
          bareNumberHint(rows, ctx, words, positional[position], at[position], known, enabled, onPick)
        end
      end
    end
  end
  return rows
end

local ACTION_MATCHES = 60  -- search results listed at most

function M.pickerPage(ctx, route)
  local store, view = ctx.store, ctx.view
  local header = { kit.header(ctx, "Choose an action", "Pick a template, then fill in any <argument>") ,
    kit.filterBox(ctx, "actQuery", { focus = true, placeholder = "Search actions" }) }
  local function choose(template)
    if route.onChosen then  -- a setting that holds an action (hot corners)
      view.actQuery = ""
      ctx.back()
      route.onChosen(reduceTemplate(template))
      return
    end
    local row = route.target and store.keybinds.rows[route.target] or view.kbNew
    if row then
      row.action = reduceTemplate(template)
      if route.target then store.keybindsChanged() end
    end
    ctx.bump("kbaction")
    view.actQuery = ""
    ctx.back()
  end
  local content = {}
  local query = kit.filterText(ctx, "actQuery")
  local shown = 0
  for _, category in ipairs(store.meta.actions.categories) do
    local name = category[1]
    local open = query ~= "" or view.actOpen == name
    local items = {}
    for index, item in ipairs(category[2]) do
      if query == "" or kit.contains(item[1] .. " " .. item[2], query) then
        if shown < ACTION_MATCHES or query == "" then
          table.insert(items, kit.navRow({ key = "act-" .. name .. "-" .. index, title = item[1], subtitle = item[2],
            trailing = "check", onClick = function() choose(item[1]) end }))
          shown = shown + 1
        end
      end
    end
    if #items > 0 then
      table.insert(content, kit.navRow({ key = "cat-" .. name, title = name, subtitle = kit.plural(#category[2], "action"),
        bold = true, trailing = open and "chevron-up" or "chevron-down", fill = "surface_container_high",
        onClick = function() view.actOpen = view.actOpen ~= name and name or nil; ctx.render() end }))
      if open then for _, item in ipairs(items) do table.insert(content, item) end end
    end
  end
  if #content == 0 then table.insert(content, kit.empty("No action matches. You can also type any action by hand.")) end
  return { header = header, content = content }
end

return M
