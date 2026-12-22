--[[
  Self-playing check for devices that cannot be tapped by a script (the iPhone
  simulator, see .github/workflows/ios.yml). Never part of the shipped game:
  the workflow packs it as main.lua next to the real one (game_main.lua).

  It taps through the menu, walks, jumps, opens every kind of screen, solves
  every mini-game, and writes into the save folder:
    smoke_*.png  a screenshot of each step
    smoke.txt    "OK" at the end, or the error message
]]
require("game_main")
local Room = require("src.room_scene")
local Manager = require("src.puzzles.manager")
local room
local newRoom = Room.new
Room.new = function(o) room = newRoom(o); return room end

local gameLoad, gameUpdate, gameDraw = love.load, love.update, love.draw
local steps, index, wait, shot = {}, 0, 0, nil

local function finish(text)
  love.filesystem.write("smoke.txt", text)
  print("SMOKE " .. text)
end
love.errorhandler = function(msg)
  pcall(finish, "FAILED " .. debug.traceback(tostring(msg)))
  return function() return 1 end
end

local function step(name, action, frames) steps[#steps + 1] = { name, action, frames or 20 } end
-- taps a point of the 1280 x 720 menu, wherever it is on this screen
local function tap(vx, vy)
  local w, h = love.graphics.getDimensions()
  local k = require("src.ui.layout").scale
  local x, y = w / 2 + (vx - 640) * k, h / 2 + (vy - 360) * k
  love.touchpressed("smoke", x, y, 0, 0, 1)
  love.touchreleased("smoke", x, y, 0, 0, 1)
end
local function go(level, id)
  room.puzzles.active, room.showTablet = nil, false
  room:reset(level); room.unlockCard = nil
  local m = room:machineById(id)
  room.vulcan.x, room.vulcan.y = room:spotNear(m)
end

function love.load(...)
  gameLoad(...)
  step("menu", function()
    local w, h = love.graphics.getDimensions()
    assert(w > h, "the screen is upright, not sideways: " .. w .. "x" .. h)
  end, 60)
  step("briefing", function() tap(640, 470) end)
  step("game", function() tap(640, 624); assert(room, "the game did not start after two taps") end, 40)
  step("jump", function() go(3, "ice") end, 10)
  step("jump2", function() room:keypressed("space"); assert(room.vulcan:airborne(), "no jump") end, 40)
  step("tablet", function() room:keypressed("tab") end)
  local ids = {}
  for id in pairs(Manager.REGISTRY) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    step("game_" .. id, function() room.showTablet = false; room.puzzles:start(id, {}, function() end) end, 12)
    step("won_" .. id, function()
      room.puzzles.active:solve()
      assert(room.puzzles.active.state == "won", id .. " cannot be solved")
    end, 12)
  end
  step("storm", function() go(8, "shield") end, 40)
  step("arabic", function() require("src.i18n").setLanguage("ar") end)
  step("complete", function() require("src.i18n").setLanguage("en"); room:_finishMission() end, 120)
end

function love.update(dt)
  gameUpdate(math.min(dt, 1 / 30))
  if shot then return end
  if wait > 0 then wait = wait - 1 return end
  if index > 0 and index <= #steps and steps[index].done == nil then
    steps[index].done, shot = true, steps[index][1]
    return
  end
  index = index + 1
  if index == #steps + 1 then finish("OK " .. #steps .. " steps, " .. table.concat({ love.graphics.getDimensions() }, "x") .. " x" .. love.graphics.getDPIScale() .. " density, " .. love.timer.getFPS() .. " fps") return end
  if index <= #steps then steps[index][2](); wait = steps[index][3] end
end

function love.draw()
  gameDraw()
  if shot then
    -- mini-games: one picture each is enough
    if not shot:find("^won_") then love.graphics.captureScreenshot("smoke_" .. shot .. ".png") end
    shot = nil
  end
end
