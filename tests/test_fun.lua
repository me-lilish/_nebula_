-- Moon jumps, stickers and win celebrations.
-- Run from the repository root:  lua tests/test_fun.lua
package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Room = require("src.room_scene")
local Vulcan = require("src.vulcan")
local Stickers = require("src.stickers")
local Progress = require("src.progress")
local I18n = require("src.i18n")

local held = {}
local function newRoom(level)
  held = {}
  local r = Room.new({ isDown = function(k) return held[k] == true end, campaign = true, puzzles = true })
  r:reset(level or 1); r.unlockCard = nil
  return r
end
local function airTime(r)
  local n, top = 0, 0
  while r.vulcan:airborne() and n < 500 do r:update(1 / 60); n = n + 1; top = math.max(top, r.vulcan.z) end
  return n / 60, top
end
local function outside(r) r.vulcan.x, r.vulcan.y, r.outside = -300, 1100, true end

test("Space jumps: high and slow outside, a small hop inside, always lands", function()
  local r = newRoom(3)
  r:keypressed("space"); local tIn, hIn = airTime(r)
  outside(r)
  r:keypressed("space"); local tOut, hOut = airTime(r)
  eq(r.vulcan.z, 0)
  assert(hOut > 2.5 * hIn and tOut > 1.3 and tOut < 1.7, hOut .. " / " .. hIn .. " / " .. tOut)
  assert(hIn < 40, "the ceiling is low")
end)
test("no double jumps, and jumping never passes through walls", function()
  local r = newRoom(1)
  r:keypressed("space"); r:update(0.05)
  local vz = r.vulcan.vz; r:keypressed("space"); eq(r.vulcan.vz, vz)
  held.left = true
  for _ = 1, 600 do r:keypressed("space"); r:update(1 / 60); assert(not r:_blocked(r.vulcan.x, r.vulcan.y), "in a wall") end
end)
test("Space in a mini-game does not make Vulcan jump behind it", function()
  local r = newRoom(1)
  r.puzzles:start("sheep", {}, function() end)
  r:keypressed("space"); eq(r.vulcan:airborne(), false)
end)
test("stickers: counted, earned once, saved, shown one after the other", function()
  local r = newRoom(3); outside(r)
  local saved
  r.onProgress = function(k, v) if k == "stickers" then saved = v end end
  for _ = 1, 12 do r:jump(); airTime(r) end
  eq(r.stickers.jump, 10); eq(saved.jump, 10)
  eq(#r.stickerCards <= 1, true)
  r.stickerCards = {}
  for _ = 1, 9 do r:_sticker("photo"); r:_sticker("storm") end
  eq(#r.stickerCards, 2)
  for _ = 1, 90 do r:update(0.1) end
  eq(#r.stickerCards, 0)
end)
test("every sticker can be earned through the game itself", function()
  local src = io.open("src/room_scene.lua"):read("*a")
  for _, st in ipairs(Stickers) do assert(src:find('_sticker("' .. st.id .. '")', 1, true), st.id) end
  eq(#Stickers, 8)
end)
test("winning the photo job counts; losing does not", function()
  local r = newRoom(2)
  local m = r:machineById("photo")
  r.vulcan.x, r.vulcan.y = r:spotNear(m); r.outside = true
  r:_startPuzzle(m); r.puzzles.active:lose("x")
  for _ = 1, 40 do r:update(0.1) end
  eq(r.stickers.photo, nil)
  r:_startPuzzle(m); r.puzzles.active:solve()
  for _ = 1, 40 do r:update(0.1) end
  eq(r.stickers.photo, 1); eq(r.stickers.win, 1)
end)
test("sticker counts survive saving; broken data is ignored; Start over keeps them", function()
  local Store = require("src.store")
  local files = {}
  Store.backend = { read = function(n) return files[n] end, write = function(n, t) files[n] = t return true end }
  Progress.saveStickers({ jump = 7, cook = 2 })
  Progress.startOver(); Progress.stickers = ""; Progress.load()
  eq(Progress.stickerCounts().jump, 7); eq(Progress.stickerCounts().cook, 2)
  Store.backend = nil
  eq(Progress.parse("stickers=<x>\n").stickers, "")
end)
test("sticker texts are translated and can be clicked in the tablet", function()
  local HUD = require("src.ui.hud")
  local ar = require("src.i18n_ar"); local dict = ar.strings or ar
  for i, st in ipairs(Stickers) do
    assert(dict[st.name] and dict[st.how], "no Arabic for " .. st.name)
    eq(HUD.stickerAt(300 + 50 + (i - 1) * 66, HUD.STICKER_Y).id, st.id)
  end
end)
T.finish()
