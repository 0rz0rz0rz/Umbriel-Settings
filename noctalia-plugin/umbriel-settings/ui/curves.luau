--!nonstrict
-- Animation curve previews for the Animation curves page: Umbriel's own maths (src/core/animation.cpp) for Bézier
-- curves and springs, a bar graph of position over time, and a play stage that runs on frame ticks while it plays.
local kit = require("./kit.luau")

local M = {}

local NUMBER = "[-+]?%d*%.?%d+"
local BARS, BAR_W, GRAPH_H = 20, 4, 30
local TRACK, DOT, OVER = 240, 14, 72  -- the track's start-to-target length, the dot, room for overshoot
local SQUARE = 40  -- side of the square at 1.0
local HOLD_MS = 400  -- the stage keeps the end state this long before the frame ticks stop
local SLOW = 4
M.DEFAULT_MS = 250  -- Umbriel's animation.duration_ms
M.GRAPH_CAP = 24  -- curves per list with a graph: every frame of a preview redraws them all

-- A curve from a map row's text: "[x1, y1, x2, y2]" or bare numbers for a Bézier; "{ damping = d, stiffness = s }",
-- "damping = d, stiffness = s" or "d, s" for a spring. nil when the text isn't one (yet).
function M.parse(eid, text)
  if type(text) ~= "string" then return nil end
  if eid == "beziers" then
    local n = {}
    for part in string.gmatch(text, NUMBER) do n[#n + 1] = tonumber(part) end
    if #n ~= 4 then return nil end
    return { kind = "bezier", x1 = n[1], y1 = n[2], x2 = n[3], y2 = n[4] }
  elseif eid == "springs" then
    local damping = string.match(text, "damping%s*=%s*(" .. NUMBER .. ")")
    local stiffness = string.match(text, "stiffness%s*=%s*(" .. NUMBER .. ")")
    if not damping and not stiffness then
      damping, stiffness = string.match(text, "^[%s{]*(" .. NUMBER .. ")%s*[,%s]%s*(" .. NUMBER .. ")[%s}]*$")
    end
    damping, stiffness = tonumber(damping), tonumber(stiffness)
    if not damping or not stiffness or damping < 0.01 or damping > 5 or stiffness < 1 or stiffness > 10000 then
      return nil
    end
    return { kind = "spring", damping = damping, stiffness = stiffness }
  end
  return nil
end

-- solveCubicBezier: y at time x, Newton steps then bisection.
function M.bezier(c, x)
  local x1 = math.min(math.max(c.x1, 0), 1)
  local x2 = math.min(math.max(c.x2, 0), 1)
  local cx = 3 * x1
  local bx = 3 * (x2 - x1) - cx
  local ax = 1 - cx - bx
  local cy = 3 * c.y1
  local by = 3 * (c.y2 - c.y1) - cy
  local ay = 1 - cy - by
  local function evalX(t) return ((ax * t + bx) * t + cx) * t end
  local function evalY(t) return ((ay * t + by) * t + cy) * t end
  local t = x
  for _ = 1, 8 do
    local currentX = evalX(t) - x
    if math.abs(currentX) < 1e-7 then return evalY(t) end
    local dx = (3 * ax * t + 2 * bx) * t + cx
    if math.abs(dx) < 1e-6 then break end
    local nextT = t - currentX / dx
    if nextT < 0 or nextT > 1 then break end
    t = nextT
  end
  local low, high = 0, 1
  t = x
  for _ = 1, 12 do
    local guess = evalX(t)
    if math.abs(guess - x) < 1e-7 then return evalY(t) end
    if x > guess then low = t else high = t end
    t = 0.5 * (low + high)
  end
  return evalY(t)
end

local function cosh(x) return (math.exp(x) + math.exp(-x)) / 2 end
local function sinh(x) return (math.exp(x) - math.exp(-x)) / 2 end

-- solveSpringPhysics from 0 to 1 at rest, mass 1: position and velocity after `t` seconds.
function M.spring(c, t)
  if t <= 0 then return 0, 0 end
  local w0 = math.sqrt(c.stiffness)
  local zeta = c.damping
  local beta = zeta * w0
  local x0 = -1
  local env = math.exp(-beta * t)
  local offset, velocity
  if math.abs(zeta - 1) < 1e-5 then
    offset = env * (x0 + w0 * x0 * t)
    velocity = env * (-(w0 * x0) * w0 * t)
  elseif zeta < 1 then
    local wd = w0 * math.sqrt(1 - zeta * zeta)
    local c2 = beta * x0 / wd
    offset = env * (x0 * math.cos(wd * t) + c2 * math.sin(wd * t))
    velocity = env * (-(x0 * wd + beta * c2) * math.sin(wd * t))
  else
    local wd = w0 * math.sqrt(zeta * zeta - 1)
    local c2 = beta * x0 / wd
    offset = env * (x0 * cosh(wd * t) + c2 * sinh(wd * t))
    velocity = env * ((x0 * wd - beta * c2) * sinh(wd * t))
  end
  if math.abs(offset) < 1e-4 and math.abs(velocity) < 1e-4 then return 1, 0 end
  return 1 + offset, velocity
end

-- springDurationMs: the time the unit step needs to settle (energy ≤ 1e-4), 1 ms to 10 s.
local durations = {}
function M.springMs(c)
  local id = c.damping .. "," .. c.stiffness
  if durations[id] then return durations[id] end
  local function remaining(seconds)
    local position, velocity = M.spring(c, seconds)
    return math.sqrt((1 - position) ^ 2 + (velocity * math.sqrt(1 / c.stiffness)) ^ 2)
  end
  local settled = math.min(10, math.sqrt(1 / c.stiffness))
  while settled < 10 and remaining(settled) > 1e-4 do settled = math.min(10, settled * 2) end
  local ms = 10000
  if remaining(settled) <= 1e-4 then
    local unsettled = 0
    for _ = 1, 40 do
      local middle = 0.5 * (unsettled + settled)
      if remaining(middle) > 1e-4 then unsettled = middle else settled = middle end
    end
    ms = math.ceil(settled * 1000)
  end
  durations[id] = math.min(math.max(ms, 1), 10000)
  return durations[id]
end

-- Umbriel's named easings (applyEasing), progress 0 to 1 → position.
local function outBounce(t)
  local n1, d1 = 7.5625, 2.75
  if t < 1 / d1 then return n1 * t * t end
  if t < 2 / d1 then t = t - 1.5 / d1; return n1 * t * t + 0.75 end
  if t < 2.5 / d1 then t = t - 2.25 / d1; return n1 * t * t + 0.9375 end
  t = t - 2.625 / d1
  return n1 * t * t + 0.984375
end
local function inOut(t, power)
  if t < 0.5 then return 2 ^ (power - 1) * t ^ power end
  return 1 - (-2 * t + 2) ^ power / 2
end
local PI = math.pi
local BACK, BACK_IO = 1.70158, 1.70158 * 1.525 + 1  -- as Umbriel: c2 = c1 * 1.525 + 1 in easeInOutBack
local EASINGS = {
  Linear = function(t) return t end,
  EaseInSine = function(t) return 1 - math.cos(t * PI / 2) end,
  EaseOutSine = function(t) return math.sin(t * PI / 2) end,
  EaseInOutSine = function(t) return -(math.cos(PI * t) - 1) / 2 end,
  EaseInQuad = function(t) return t * t end,
  EaseOutQuad = function(t) return 1 - (1 - t) ^ 2 end,
  EaseInOutQuad = function(t) return inOut(t, 2) end,
  EaseInCubic = function(t) return t * t * t end,
  EaseOutCubic = function(t) return 1 - (1 - t) ^ 3 end,
  EaseInOutCubic = function(t) return inOut(t, 3) end,
  EaseInQuart = function(t) return t ^ 4 end,
  EaseOutQuart = function(t) return 1 - (1 - t) ^ 4 end,
  EaseInOutQuart = function(t) return inOut(t, 4) end,
  EaseInQuint = function(t) return t ^ 5 end,
  EaseOutQuint = function(t) return 1 - (1 - t) ^ 5 end,
  EaseInOutQuint = function(t) return inOut(t, 5) end,
  EaseInExpo = function(t) return t <= 0 and 0 or 2 ^ (10 * t - 10) end,
  EaseOutExpo = function(t) return t >= 1 and 1 or 1 - 2 ^ (-10 * t) end,
  EaseInOutExpo = function(t)
    if t <= 0 then return 0 elseif t >= 1 then return 1 end
    if t < 0.5 then return 2 ^ (20 * t - 10) / 2 end
    return (2 - 2 ^ (-20 * t + 10)) / 2
  end,
  EaseInCirc = function(t) return 1 - math.sqrt(1 - t ^ 2) end,
  EaseOutCirc = function(t) return math.sqrt(1 - (t - 1) ^ 2) end,
  EaseInOutCirc = function(t)
    if t < 0.5 then return (1 - math.sqrt(1 - (2 * t) ^ 2)) / 2 end
    return (math.sqrt(1 - (-2 * t + 2) ^ 2) + 1) / 2
  end,
  EaseInBack = function(t) return (BACK + 1) * t * t * t - BACK * t * t end,
  EaseOutBack = function(t) local u = t - 1; return 1 + (BACK + 1) * u * u * u + BACK * u * u end,
  EaseInOutBack = function(t)
    if t < 0.5 then return ((2 * t) ^ 2 * ((BACK_IO + 1) * 2 * t - BACK_IO)) / 2 end
    return ((2 * t - 2) ^ 2 * ((BACK_IO + 1) * (2 * t - 2) + BACK_IO) + 2) / 2
  end,
  EaseInElastic = function(t)
    if t <= 0 then return 0 elseif t >= 1 then return 1 end
    return -(2 ^ (10 * t - 10)) * math.sin((t * 10 - 10.75) * (2 * PI) / 3)
  end,
  EaseOutElastic = function(t)
    if t <= 0 then return 0 elseif t >= 1 then return 1 end
    return 2 ^ (-10 * t) * math.sin((t * 10 - 0.75) * (2 * PI) / 3) + 1
  end,
  EaseInOutElastic = function(t)
    if t <= 0 then return 0 elseif t >= 1 then return 1 end
    local c5 = (2 * PI) / 4.5
    if t < 0.5 then return -(2 ^ (20 * t - 10) * math.sin((20 * t - 11.125) * c5)) / 2 end
    return (2 ^ (-20 * t + 10) * math.sin((20 * t - 11.125) * c5)) / 2 + 1
  end,
  EaseInBounce = function(t) return 1 - outBounce(1 - t) end,
  EaseOutBounce = outBounce,
  EaseInOutBounce = function(t)
    if t < 0.5 then return (1 - outBounce(1 - 2 * t)) / 2 end
    return (1 + outBounce(2 * t - 1)) / 2
  end,
}
M.EASINGS = EASINGS

local function E(name) return { kind = "easing", easing = name } end
local function B(x1, y1, x2, y2) return { kind = "bezier", x1 = x1, y1 = y1, x2 = x2, y2 = y2 } end
local function S(damping, stiffness) return { kind = "spring", damping = damping, stiffness = stiffness } end
local function family(title, base, outAliases, extra)
  local items = {
    { name = "easein" .. base, curve = E("EaseIn" .. title) },
    { name = outAliases[1], aliases = { table.unpack(outAliases, 2) }, curve = E("EaseOut" .. title) },
    { name = "easeinout" .. base, curve = E("EaseInOut" .. title) },
  }
  if extra then table.insert(items, extra) end
  return { title = title, items = items }
end

-- Umbriel's built-in curves (CurveRegistryImpl::populateDefaults), each with the other names for the same curve.
-- A config curve of one of these names replaces it (names match lowercased, without "_", "-" and spaces).
M.BUILTINS = {
  { title = "Basic", items = {
    { name = "linear", curve = E("Linear") },
    { name = "snappy", aliases = { "default" }, curve = B(0.05, 0.9, 0.1, 1.05) },
  } },
  { title = "Cubic", items = {
    { name = "easein", aliases = { "easeincubic" }, curve = E("EaseInCubic") },
    { name = "easeout", aliases = { "ease", "cubic", "easeoutcubic" }, curve = E("EaseOutCubic") },
    { name = "easeinout", aliases = { "easeinoutcubic" }, curve = E("EaseInOutCubic") },
  } },
  family("Sine", "sine", { "easeoutsine" }),
  family("Quad", "quad", { "easeoutquad", "quad" }),
  family("Quart", "quart", { "easeoutquart", "quart" }),
  -- easeoutquint is a Bézier of its own (registered after the family); "quint" is the polynomial one
  family("Quint", "quint", { "quint" }, { name = "easeoutquint", curve = B(0.23, 1.0, 0.32, 1.0) }),
  family("Expo", "expo", { "easeoutexpo", "expo" }),
  family("Circ", "circ", { "easeoutcirc", "circ" }),
  family("Back", "back", { "easeoutback", "back", "overshoot" }),
  family("Elastic", "elastic", { "easeoutelastic", "elastic" }),
  family("Bounce", "bounce", { "easeoutbounce", "bounce" }),
  { title = "Springs", items = {
    { name = "defaultspring", curve = S(0.75, 100) },
    { name = "bouncy", curve = S(0.5, 120) },
    { name = "smooth", curve = S(0.9, 90) },
    { name = "stiff", curve = S(0.8, 200) },
  } },
}

-- How long the curve runs: a spring its own settle time, a Bézier the animation's duration.
function M.durationMs(c, bezierMs)
  if c.kind == "spring" then return M.springMs(c) end
  return bezierMs or M.DEFAULT_MS
end

-- Position (0 = start, 1 = target) at `progress` (0 to 1) of the curve's run.
function M.at(c, progress)
  if c.kind == "spring" then return (M.spring(c, progress * M.springMs(c) / 1000)) end
  if c.kind == "easing" then return EASINGS[c.easing](math.min(math.max(progress, 0), 1)) end
  return M.bezier(c, progress)
end

-- Umbriel's built-in easeout, the comparison on the stage.
local easeout = EASINGS.EaseOutCubic

-- Positions at the end of each bar's slice of time, with the lowest and highest, cached per curve.
local sampled = {}
local function samples(c)
  local id = (c.kind == "spring" and ("s" .. c.damping .. "," .. c.stiffness))
    or (c.kind == "easing" and c.easing) or ("b" .. c.x1 .. "," .. c.y1 .. "," .. c.x2 .. "," .. c.y2)
  local cached = sampled[id]
  if cached then return cached end
  cached = { values = {}, low = 0, high = 1 }
  for i = 1, BARS do
    local v = M.at(c, i / BARS)
    cached.values[i] = v
    cached.low, cached.high = math.min(cached.low, v), math.max(cached.high, v)
  end
  sampled[id] = cached
  return cached
end

-- Position over time as one box per bar (bottom-aligned by the row), scaled so 1.0 (the target) is the full height
-- unless the curve overshoots; bars past the target in `tertiary`. Bars after `progress` are dimmed while a preview
-- runs. One node per bar: a page redraws every graph on each frame of a preview. `onClick` makes it a play button.
function M.graph(key, c, progress, onClick)
  local s = samples(c)
  local scale = GRAPH_H / (s.high - s.low)
  local bars = {}
  for i, v in ipairs(s.values) do
    local fill = v > 1 + 1e-6 and "tertiary" or "primary"
    if progress ~= nil and i / BARS > progress + 1e-9 then fill = fill .. "/0.3" end
    bars[i] = ui.box({ width = BAR_W, height = math.max(1, (v - s.low) * scale), fill = fill })
  end
  return ui.row({ key = key, gap = 1, align = "end", height = GRAPH_H, paddingH = 6, paddingV = 4,
                  radius = kit.RADIUS.sm, fill = "surface_container_high", onClick = onClick,
                  tooltip = onClick and "Play this curve" or nil }, bars)
end

local function now() return noctalia.nowMs and noctalia.nowMs() or 0 end

-- Starts (or restarts) the preview of the row `key`.
function M.play(ctx, key)
  local old = ctx.view.curvePlay
  ctx.view.curvePlay = { key = key, started = now(), slow = old and old.slow or false }
  ctx.render()
end

function M.playing(ctx, key)
  return ctx.view.curvePlay ~= nil and ctx.view.curvePlay.key == key
end

-- The play button of a row: plays its curve, or replays it.
function M.playButton(ctx, key, c)
  return kit.iconButton("player-play", c and "Play this curve" or "Not a valid curve yet",
                        function() M.play(ctx, key) end, c ~= nil, key .. ":play")
end

local function track(key, value, fill)
  local x = math.min(math.max(value, 0), 1 + OVER / TRACK) * TRACK
  local line = {}
  if x >= 0.5 then table.insert(line, ui.box({ width = x, height = DOT })) end
  table.insert(line, ui.box({ key = key .. "-dot", width = DOT, height = DOT, radius = DOT / 2, fill = fill }))
  return ui.column({ key = key, gap = 2, width = TRACK + DOT + OVER }, {
    ui.row({ key = key .. "-line", gap = 0, align = "center" }, line),
    ui.box({ width = TRACK + DOT, height = 2, fill = "outline_variant" }),  -- start to target
  })
end

-- The preview under a row while `M.playing`: the curve's dot against Umbriel's easeout, a square growing like an
-- opening window, the graph filling in, the run time, Replay / Slow motion / Close. Asks for frame ticks only
-- until the run (and a short hold) is over.
function M.stage(ctx, key, name, c, bezierMs)
  local play = ctx.view.curvePlay
  local runMs = M.durationMs(c, bezierMs)
  local shownMs = runMs * (play.slow and SLOW or 1)
  local elapsed = now() - play.started
  local progress = math.min(math.max(elapsed / shownMs, 0), 1)
  if elapsed < shownMs + HOLD_MS then ctx.renderSoon() end
  local value = M.at(c, progress)
  local side = math.max(1, math.min(math.max(value, 0), 1.5) * SQUARE)
  local timing = c.kind == "spring"
    and string.format("Settles in %.2f s on its own (springs ignore Duration)", runMs / 1000)
    or string.format("Runs for Duration: %d ms (Animation page)", math.floor(runMs + 0.5))
  if play.slow then timing = timing .. ", shown " .. SLOW .. "× slower" end
  return kit.card({ key = key .. ":stage", fill = "surface_container_high" }, {
    ui.row({ gap = 16, align = "center" }, {
      ui.column({ gap = 6, flexGrow = 1 }, {
        ui.row({ gap = 8, align = "center" }, {
          ui.column({ width = 124 }, { ui.label({ text = name, fontSize = kit.FONT.small, fontWeight = "bold" }) }),
          track(key .. ":dot", value, "primary"),
        }),
        ui.row({ gap = 8, align = "center" }, {
          ui.column({ width = 124 }, { kit.muted("easeout (built-in)", { fontSize = kit.FONT.caption }) }),
          track(key .. ":ghost", easeout(progress), "outline_variant"),
        }),
      }),
      ui.column({ key = key .. ":square-box", width = SQUARE * 1.5, height = SQUARE * 1.5, align = "center",
                  justify = "center" }, {
        ui.box({ key = key .. ":square", width = side, height = side, radius = kit.RADIUS.sm, fill = "primary" }),
      }),
      M.graph(key .. ":stage-graph", c, progress, function() M.play(ctx, key) end),
    }),
    ui.row({ gap = 6, align = "center" }, {
      kit.muted(timing, { key = key .. ":timing", flexGrow = 1, fontSize = kit.FONT.caption }),
      ui.button({ key = key .. ":replay", text = "Replay", glyph = "player-play", variant = "outline", controlSize = "sm",
                  onClick = function() M.play(ctx, key) end }),
      ui.button({ key = key .. ":slow", text = "Slow motion", variant = play.slow and "primary" or "ghost",
                  selected = play.slow, controlSize = "sm", onClick = function()
                    play.slow = not play.slow
                    M.play(ctx, key)
                  end }),
      kit.iconButton("x", "Close the preview", function() ctx.view.curvePlay = nil; ctx.render() end, true,
                     key .. ":close"),
    }),
  })
end

return M
