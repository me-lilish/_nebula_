-- The guide's walking route (plain Lua): reaches every task, uses doors only,
-- never crosses a locked room.  lua tests/test_navigator.lua
package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Room = require("src.room_scene")
local Mission = require("src.mission_state")
local Map = require("src.station_map")
local function newRoom() return Room.new({ campaign = true, isDown = function() return false end }) end

test("every task of every level has a route that Vulcan can really walk", function()
  local checked = 0
  for level, lv in ipairs(Mission.LEVELS) do
    local r = newRoom(); r:reset(level)
    for _, task in ipairs(lv.tasks) do
      local st = task.station
      if st then
        local target
        if st == "entrance" then target = { x = Map.entranceDoor.x + Map.entranceDoor.w / 2, y = Map.entranceDoor.y + Map.entranceDoor.h / 2 }
        elseif st == "outside" then target = { x = Map.outerDoor.x - 140, y = Map.outerDoor.y + Map.outerDoor.h / 2 }
        else local m = r:machineById(st); target = { x = m.x + m.w / 2, y = m.y + m.h / 2 } end
        r.guide = { level = "tip", station = st, target = target, text = "" }
        local path = r:guideRoute()
        if not path then error("no route: level " .. level .. " " .. task.id) end
        for _, p in ipairs(path) do
          if r:_blocked(p[1], p[2]) then error("route is blocked: level " .. level .. " " .. task.id) end
        end
        local last = path[#path]
        local d = math.sqrt((last[1] - target.x) ^ 2 + (last[2] - target.y) ^ 2)
        if d > 200 then error(("route ends %d px away: level %d %s"):format(d, level, task.id)) end
        checked = checked + 1
      end
    end
  end
  eq(checked >= 15, true)
end)

test("a locked room between Vulcan and the goal is walked around", function()
  local r = newRoom(); r:reset(2)
  local m = r:machineById("dustoff")
  r.guide = { level = "tip", station = "dustoff", target = { x = m.x + m.w / 2, y = m.y + m.h / 2 }, text = "" }
  local path = r:guideRoute()
  for _, p in ipairs(path) do
    local room = Map.roomAt(p[1], p[2])
    if room and r:isRoomLocked(room.id) then error("walks into locked " .. room.id) end
  end
  -- a straight line (the old arrow) does cross a locked room here
  local crossed = false
  for i = 0, 100 do
    local x = r.vulcan.x + (m.x - r.vulcan.x) * i / 100
    local y = r.vulcan.y + (m.y - r.vulcan.y) * i / 100
    local room = Map.roomAt(x, y)
    if room and r:isRoomLocked(room.id) then crossed = true end
  end
  eq(crossed, true)
end)

T.finish()
