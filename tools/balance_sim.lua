-- Balance report: a walking bot plays the whole campaign (mini-games solved
-- instantly) and counts, per level, how often upkeep (oxygen, food, toilet,
-- ...) interrupts the level's real tasks, and how close the station came to
-- an emergency.
-- Run from the repository root:  lua tools/balance_sim.lua [startLevel] [thinkSeconds]
-- thinkSeconds: extra time the "player" hesitates before each action (a
-- child is slower than the bot; 15 is a fair guess)
package.path = "./?.lua;" .. package.path
local Room = require("src.room_scene")
local Map = require("src.station_map")
local Mission = require("src.mission_state")

local held = {}
local function isDown(k) return held[k] == true end
local DT = 1 / 60
local STEP = 12

-- grid search over free standing spots, from Vulcan to any spot where goal(x, y)
local function findPath(room, goal)
  local v = room.vulcan
  local x0, y0 = math.floor(v.x / STEP + 0.5), math.floor(v.y / STEP + 0.5)
  local function key(i, j) return i * 100000 + j end
  local prev, queue, head = { [key(x0, y0)] = false }, { { x0, y0 } }, 1
  while head <= #queue do
    local c = queue[head]; head = head + 1
    local cx, cy = c[1] * STEP, c[2] * STEP
    if goal(cx, cy) then
      local path, k = {}, key(c[1], c[2])
      local node = c
      while node do
        table.insert(path, 1, { node[1] * STEP, node[2] * STEP })
        node = prev[key(node[1], node[2])]
      end
      return path
    end
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local i, j = c[1] + d[1], c[2] + d[2]
      local k = key(i, j)
      if prev[k] == nil and not room:_blocked(i * STEP, j * STEP) then
        prev[k] = c
        queue[#queue + 1] = { i, j }
      end
    end
  end
  return nil
end

local function release() held = {} end

-- drive the keys along the path; returns false + position when stuck
local function follow(room, path)
  local v = room.vulcan
  for _, p in ipairs(path) do
    local stuckFrames, last = 0, nil
    while true do
      local dx, dy = p[1] - v.x, p[2] - v.y
      if math.abs(dx) <= 3 and math.abs(dy) <= 3 then break end
      if room.missionComplete then release(); return true end -- won on the way: the station froze
      release()
      if dx > 1 then held.right = true elseif dx < -1 then held.left = true end
      if dy > 1 then held.down = true elseif dy < -1 then held.up = true end
      room:update(DT)
      local now = v.x * 10000 + v.y
      if last and math.abs(now - last) < 0.01 then stuckFrames = stuckFrames + 1 else stuckFrames = 0 end
      last = now
      if stuckFrames > 30 then release(); return false, string.format("stuck at %.3f,%.3f heading to %d,%d (over=%s asleep=%s critical=%s cause=%s)", v.x, v.y, p[1], p[2], tostring(room:isOver()), tostring(room.human.isSleeping), table.concat(room.ls:criticalSystems(), "+"), tostring(room.ls.failureCause)) .. " puzzle=" .. tostring(room.puzzles:isOpen() and room.puzzles.active.id) .. " level=" .. room.mission.level .. " complete=" .. tostring(room.missionComplete) end
    end
  end
  release()
  return true
end

local function walkTo(room, label, goal)
  local path = findPath(room, goal)
  if not path then error("no walking route to " .. label .. " from " .. math.floor(room.vulcan.x) .. "," .. math.floor(room.vulcan.y)) end
  local ok, why = follow(room, path)
  if not ok then error("walking to " .. label .. ": " .. why) end
end

-- a spot comfortably inside the click range (8 px margin for steering)
local function nearGoal(room, m)
  local reach = Room.INTERACT_RANGE + room.vulcan.radius - 8
  return function(x, y)
    local cx = math.max(m.x, math.min(x, m.x + m.w))
    local cy = math.max(m.y, math.min(y, m.y + m.h))
    return (x - cx) ^ 2 + (y - cy) ^ 2 <= reach * reach
  end
end


local startLevel = tonumber(arg and arg[1]) or 1
local think = tonumber(arg and arg[2]) or 0
local r = Room.new({ isDown = isDown, campaign = true, puzzles = true })
r:reset(startLevel)
local stats, cur = {}, nil
local function lv() return r.mission.level end
local function S()
  local n = r.missionComplete and 9 or lv()
  stats[n] = stats[n] or { start = r.ls.missionTime, tasks = 0, upkeep = {}, upkeepN = 0, critical = 0, worst = 0 }
  return stats[n]
end
local guard, lastCrit = 0, 0
local origUpdate = r.update
r.update = function(self, dt)
  origUpdate(self, dt)
  local s = S()
  if self.ls:isAnyCritical() then s.critical = s.critical + dt end
  s.worst = math.max(s.worst, self.ls.criticalTimer)
end
while not r.missionComplete and not r.ls.missionFailed do
  guard = guard + 1
  if guard > 3000 then print("STUCK on " .. tostring(r.mission:objective().id)) break end
  local o = r.mission:objective()
  local station = r.guide.station or o.station
  local s = S()
  if not station then
    for _ = 1, 10 do r:update(0.1) end
  elseif station == "outside" then
    walkTo(r, "outside", function(x, y) return Map.isOutside(x, y) and x < -120 end)
  elseif station == "entrance" then
    walkTo(r, "inner door", function(x, y) return x > Map.ENTRANCE_X + 40 and y > Map.ENTRANCE_Y1 and y < Map.ENTRANCE_Y2 end)
  else
    local m = r:machineById(station)
    walkTo(r, station, nearGoal(r, m))
    if station == "solar" then while not r.ls:isSunUp() do r:update(0.5) end end
    for _ = 1, think * 10 do r:update(0.1) end
    local wasTask = (station == o.station)
    r:clickStation(m)
    if r.puzzles:isOpen() then
      r.puzzles.active:update(0.05); r.puzzles.active:solve()
      local g = 0
      while r.puzzles:isOpen() and g < 200 do r:update(0.05); g = g + 1 end
    end
    if os.getenv("SIMLOG") and lv() == tonumber(os.getenv("SIMLOG")) then
      print(string.format("  t=%5.0f %-12s task=%-5s food=%5.1f growth=%5.1f crops=%4.1f miss=%s hunger=%s msg=%s", r.ls.missionTime, station,
        tostring(wasTask), r.ls.food, r.ls.growth, r.ls.crops, tostring(r.ls.greenhouseMissing), r.human:hungerStatus(), tostring(r.message)))
    end
    if wasTask then s.tasks = s.tasks + 1 else
      s.upkeep[station] = (s.upkeep[station] or 0) + 1; s.upkeepN = s.upkeepN + 1
    end
    if r.ls.co2CleanerCooldown > 0 and station == "co2" then r:update(0.1) end
  end
end
local endT = r.ls.missionTime
print(string.format("%-3s %-10s %6s %6s %7s %8s %8s  %s", "L", "system", "time", "tasks", "upkeep", "crit_s", "worst_s", "upkeep detail"))
for n = 1, 9 do
  local s = stats[n]
  if s then
    local nextStart = endT
    for m = n + 1, 9 do if stats[m] then nextStart = stats[m].start break end end
    local det = {}
    for k, v in pairs(s.upkeep) do det[#det + 1] = k .. "=" .. v end
    table.sort(det)
    print(string.format("%-3d %-10s %5.0fs %6d %7d %8.1f %8.1f  %s", n, n == 9 and "after" or Mission.LEVELS[n].id,
      nextStart - s.start, s.tasks, s.upkeepN, s.critical, s.worst, table.concat(det, " ")))
  end
end
print(r.ls.missionFailed and ("FAILED: " .. tostring(r.ls.failureCause)) or "MISSION COMPLETE", string.format("total %.0fs", endT))
