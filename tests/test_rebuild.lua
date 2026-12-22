-- Regression tests for the First Safe Day rebuild: game pacing and the
-- mission-state layer stay independent of Love2D rendering.
package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq, near = T.test, T.eq, T.near
local LifeSupport = require("src.life_support")
local Mission = require("src.mission_state")

test("fifteen real seconds are one game hour", function()
  local ls = T.still()
  ls:update(15)
  local _, hour = ls:clock()
  eq(hour, T.C.START_HOUR + 1)
end)

test("sleep pod fast-forward simulates eight game hours and wakes Vulcan", function()
  local ls = T.still()
  local ok = ls:fastForwardSleep()
  eq(ok, true)
  near(ls.missionTime, 8 * 15)
  eq(ls.human.isSleeping, false)
  near(ls.human:sleepInLastDay(), 8 * 15)
end)

local DAY1 = { "foodstation", "toilet", "vitals", "dinner", "sleep" }

test("the mission is 8 days, easiest to hardest, one task at a time", function()
  local ids = {}
  for i, lv in ipairs(Mission.LEVELS) do ids[i] = lv.id end
  eq(table.concat(ids, ","), "human,dust,water,food,waste,air,power,radiation")
  local m = Mission.new()
  eq(m:objective().station, "foodstation")
  eq(m:complete("sleep"), false, "not bedtime yet")
  m:complete("foodstation"); eq(m:objective().id, "toilet", "going to bed never counts early")
  eq(m:complete("vitals"), false)
  m:complete("toilet"); eq(m:objective().id, "dinner", "the early health check counted")
  m:complete("foodstation") -- a task can be completed by its station
  local ok, unlocked = m:complete("sleep")
  eq(ok, true); eq(unlocked.id, "dust"); eq(m:objective().id, "breakfast")
end)

test("locked levels stay with Mission Control until they open", function()
  local m = Mission.new()
  eq(m:isRoomUnlocked("quarters"), true); eq(m:isRoomUnlocked("airlock"), false)
  eq(m:exteriorUnlocked(), false)
  local a = m:autopilot()
  eq(a.human, nil); eq(a.air, true); eq(a.radiation, true)
  for _, id in ipairs(DAY1) do m:complete(id) end
  eq(m:isRoomUnlocked("airlock"), true); eq(m:exteriorUnlocked(), true); eq(m:autopilot().dust, nil)
  eq(Mission.new({ unlockAll = true }):objective(), nil)
end)

test("a machine task done early still counts; walking tasks keep their order", function()
  local m = Mission.new(); m:startAt(2)
  m:complete("breakfast")
  eq(m:objective().id, "outside")
  eq(m:complete("trace"), false, "not its turn yet")
  m:complete("entrance") -- through the inner door before going outside
  m:complete("outside"); m:complete("photo"); m:complete("dustoff")
  eq(m:objective().id, "entrance", "must still walk in after brushing the suit")
  m:complete("entrance")
  eq(m:objective().id, "dinner", "the early filter swap counted")
end)

T.finish()
