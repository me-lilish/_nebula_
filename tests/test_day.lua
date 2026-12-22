-- The astronaut's day: timetable, "not now" answers, the clock moving on,
-- surprises, jobs on the Moon, Moon rocks and free play.
-- Run from the repository root:  lua tests/test_day.lua
package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Room = require("src.room_scene")
local Mission = require("src.mission_state")
local Schedule = require("src.schedule")
local Surprises = require("src.surprises")
local Rocks = require("src.moon_rocks")
local Progress = require("src.progress")
local Map = require("src.station_map")

local function newRoom(level)
  local r = Room.new({ isDown = function() return false end, campaign = true })
  if level then r:reset(level) end
  return r
end
local function goTo(r, id)
  local m = r:machineById(id)
  r.vulcan.x, r.vulcan.y = r:spotNear(m)
  assert(r.vulcan.x, "no free spot next to " .. id)
  r.outside = Map.isOutside(r.vulcan.x, r.vulcan.y)
  return m
end
local function use(r, id) r:clickStation(goTo(r, id)); return r.message end
local function finishTasksUntil(r, id)
  local guard = 0
  while r.mission:objective().id ~= id do
    r:_completeTask(r.mission:objective().id)
    guard = guard + 1; assert(guard < 20, "never reached " .. id)
  end
end

test("every day's plan runs forward in time: meals at 07:00 and 19:00, bed at 21:30", function()
  for i, lv in ipairs(Mission.LEVELS) do
    local last, meals = 0, 0
    for _, t in ipairs(lv.tasks) do
      if t.time then assert(t.time >= last, lv.id .. ": " .. t.id .. " goes back in time"); last = t.time end
      if t.station == "foodstation" then meals = meals + 1; assert(t.time == 7 or t.time == 19, t.id) end
    end
    if i < 8 then eq(meals, 2, lv.id); eq(lv.tasks[#lv.tasks].id, "sleep"); eq(last, 21.5) end
  end
  eq(Schedule.text(21.5), "21:30"); eq(Schedule.text(6), "06:00")
end)

test("a full normal day never makes Vulcan hungry", function()
  local c = require("src.human_config")
  assert((24 - Schedule.DINNER + Schedule.BREAKFAST) * c.HOUR_SEC < c.HUNGER_WARNING_SEC, "the night is too long")
  assert((Schedule.LUNCH - Schedule.BREAKFAST) * c.HOUR_SEC < c.HUNGER_WARNING_SEC)
end)

test("the clock moves on to the next job; lunch at 13:00 needs no walking", function()
  local r = newRoom(1)
  use(r, "foodstation"); use(r, "toilet")
  T.near(r:dayHour(), 8, 0.05)
  use(r, "vitals")
  T.near(r:dayHour(), 19, 0.05)
  eq(r.lunchDone, true); assert(r.skip and r.skip.to > r.skip.from)
  assert(r.human.timeSinceFood > 5 * 15 and r.human.timeSinceFood < 7 * 15, "lunch was eaten at 13:00")
  use(r, "foodstation"); T.near(r:dayHour(), 21.5, 0.05)
  use(r, "sleep")
  eq(r.mission.level, 2); T.near(r:dayHour(), 6, 0.1)
end)

test("time never jumps over a problem", function()
  local r = newRoom(6)
  finishTasksUntil(r, "recycler")
  T.setAir(r.ls, 17.5, 0.04); r.ls:_afterAction()
  local h = r:dayHour()
  r:_completeTask("recycler")
  T.near(r:dayHour(), h, 0.01)
end)

test("eating, sleeping and the bathroom politely wait for their time", function()
  local r = newRoom(2)
  use(r, "foodstation") -- breakfast
  eq(use(r, "foodstation"), "Not hungry yet. Lunch is at 13:00.")
  eq(use(r, "sleep"), "Not tired yet. Bedtime is at 21:30.")
  eq(use(r, "toilet"), "No need right now. Wash up before bed!")
  -- but real needs always come first
  r.human.timeSinceFood = r.human.config.HUNGER_WARNING_SEC + 1
  eq(r:notNow(r:machineById("foodstation")), nil)
end)

test("the filter is changed in the afternoon, not right after the door", function()
  local r = newRoom(2)
  finishTasksUntil(r, "entrance")
  assert(r:dayHour() < 10)
  r:_completeTask("entrance")
  eq(r.mission:objective().id, "trace")
  T.near(r:dayHour(), Schedule.AFTERNOON, 0.05)
end)

test("free time ends by itself at dinner", function()
  local r = newRoom(3)
  finishTasksUntil(r, "ice")
  r.ls.missionTime = r.ls.missionTime + (19.1 - r:dayHour()) * 15
  r:_checkAutoTasks()
  eq(r.mission:objective().id, "dinner")
end)

test("surprises come from earlier days and their machine can really fix them", function()
  for _, e in ipairs(Surprises) do
    local r = newRoom(8)
    r:startFreePlay(9)
    r.ls.growth, r.ls.solarAim = 100, 100
    r.ls.missionTime = r.ls.missionTime + 60 -- the morning: the Sun is up
    e.apply(r.ls); r.ls:_afterAction()
    local ok, reason = r:machineById(e.station).check(r.ls)
    if not ok then error(e.id .. " cannot be fixed: " .. tostring(reason)) end
    eq(r.ls:isAnyCritical(), false, e.id .. " must not be an emergency")
  end
  for seed = 1, 20 do
    math.randomseed(seed)
    local r = newRoom(5)
    for _, t in ipairs(r.mission.tasks) do if t.event then assert(t.event.level < 5, t.event.id .. " is not learned yet") end end
  end
end)

test("jobs on the Moon: open on their day, once a day, never in a storm", function()
  local r = newRoom(3)
  eq(r:isStationLocked(r:machineById("ice")), false); eq(r:isStationLocked(r:machineById("panels")), true)
  r.ls.potableWater = 50
  local before = r.ls.potableWater
  use(r, "ice")
  assert(r.ls.potableWater > before, "the ice became water")
  eq(use(r, "ice"), "You already did this job today. Come back tomorrow!")
  r.ls.missionTime = r.ls.missionTime + 24 * 15
  eq((r:machineById("ice").check(r.ls)), true)
  r.ls.radiation.phase = "storm"
  eq(select(2, r:machineById("ice").check(r.ls)), "storm_out")
end)

test("Moon rocks: walk over one to collect it, only once; all can be reached", function()
  local r = newRoom(3)
  local got = {}
  r.onProgress = function(k, v) if k == "rock" then got[#got + 1] = v end end
  for i, rock in ipairs(Rocks) do
    assert(Map.isOutside(rock.x, rock.y) and not r:_blocked(rock.x, rock.y - 10), rock.name .. " cannot be reached")
    r.outside, r.vulcan.x, r.vulcan.y = true, rock.x, rock.y - 10
    r:_findRocks(); r:_findRocks()
    eq(#got, i); assert(r.message:find(rock.fact, 1, true))
  end
  eq(r:rockCount(), #Rocks)
end)

test("free play: endless days, a storm every 4th, and it survives saving", function()
  math.randomseed(3)
  local r = newRoom(8)
  local days = {}
  r.onProgress = function(k, v) if k == "free" then days[#days + 1] = v end end
  r:startFreePlay(9)
  eq(r.ls.radiation.phase, "clear"); eq((r.ls:clock()), 9)
  -- (test_walkthrough really walks and plays these days)
  for day = 9, 12 do
    eq(r.mission.freeDay, day)
    eq(r.mission:objective().id, "breakfast")
    eq((r:machineById("foodstation").check(r.ls)), true, "hungry after the night")
    local storm = false
    for _, t in ipairs(r.mission.tasks) do if t.id == "survive" then storm = true end end
    eq(storm, day == 12, "storm day " .. day)
    if storm then for _, id in ipairs(r.ls.radiation.order) do eq(r.ls.radiation.sections[id].shielded, false) end end
    r.mission.task = #r.mission.tasks
    r:_completeTask("sleep")
  end
  eq(table.concat(days, ","), "9,10,11,12,13")
end)

test("food never runs out for good; a full Bathroom Pod is emptied on the way", function()
  local r = newRoom(5)
  r.ls.food = 3
  r:_beginDay()
  assert(r.ls.food >= 50, "supply rocket")
  finishTasksUntil(r, "wash")
  for _ = 1, 3 do r.ls:useToilet() end
  eq(r.ls:toiletNeedsSealing(), true); r.human.timeSinceToilet = 500
  use(r, "toilet")
  eq(r.ls:toiletNeedsSealing(), false); eq(r.mission:objective().id, "sleep")
  assert(r.human.timeSinceToilet < 30, "the visit counted too") -- (the clock then moved on to bedtime)
end)

test("free day and Moon rocks are saved and read back; bad data is ignored", function()
  local p = Progress.parse(Progress.serialize({ level = 8, best = 3, wins = 1, free = 12, rocks = "0101" }))
  eq(p.free, 12); eq(p.rocks, "0101")
  p = Progress.parse("level=4\nfree=-3\nrocks=<bad>\n")
  eq(p.level, 4); eq(p.free, 0); eq(p.rocks, "")
end)

test("air / water / battery boxes appear only when they are the child's job", function()
  local HUD = require("src.ui.hud")
  local ls = T.still()
  eq(#HUD.vitalItems(ls, { air = true, water = true, power = true }), 0)
  eq(HUD.vitalItems(ls, { air = true, power = true })[1].id, "water")
  local all = HUD.vitalItems(ls, nil)
  eq(#all, 3)
  for _, it in ipairs(all) do
    assert(it.word and #it.help > 20)
    eq(HUD.vitalAt(ls, nil, it.x + 5, it.y + 5).id, it.id)
  end
end)

T.finish()
