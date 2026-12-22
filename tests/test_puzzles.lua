-- Mini-game logic tests (plain Lua, no Love2D): every puzzle can be won
-- and lost, timers run out, sliders stay in bounds, hit boxes work, and
-- the PuzzleManager reports results.
-- Run from the repository root:  lua tests/test_puzzles.lua

package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Base = require("src.puzzles.base")
local PM = require("src.puzzles.manager")

math.randomseed(42)
local function new(id, opts) return Base.create(PM.REGISTRY[id], opts) end
local function run(p, seconds) for _ = 1, math.floor(seconds / 0.05 + 0.5) do p:update(0.05) end end

local ALL = { "sheep", "oven", "scrub", "brush", "hepa", "pipes", "valves", "seedtray", "spectrum",
  "compost", "salvage", "chemmix", "gasmix", "breaker", "oscillo", "excavate", "armor",
  "photo", "ice", "dome", "scrap", "rocks", "panels" }

test("all 23 mini-games are registered and can be solved", function()
  for _, id in ipairs(ALL) do
    assert(PM.REGISTRY[id], "missing puzzle " .. id)
    for seed = 1, 5 do
      math.randomseed(seed)
      local p = new(id)
      p:update(0.05)
      p:solve()
      if p.state ~= "won" then error(id .. " not solved (seed " .. seed .. "): " .. tostring(p.result)) end
    end
  end
end)

test("timed puzzles are lost when the timer runs out", function()
  for _, id in ipairs(ALL) do
    local p = new(id)
    if p.timeLimit and id ~= "valves" then
      run(p, p.timeLimit + 1)
      if p.state ~= "lost" then error(id .. " should time out, state " .. p.state) end
    end
  end
end)

test("sheep: tap to jump over a fence = 1 hour; no jump = bump; 3 bumps = woke up", function()
  local function run(p, seconds, tapAt)
    local t = 0
    while t < seconds do
      if tapAt and t >= tapAt and not p._tapped then p:mousepressed(0, 0); p._tapped = true end
      p:update(1 / 60); t = t + 1 / 60
    end
  end
  -- a well-timed jump clears the fence
  local p = new("sheep"); p.spawn = 99
  p.fences = { { x = p.SHEEP_X + 200 } }
  run(p, 1.6, 0.3)
  eq(p.counted, 1, "jumped the fence"); eq(p.misses, 0)
  -- no jump: the sheep bumps the fence, and that fence never counts
  p = new("sheep"); p.spawn = 99
  p.fences = { { x = p.SHEEP_X + 200 } }
  run(p, 1.6)
  eq(p.counted, 0); eq(p.misses, 1)
  -- three bumps: Vulcan wakes up (try again)
  for _ = 1, 2 do p.fences[#p.fences + 1] = { x = p.SHEEP_X + 200 }; run(p, 1.6) end
  eq(p.state, "lost")
end)

test("sheep: taps in the air are kept for the landing; it cannot double-jump", function()
  local p = new("sheep"); p.spawn = 99
  eq(p:jump(), true)
  for _ = 1, 10 do p:update(1 / 60) end
  eq(p:jump(), false, "no jump in the air")
  local h = p.h
  -- fall until just before landing, tap, then it jumps again by itself on landing
  while p.h > 0 and p.vy > -p.JUMP_V + 80 do p:update(1 / 60) end
  p:jump()
  for _ = 1, 20 do p:update(1 / 60) end
  eq(p.jumps, 2, "the buffered tap jumped on landing")
  eq(h > 0, true)
end)

test("sheep: 8 cleared fences = 8 hours of sleep (win)", function()
  local p = new("sheep")
  local t = 0
  -- a bot that taps when a fence is close (like a player following JUMP!)
  while p.state == "play" and t < 60 do
    local f = p:nextFence()
    if f and f.x - p.SHEEP_X < 120 then p:keypressed("space") end
    p:update(1 / 60); t = t + 1 / 60
  end
  eq(p.state, "won"); eq(p.counted, p.GOAL)
end)

test("oven: too early is frozen, too late is burnt, green is perfect", function()
  local p = new("oven"); p.heat = 5; p:pull(); eq(p.state, "lost"); eq(p.pulled, "raw")
  p = new("oven"); local lo, hi = p:zone(); p.heat = hi + 1; p:pull(); eq(p.pulled, "burnt")
  p = new("oven"); run(p, 20); eq(p.state, "lost"); eq(p.pulled, "burnt")
  p = new("oven"); lo, hi = p:zone(); p.heat = (lo + hi) / 2; p:pull(); eq(p.state, "won")
end)

test("scrub + brush: wiping where the mouse is cleans only there", function()
  local p = new("scrub")
  p:mousepressed(p.MIRROR.x + 10, p.MIRROR.y + 10)
  for k = 1, 30 do p:mousemoved(p.MIRROR.x + 10 + k, p.MIRROR.y + 10) end
  assert(p:cleanliness() > 0 and p:cleanliness() < 0.5)
  local b = new("brush")
  b:mousepressed(-500, -500); run(b, 2); eq(b:left(), #b.clumps, "brushing thin air does nothing")
end)

test("hepa: the steps happen in order and BOTH clamps lock the filter", function()
  local p = new("hepa")
  p:mousepressed(p.SHELF.x + 20, p.SHELF.y + 20); p:mousereleased(p.HOUSING.x + 20, p.HOUSING.y + 20)
  eq(p.step, "pull", "cannot insert before pulling the old filter")
  p:mousepressed(p.HOUSING.x + 20, p.HOUSING.y + 20); p:mousereleased(p.BIN.x + 20, p.BIN.y + 20)
  eq(p.step, "clear")
  for _, d in ipairs(p.dust) do p:mousepressed(d.x, d.y) end
  eq(p.step, "insert")
  p:mousepressed(p.SHELF.x + 20, p.SHELF.y + 20); p:mousereleased(p.HOUSING.x + 20, p.HOUSING.y + 20)
  eq(p.step, "lock")
  local function click(c) p:mousepressed(c.x + c.w / 2, c.y + c.h / 2); p:mousereleased(c.x, c.y) end
  click(p.CLAMPS[1]); run(p, 2)
  eq(p.state, "play", "one clamp is not enough"); eq(p:clampsClosed(), 1)
  click(p.CLAMPS[1]); eq(p:clampsClosed(), 1, "clicking a closed clamp never opens it")
  click(p.CLAMPS[2]); run(p, p.LOCK_TIME + 0.1); eq(p.state, "won")
end)

test("pipes: every generated level is solvable and turning a tile rotates it", function()
  for seed = 1, 30 do
    math.randomseed(seed)
    local p = new("pipes")
    p:solve(); eq(p.state, "won")
  end
  local p = new("pipes")
  local rot = p.grid[1][1].rot
  p:mousepressed(p.ox + 5, p.oy + 5); eq(p.grid[1][1].rot, (rot + 1) % 4)
end)

test("valves: overflow loses, both tanks at 100 with wheels closed wins", function()
  local p = new("valves")
  p:toggle(1); run(p, 10); eq(p.state, "lost")
  p = new("valves"); p.level = { 99, 101 }; p:check(); eq(p.state, "won")
end)

test("sliders stay between 0 and 1 and only grab near the track", function()
  local s = Base.Slider.new(100, 200, 300, 0.5, false)
  eq(s:press(100, 400), false)
  eq(s:press(250, 200), true); s:move(-1000, 200); eq(s.value, 0); s:move(5000, 200); eq(s.value, 1)
  local v = Base.Slider.new(100, 100, 200, 0.5, true)
  eq(v:press(100, 150), true); v:move(100, -900); eq(v.value, 1); v:move(100, 900); eq(v.value, 0)
end)

test("spectrum + gasmix + oscillo: matching must be held, not just touched", function()
  local p = new("spectrum"); p.red.value, p.blue.value = p.target[1], p.target[2]
  p:update(0.5); eq(p.state, "play"); run(p, p.HOLD); eq(p.state, "won")
  -- oxygen: breaths only count in the green zone, and + / - get you there
  local g = new("gasmix"); g.o2 = 35; run(g, 1); eq(g.breaths, 0); eq(g.state, "play")
  local guard = 0
  while g.state == "play" and guard < 2000 do
    if g.o2 < g.LO + 1 then g:mousepressed(g.PLUS.x + 5, g.PLUS.y + 5) elseif g.o2 > g.HI then g:mousepressed(g.MINUS.x + 5, g.MINUS.y + 5) end
    g:update(0.05); guard = guard + 1
  end
  eq(g.state, "won"); eq(g.breaths, g.GOAL)
  local o = new("oscillo"); o.amp.value, o.freq.value = o.target[1], o.target[2]; run(o, 2); eq(o.state, "won")
end)

test("seed tray: tools only work on the right stage", function()
  local p = new("seedtray")
  p.tool = "shears"; eq(p:apply(1), false)
  p.tool = "seed"; eq(p:apply(1), true); eq(p.slots[1].stage, "seeded")
  p.tool = "water"; eq(p:apply(1), true); run(p, 2); eq(p.slots[1].stage, "ripe")
  p.tool = "shears"; eq(p:apply(1), true); eq(p.harvested, 1)
end)

test("compost: bolts in the hatch jam it, bolts in the bin are fine", function()
  local p = new("compost")
  local h = p:hatch()
  for _ = 1, 3 do
    local it = { kind = "bolt", spot = p.SPOTS[1], x = 0, y = 0 }; p.items[#p.items + 1] = it
    p:drop(it, h.x + 5, h.y + 5)
  end
  eq(p.state, "lost")
  p = new("compost")
  local it = { kind = "bolt", spot = p.SPOTS[1], x = 0, y = 0 }; p.items[#p.items + 1] = it
  p:drop(it, p.BIN.x + 5, p.BIN.y + 5); eq(p.jams, 0); eq(#p.items, 0)
end)

test("salvage, chemmix, breaker: mistakes count up to a loss", function()
  local s = new("salvage")
  for _, sc in ipairs(s.screws) do sc.cut = 1 end; s.open = 1
  for _, part in ipairs(s.parts) do if part.kind == "burnt" then s:mousepressed(part.x, part.y) end end
  eq(s.state, "lost")
  local c = new("chemmix")
  local wrong = c.sequence[1] == "B" and "Y" or "B"
  for _ = 1, c.MAX_MISTAKES - 1 do c:load(wrong) end
  eq(c.state, "play"); c:load(wrong); eq(c.state, "lost")
  local b = new("breaker")
  local h = b.hazards[1]
  eq(b:pathHitsHazard({ { h.x - 10, h.y + 10 }, { h.x + h.w + 10, h.y + 10 } }), true)
  eq(b:pathHitsHazard({ { h.x - 10, h.y - 30 }, { h.x + h.w + 10, h.y - 30 } }), false)
end)

test("excavate: the claw goes where you click, scoops there and dumps in the chute", function()
  local d = new("excavate")
  d:mousepressed(320, 480) -- near the first pile, far from the claw (x = 600)
  eq(d.full, false, "nothing is scooped before the claw arrives")
  run(d, 1)
  eq(d.full, true); eq(d.mounds[1].units, 2)
  d:mousepressed(500, 480); run(d, 1)
  eq(d.full, true, "clicking elsewhere never spills the load"); eq(d.units, 0); eq(d.nudge ~= nil, true)
  d:mousepressed(900, 400); run(d, 0.2)
  d:mousepressed(480, 480) -- clicked early: kept until the dump is done
  run(d, 2)
  eq(d.units, 1); eq(d.full, true); eq(d.mounds[2].units, 2)
end)

test("armor: a plate only locks on a red target; ignored targets cost hull", function()
  local a = new("armor", { timeLimit = 200 })
  local function plateOn(i)
    local s = a.sections[i]
    a:mousepressed(a.TRAY.x + 50, a.TRAY.y + 80); a:mousemoved(s.x + 20, s.y + 20); a:mousereleased(s.x + 20, s.y + 20)
  end
  for i = 1, 9 do plateOn(i) end
  eq(a:platedCount(), 0, "no target yet: nothing can be plated")
  run(a, 1.2)
  eq(a.strikes[1] ~= nil, true, "the crew is targeted first"); eq(a:targets(), 1)
  plateOn(5); eq(a:platedCount(), 0, "not the target")
  plateOn(1); eq(a.sections[1].plated, true)
  -- following the targets wins
  local t = 0
  while a.state == "play" and t < 100 do
    for i = 1, 9 do if a.strikes[i] then plateOn(i) end end
    a:update(1 / 60); t = t + 1 / 60
  end
  eq(a.state, "won"); eq(a.hits, 0)
  local lazy = new("armor", { timeLimit = 200 })
  run(lazy, 60); eq(lazy.state, "lost")
end)

test("valves: a tank that is a little too full drains back into the green", function()
  local v = new("valves")
  v.level = { 112, 100 }; run(v, 4)
  eq(v.state, "won")
end)

test("PuzzleManager pauses on a puzzle and reports the result", function()
  local pm = PM.new()
  local result
  pm:start("oven", {}, function(won) result = won end)
  eq(pm:isOpen(), true)
  pm.active:solve()
  pm:update(PM.RESULT_SECONDS + 0.1)
  eq(pm:isOpen(), false); eq(result, true)
  pm:start("sheep", {}, function(won, p, cancelled) result = { won, cancelled } end)
  pm:keypressed("escape")
  eq(result[1], false); eq(result[2], true)
end)

test("in the room: a station opens its mini-game, the station is paused, winning runs it", function()
  local Room = require("src.room_scene")
  local r = Room.new({ isDown = function() return false end, puzzles = true })
  local m = r:machineById("oxygen")
  r.vulcan.x, r.vulcan.y = r:spotNear(m)
  local o2 = r.air.oxygenPercent
  r:clickStation(m)
  eq(r.puzzles:isOpen(), true); eq(r.puzzles.active.id, "gasmix")
  local clock = r.ls.missionTime
  r:update(1); eq(r.ls.missionTime, clock, "life support paused during the puzzle")
  r.puzzles.active:solve()
  r:update(PM.RESULT_SECONDS + 0.1)
  eq(r.puzzles:isOpen(), false)
  assert(r.air.oxygenPercent > o2, "winning ran the Oxygen Generator")
  eq(r.message, "Great! Fresh oxygen is flowing.")
  -- losing (or leaving) does nothing to the station
  r:clickStation(m)
  r.puzzles.active:lose("x"); r:update(PM.RESULT_SECONDS + 0.1)
  assert(r.message:find("Not quite"), r.message)
  r:clickStation(m); r:keypressed("escape")
  eq(r.puzzles:isOpen(), false)
end)

test("a station that cannot run explains why instead of opening a puzzle", function()
  local Room = require("src.room_scene")
  local r = Room.new({ isDown = function() return false end, puzzles = true })
  local m = r:machineById("greenhouse")
  r.vulcan.x, r.vulcan.y = r:spotNear(m)
  r:clickStation(m)
  eq(r.puzzles:isOpen(), false)
  eq(r.message, "The plants are still growing. Come back later!")
end)

test("every puzzle station in the room uses a registered mini-game", function()
  local Room = require("src.room_scene")
  local r = Room.new({ isDown = function() return false end })
  local n = 0
  for _, m in ipairs(r.machines) do
    if m.puzzle then n = n + 1; assert(PM.REGISTRY[m.puzzle], m.id .. " -> " .. m.puzzle) end
  end
  eq(n, 23)
end)

T.finish()
