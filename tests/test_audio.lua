-- Audio decisions (plain Lua): music state, floor surfaces, machine emitters
-- and the sound events the room queues. Playback itself needs Love2D.
-- Run from the repository root:  lua tests/test_audio.lua

package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Audio = require("src.audio")
local Room = require("src.room_scene")
local Map = require("src.station_map")

local function emitter(id) for _, e in ipairs(Audio.EMITTERS) do if e.id == id then return e end end end

test("music: ambient when healthy, tension on warnings, crisis on storms and criticals", function()
  local ls = T.still(); ls.dust:enterCabin(); ls:_afterAction()
  eq(Audio.musicState(ls), "ambient")
  ls.battery = 65; ls:_afterAction(); eq(Audio.musicState(ls), "tension", "power < 70%")
  ls.battery = 90; T.setAir(ls, 19.0, 0.04)
  assert(ls.air.airQuality < 50 or ls.air.airStatus ~= "good")
  eq(Audio.musicState(ls), "tension", "air quality")
  T.setAir(ls, 21, 0.04); ls.sealedWaste = 50; eq(Audio.musicState(ls), "tension", "waste 50%")
  ls.sealedWaste = 0; ls:triggerRadiationWarning(); eq(Audio.musicState(ls), "crisis", "storm countdown")
  local ls2 = T.still(); ls2.dust:enterCabin(); T.setAir(ls2, 17, 0.04)
  eq(Audio.musicState(ls2), "crisis", "O2 critical")
end)

test("music follows the place: menu after the win, Moon outside, its own tune in mini-games", function()
  local r = Room.new({ isDown = function() return false end, campaign = true, puzzles = true })
  r:reset(3); r.outside = false
  eq(Audio.musicState(r.ls, r), "ambient")
  r.outside = true; eq(Audio.musicState(r.ls, r), "moon")
  r.puzzles:start("pipes", {}, function() end); eq(Audio.musicState(r.ls, r), "puzzle")
  r.ls:triggerRadiationWarning(); eq(Audio.musicState(r.ls, r), "crisis", "a storm is always heard")
  r.missionComplete = true; eq(Audio.musicState(r.ls, r), "menu")
end)

test("every sound the game asks for exists as a file", function()
  local function exists(n) for _, e in ipairs({ ".ogg", ".wav" }) do local f = io.open("assets/audio/" .. n .. e, "rb"); if f then f:close() return true end end end
  for _, n in pairs(Audio.MUSIC) do assert(exists(n), n) end
  local known = {}
  for _, n in ipairs(Audio.SFX) do known["sfx_" .. n] = true; assert(exists("sfx_" .. n), n) end
  for n in pairs(Audio.DUCK) do assert(known[n], n) end
  for _, e in ipairs(Audio.EMITTERS) do assert(exists(e.sound) and (not e.brokenSound or exists(e.brokenSound)), e.id) end
  for _, f in ipairs({ "main.lua", "src/room_scene.lua", "src/menu_scene.lua" }) do
    for n in io.open(f):read("*a"):gmatch('"(sfx_%a+)') do assert(known[n], f .. " plays " .. n .. ", which is not loaded") end
  end
end)

test("mini-games chime per step (higher and higher), say oops on mistakes, and never chatter", function()
  eq(Audio.parse("sfx_ok"), "sfx_ok"); eq(select(2, Audio.parse("sfx_good@1.25")), 1.25)
  local function play(id, act, seconds)
    local r = Room.new({ isDown = function() return false end, campaign = true, puzzles = true })
    r:reset(8); math.randomseed(2); r.puzzles:start(id, {}, function() end)
    local good, oops, last = 0, 0, 0
    for k = 1, seconds * 60 do
      r.sounds = {}
      if act then act(r.puzzles.active, k) end
      r:update(1 / 60)
      for _, s in ipairs(r.sounds) do
        local n, pitch = Audio.parse(s)
        if n == "sfx_good" then good = good + 1; assert(pitch >= last, "the chimes climb"); last = pitch elseif n == "sfx_oops" then oops = oops + 1 end
      end
    end
    return good, oops
  end
  for _, id in ipairs({ "oven", "gasmix", "spectrum", "oscillo", "scrub", "brush", "panels" }) do assert(play(id, nil, 4) <= 1, id .. " chatters") end
  local good, oops = play("chemmix", function(p, k)
    if k % 60 == 0 then p:load(p.sequence[#p.loaded + 1]) elseif k == 30 then p:load(p.sequence[1] == "B" and "Y" or "B") end
  end, 3.5)
  eq(good, 3); eq(oops, 1)
end)

test("footstep surfaces: metal deck, rubber mats, lunar regolith", function()
  eq(Audio.surfaceAt(Map.START_X, Map.START_Y), "regolith")
  eq(Audio.surfaceAt(-600, 1200), "regolith")
  eq(Audio.surfaceAt(300, 400), "rubber")     -- power room
  eq(Audio.surfaceAt(300, 1850), "rubber")    -- battery bank
  eq(Audio.surfaceAt(1240, 400), "metal")     -- water bay
  eq(Audio.surfaceAt(735, 900), "metal")      -- corridor
end)

test("machine loops: louder close by, silent outside / locked / far away", function()
  local r = Room.new({ isDown = function() return false end })
  local air = emitter("air")
  local x, y = air.at()
  r.vulcan.x, r.vulcan.y, r.outside = x, y, false
  local close = Audio.emitterGain(air, r.ls, r)
  r.vulcan.x, r.vulcan.y = x + 400, y
  local mid = Audio.emitterGain(air, r.ls, r)
  r.vulcan.x, r.vulcan.y = x + 2000, y
  eq(Audio.emitterGain(air, r.ls, r), 0)
  assert(close > mid and mid > 0, "volume should fall with distance")
  r.outside = true; eq(Audio.emitterGain(air, r.ls, r), 0)
  local c = Room.new({ isDown = function() return false end, campaign = true })
  c.vulcan.x, c.vulcan.y = x, y
  eq(Audio.emitterGain(air, c.ls, c), 0, "locked room is quiet")
end)

test("broken variants and the storm siren follow the systems", function()
  local ls = T.still(); ls.dust:enterCabin(); ls:_afterAction()
  eq(emitter("air").broken(ls), false)
  T.setAir(ls, 17, 0.04); eq(emitter("air").broken(ls), true)
  eq(emitter("siren").volume(ls), 0)
  ls:triggerRadiationWarning(); assert(emitter("siren").volume(ls) > 0)
end)

test("the room queues UI sounds; audio without Love2D is a safe no-op", function()
  local r = Room.new({ isDown = function() return false end })
  local m = r:machineById("oxygen")
  r.vulcan.x, r.vulcan.y = r:spotNear(m); r:clickStation(m)
  eq(r.sounds[#r.sounds], "sfx_ok")
  r.vulcan.x, r.vulcan.y = Map.START_X, Map.START_Y; r:clickStation(m)
  eq(r.sounds[#r.sounds], "sfx_error")
  local a = Audio.new()
  eq(a.enabled, false)
  a:update(0.1, r); eq(#r.sounds, 0)
end)

test("footsteps land on the walk cycle's foot contacts (2 per cycle)", function()
  local Vulcan = require("src.vulcan")
  local contacts, last = 0, nil
  for i = 0, 99 do
    local p = Audio.stepPhase(i * 0.02, Vulcan.FRAME_TIME)
    if p ~= last and Audio.isFootContact(p) then contacts = contacts + 1 end
    last = p
  end
  -- 2 s of walking = 3.57 walk cycles -> 7 or 8 steps
  assert(contacts >= 7 and contacts <= 8, "steps: " .. contacts)
end)

test("menu buttons tick on hover and click when pressed", function()
  local Menu = require("src.menu_scene")
  local heard = {}
  local m = setmetatable({ state = "menu", t = 0, buttons = {}, stars = {}, astroState = { angle = 0, x = 100, y = 100, vx = 0, vy = 0 },
    sound = function(n) heard[#heard + 1] = n end }, Menu)
  m.hit = function(_, x) return x > 0 and "start" or nil end
  m:update(0.1, 10, 10); m:update(0.1, 10, 10)
  eq(#heard, 1); eq(heard[1], "sfx_hover")
  m:mousepressed(10, 10, 1)
  eq(heard[2], "sfx_click"); eq(m.state, "briefing")
  local quit = false
  m.state = "menu"; m.onQuit = function() quit = true end
  m.hit = function() return "abort" end
  m:mousepressed(10, 10, 1)
  eq(quit, false, "waits for the click to be heard"); m:update(0.25, -1, -1); eq(quit, true)
end)

test("no footstep is lost when a slow frame skips walk frames", function()
  local ft = require("src.vulcan").FRAME_TIME
  -- one big jump over two contacts still counts them
  eq(Audio.contactsBetween(0.01, 0.01 + 4 * ft, ft), 2)
  eq(Audio.contactsBetween(0.30, 0.31, ft), 0)
  -- summed over many tiny or large steps the total is the same
  local function total(step)
    local n, a = 0, 0
    while a < 3 do n = n + Audio.contactsBetween(a, a + step, ft); a = a + step end
    return n
  end
  eq(total(0.005), total(0.09))
end)

T.finish()
