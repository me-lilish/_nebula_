-- The ending (Level 8, MISSION COMPLETE, game over) and the game's balance.
-- Run from the repository root:  lua tests/test_ending.lua
package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Room = require("src.room_scene")
local Guide = require("src.guide")
local LifeSupport = require("src.life_support")

local function newRoom(level)
  local r = Room.new({ isDown = function() return false end, campaign = true })
  r:reset(level or 8)
  return r
end
local function use(r, id)
  local m = r:machineById(id)
  local x, y = r:spotNear(m)
  r.vulcan.x, r.vulcan.y = x, y
  return r:clickStation(m)
end
local function run(r, seconds) for _ = 1, math.floor(seconds * 10 + 0.5) do r:update(0.1) end end
-- keep Vulcan fed etc. so only the radiation story matters
local function calm(r)
  local h = r.ls.human
  h.timeSinceFood, h.timeSinceToilet, h.health = 0, 0, 100
end
local function shieldAll(r)
  for _ = 1, 3 do use(r, "regolith"); use(r, "shield") end
  r:update(0.1)
end

test("Level 8: once every shield is up the storm comes soon (no long wait)", function()
  local r = newRoom(8)
  eq(r.ls.radiation.phase, "warning")
  shieldAll(r)
  eq(r.mission:objective().id, "survive")
  local rad = r.ls.radiation
  assert(rad.timer <= rad.config.READY_STORM_LEAD_SEC + 0.01, "storm in " .. rad.timer .. " s")
  r:update(0.1)
  assert(r.news:find("All shields are up"), r.news)
  assert(r.guide.text:find("Storm arriving in"), r.guide.text)
  run(r, rad.config.READY_STORM_LEAD_SEC + 0.2)
  eq(rad.phase, "storm")
  assert(r.guide.text:find("blocking the storm"), r.guide.text)
end)

test("the storm show: shields block bursts, then MISSION COMPLETE", function()
  local r = newRoom(8)
  local got = {}
  r.onProgress = function(kind, v) if kind == "stickers" then return end got[#got + 1] = kind .. ":" .. v end
  shieldAll(r)
  local rc = r.ls.radiation.config
  local guard = 0
  while not r.missionComplete and guard < 2000 do calm(r); r:update(0.1); guard = guard + 1 end
  eq(r.missionComplete, true)
  eq(r.ls.missionFailed, false)
  -- the whole ending (after the shields) is short: lead + storm
  assert(guard * 0.1 <= rc.READY_STORM_LEAD_SEC + rc.STORM_DURATION_SEC + 1, "ending took " .. guard * 0.1 .. " s")
  assert(r.stats.blocked >= math.floor(rc.STORM_DURATION_SEC / Room.BLOCK_FX_SECONDS) - 1, "blocked " .. r.stats.blocked)
  eq(#got, 1); assert(got[1]:match("^complete:[123]$"), got[1])
  eq(r.finalStars, r:starRating())
end)

test("after the win nothing can go wrong any more (the station is frozen)", function()
  local r = newRoom(8)
  shieldAll(r)
  local guard = 0
  while not r.missionComplete and guard < 2000 do calm(r); r:update(0.1); guard = guard + 1 end
  local t, x = r.ls.missionTime, r.vulcan.x
  run(r, 600) -- ten minutes reading the end screen
  eq(r.ls.missionFailed, false, "no game over after winning")
  eq(r.ls.missionTime, t, "life support stopped")
  eq(r:endScreen(), "complete")
  eq(r.vulcan.x, x)
end)

test("a storm that passed before the shields were finished does not count", function()
  local r = newRoom(8)
  local rad = r.ls.radiation
  use(r, "regolith"); use(r, "shield") -- crew section shielded (3 of 9)
  local guard = 0
  while rad.stormsSurvived == 0 and guard < 3000 do calm(r); r:update(0.1); guard = guard + 1 end
  eq(rad.stormsSurvived, 1)
  eq(r.ls.missionFailed, false)
  for _ = 1, 2 do use(r, "regolith"); use(r, "shield") end
  r:update(0.1)
  eq(r.mission:objective().id, "survive", "still has to ride out a storm")
  eq(r.missionComplete, false)
  eq(rad.phase, "warning", "a new storm was called in")
  assert(rad.timer <= rad.config.READY_STORM_LEAD_SEC + 0.01)
end)

test("end screens have big buttons: PLAY AGAIN, TRY AGAIN, MAIN MENU", function()
  local r = newRoom(8)
  local toMenu = 0
  r.onMainMenu = function() toMenu = toMenu + 1 end
  shieldAll(r)
  local guard = 0
  while not r.missionComplete and guard < 2000 do calm(r); r:update(0.1); guard = guard + 1 end
  -- a tap away from the buttons does nothing (no station behind the overlay)
  eq(r:mousepressed(640, 300, 1), nil); eq(r.missionComplete, true)
  local B = Room.END_BUTTONS.complete
  r:mousepressed(B.menu.x + 10, B.menu.y + 10, 1); eq(toMenu, 1)
  r:mousepressed(B.again.x + 10, B.again.y + 10, 1)
  eq(r.missionComplete, false); eq(r.mission.level, 1, "a new mission")
  -- game over: TRY AGAIN keeps the level
  local g = newRoom(6)
  T.setAir(g.ls, 17, 0.04)
  run(g, g.ls.config.CRITICAL_TIME_LIMIT + 1)
  eq(g:endScreen(), "over")
  local O = Room.END_BUTTONS.over
  g:mousepressed(O.again.x + 5, O.again.y + 5, 1)
  eq(g:endScreen(), nil); eq(g.mission.level, 6)
  -- keyboard: Esc = menu, R = again
  T.setAir(g.ls, 17, 0.04); run(g, g.ls.config.CRITICAL_TIME_LIMIT + 1)
  g.onMainMenu = function() toMenu = toMenu + 1 end
  g:keypressed("escape"); eq(toMenu, 2)
  g:keypressed("r"); eq(g:endScreen(), nil)
end)

test("end-screen buttons are thumb-sized and do not overlap", function()
  local scale = math.min(568 / 1280, 320 / 720) -- smallest phone
  for kind, set in pairs(Room.END_BUTTONS) do
    local a, b = set.again, set.menu
    assert(a.h * scale >= 38, kind .. " buttons too small")
    assert(a.x + a.w < b.x, kind .. " buttons overlap")
    assert(b.y + b.h <= 720 and b.x + b.w <= 1280, kind .. " off screen")
  end
end)

test("stars come from emergencies, not from luck", function()
  local r = newRoom(6) -- the air is the child's job from Level 6
  eq(r:starRating(), 3)
  -- one emergency: a red countdown starts and is fixed
  T.setAir(r.ls, 17.9, 0.04); r:update(0.1)
  eq(r.stats.emergencies, 1)
  r.ls.air.oxygenPercent = 21; r.ls.air:_refresh(); r.ls:_afterAction(); r:update(0.1)
  T.setAir(r.ls, 17.9, 0.04); r:update(0.1)
  eq(r.stats.emergencies, 2); eq(r:starRating(), 2)
  r.ls.air.oxygenPercent = 21; r.ls.air:_refresh(); r.ls:_afterAction(); r:update(0.1)
  T.setAir(r.ls, 17.9, 0.04); r:update(0.1)
  eq(r:starRating(), 1)
end)

test("Level 4 never gets stuck when the plants ripen before the Grow-Light task", function()
  -- a slow player: the plants finish growing by themselves first
  local r = newRoom(4)
  use(r, "foodstation") -- breakfast first
  eq(r.mission:objective().id, "growlight")
  local guard = 0
  while r.ls.growth < 100 and guard < 3000 do calm(r); r:update(0.1); guard = guard + 1 end
  r:update(0.1)
  eq(r.mission:objective().id, "greenhouse", "the grow-light task finished itself")
  -- and clicking the grow light when ripe also counts (no dead end)
  local r2 = newRoom(4)
  use(r2, "foodstation")
  r2.ls.growth = 100
  use(r2, "growlight")
  eq(r2.mission:objective().id, "greenhouse")
  use(r2, "greenhouse"); use(r2, "foodstorage")
  eq(r2.mission:objective().id, "dome", "the day's lesson can be finished")
end)

------------------------------------------------------------------------------
-- Balance: how often things go wrong once every system is the child's job
------------------------------------------------------------------------------
local function firstUrgent(ls, limit)
  local t = 0
  while t < limit do
    ls:update(1); t = t + 1
    local g = Guide.next(ls)
    if g.level == "danger" or g.level == "critical" then return t, g.station end
  end
  return limit
end

test("balance: an idle child gets about two minutes before anything is urgent", function()
  local ls = LifeSupport.new({ radiationEnabled = false })
  ls.autopilot = nil
  local t, what = firstUrgent(ls, 600)
  assert(t >= 110, "first urgent problem (" .. tostring(what) .. ") after only " .. t .. " s")
end)

test("balance: one Oxygen Generator use covers minutes of breathing, not seconds", function()
  local C, A = T.C, T.AirC
  local secondsPerUse = C.OXYGEN_MAKER_O2_PERCENT / A.ASTRONAUT_O2_USE_PER_SEC
  assert(secondsPerUse >= 150, "oxygen use every " .. secondsPerUse .. " s")
  -- from full, the oxygen warning (caution) takes over a minute
  assert((A.START_O2_PERCENT - A.O2_GOOD_MIN) / A.ASTRONAUT_O2_USE_PER_SEC >= 60)
end)

test("balance: with good care, chores come about once every 30 s or less often", function()
  -- a careful bot that fixes whatever the guide asks the moment it asks
  local ls = LifeSupport.new({ radiationEnabled = false })
  ls.autopilot = nil
  local fixes = {
    oxygen = function() return ls:runOxygenMaker() end,
    co2 = function() return ls:runCO2Cleaner() end,
    recycler = function() return ls:runCO2Recycler() end,
    water = function() return ls:runWaterRecycler() end,
    foodstation = function() ls.human.timeSinceMeal = 999; return ls:eatMeal() end,
    toilet = function() return ls:useToilet() end, -- seals by itself when full
    sleep = function() return ls:fastForwardSleep() end,
    solar = function() return ls:aimSolar() end,
    battery = function() return ls:togglePowerSaver() end,
    greenhouse = function() return ls:harvestGreenhouse() end,
    foodstorage = function() return ls:storeCrops() end,
    compost = function() return ls:runCompost() end,
    trace = function() return ls:serviceDustFilter() end,
  }
  local chores, minutes = 0, 10
  for _ = 1, minutes * 60 do
    ls:update(1)
    local g = Guide.next(ls)
    if (g.level == "danger" or g.level == "critical") and g.station and fixes[g.station] then
      if fixes[g.station]() then chores = chores + 1 end
    end
  end
  eq(ls.missionFailed, false, "a careful player never fails")
  assert(chores / minutes <= 2.5, string.format("%.1f urgent chores a minute", chores / minutes))
end)

T.finish()
