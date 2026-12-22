--[[
  Audio manager
  =============
  Three channels, each with its own volume:
    music   : looping tracks that cross-fade with what is happening
                menu     - main menu and MISSION COMPLETE
                ambient  - normal life in the station
                moon     - outside on the Moon
                puzzle   - during a mini-game
                tension  - power < 70 %, air quality < 50 %, waste >= 50 %,
                           or any system in danger
                crisis   - radiation warning / storm, or anything critical
              (made by tools/build_music.py; softer for a moment when a
              reward sound plays)
    ambient : machine loops placed in the world (air, water, power, hopper,
              storm siren); louder near the machine, "broken" variants when
              that system is failing
    sfx     : footsteps (metal deck / rubber mats / lunar regolith) and UI
              sounds, each action its own (tools/build_audio.py)

  Sounds are loaded by NAME from assets/audio/<name>.ogg or .wav, so real or
  AI-generated recordings can replace the synthesised ones (tools/build_audio.py)
  without code changes.

  The decision functions (musicState, surfaceAt, emitters) are pure and are
  tested in plain Lua; playback is skipped when love.audio is missing.
]]
local Map = require("src.station_map")

local Audio = {}
Audio.__index = Audio

Audio.VOLUME = { music = 0.8, ambient = 0.4, sfx = 0.8 }
Audio.FADE_SECONDS = 1.0         -- music cross-fade time
Audio.STEP_VOLUME = { metal = 0.32, rubber = 0.45, regolith = 0.5 }
Audio.HEAR_RADIUS = 650          -- machines are silent beyond this distance
Audio.MUSIC = { menu = "music_menu", ambient = "music_ambient", moon = "music_moon", puzzle = "music_puzzle",
  tension = "music_tension", crisis = "music_crisis" }
Audio.SFX = { "ok", "error", "unlock", "door", "click", "hover", "win", "cheer", "lose", "good", "oops", "sticker", "rock",
  "jump", "land", "tablet", "tap", "time", "alert" }
-- reward sounds: the music steps back for this many seconds
Audio.DUCK = { sfx_win = 3.2, sfx_cheer = 1.3, sfx_sticker = 1.1, sfx_unlock = 1.2, sfx_alert = 1.0, sfx_lose = 1.0 }
Audio.DUCK_LEVEL = 0.35

------------------------------------------------------------------------------
-- Pure decisions
------------------------------------------------------------------------------

-- Footsteps follow the walk animation (cycle 1-2-3-2): a boot touches the
-- floor on frames 1 and 3, i.e. cycle positions 0 and 2.
function Audio.stepPhase(anim, frameTime)
  return math.floor(anim / frameTime) % 4
end
-- How many boot contacts happened while the animation went from a0 to a1?
-- (counts every one, even if a slow frame jumped over several walk frames)
function Audio.contactsBetween(a0, a1, frameTime)
  if a1 < a0 then return 0 end
  return math.floor(a1 / frameTime / 2) - math.floor(a0 / frameTime / 2)
end
function Audio.isFootContact(phase) return phase == 0 or phase == 2 end

local function isBad(status) return status == "danger" or status == "critical" end

-- "ambient" | "tension" | "crisis"; with the room also "menu" | "moon" | "puzzle"
function Audio.musicState(ls, room)
  if room and room.missionComplete then return "menu" end
  if ls.missionFailed then return "ambient" end
  if ls.radiation.phase ~= "clear" or ls:isAnyCritical() then return "crisis" end
  if ls.battery < 70 or ls.air.airQuality < 50 or ls.sealedWaste >= 50 or ls.urine >= 50
      or isBad(ls.air.airStatus) or isBad(ls.waterStatus) or isBad(ls.powerStatus)
      or isBad(ls.dust.cabinStatus) or isBad(ls.human.healthStatus) then
    return "tension"
  end
  if room and room.puzzles and room.puzzles:isOpen() then return "puzzle" end
  if room and room.outside then return "moon" end
  return "ambient"
end

-- Floor under Vulcan: "regolith" outside, "rubber" in the power rooms, else "metal"
function Audio.surfaceAt(x, y)
  if Map.isOutside(x, y) then return "regolith" end
  local r = Map.roomAt(x, y)
  if r and (r.id == "power" or r.id == "batteries") then return "rubber" end
  return "metal"
end

local function centre(id)
  local r = Map.roomById(id)
  return r.x + r.w / 2, r.y + r.h / 2
end

-- World sound emitters. volume(ls, room) -> 0..1 base loudness; broken(ls)
-- -> true to play the failing variant.
Audio.EMITTERS = {
  { id = "air", room = "air", sound = "loop_air", brokenSound = "loop_air_broken",
    at = function() return centre("air") end,
    volume = function() return 0.8 end,
    broken = function(ls) return isBad(ls.air.airStatus) or ls.battery <= 0 end },
  { id = "water", room = "water", sound = "loop_water", brokenSound = "loop_water_broken",
    at = function() return centre("water") end,
    volume = function() return 0.7 end,
    broken = function(ls) return isBad(ls.waterStatus) or ls.battery <= 0 end },
  { id = "power", room = "power", sound = "loop_power",
    at = function() return centre("power") end,
    volume = function() return 0.8 end },
  { id = "batteries", room = "batteries", sound = "loop_power",
    at = function() return centre("batteries") end,
    volume = function(ls) return 0.4 + 0.5 * ls.battery / 100 end },
  { id = "hopper", room = "comms", sound = "loop_hopper",
    at = function() return centre("comms") end,
    volume = function(ls, room)
      local m = room and room:machineById("regolith")
      return m and math.min(1, m.act * 2) or 0
    end },
  { id = "siren", room = "comms", sound = "loop_siren", everywhere = 0.18,
    at = function() return centre("comms") end,
    volume = function(ls) return ls.radiation.phase ~= "clear" and 0.6 or 0 end },
}

-- Loudness of one emitter heard by Vulcan (0..1)
function Audio.emitterGain(e, ls, room)
  if room and room.missionComplete then return 0 end -- the station rests after the win
  local base = e.volume(ls, room)
  if base <= 0 then return 0 end
  if room and room.isRoomLocked and room:isRoomLocked(e.room) then return 0 end
  local v = room and room.vulcan
  if not v then return base end
  if room.outside then return base * (e.everywhere or 0) * 0.6 end
  local x, y = e.at()
  local d = math.sqrt((v.x - x) ^ 2 + (v.y - y) ^ 2)
  local near = math.max(0, 1 - d / Audio.HEAR_RADIUS) ^ 1.6
  return base * math.max(near, e.everywhere or 0)
end

------------------------------------------------------------------------------
-- Playback (love.audio)
------------------------------------------------------------------------------

function Audio.new()
  local self = setmetatable({}, Audio)
  self.enabled = love ~= nil and love.audio ~= nil
  self.muted = false
  self.state = "ambient"
  self.music, self.loops, self.sfx = {}, {}, {}
  self.musicGain, self.duckTime, self.duckGain = {}, 0, 1
  for state in pairs(Audio.MUSIC) do self.musicGain[state] = 0 end
  self.loopGain = {}
  self.lastPhase = nil
  self.lastX, self.lastY = nil, nil
  if self.enabled then self:_load() end
  return self
end

-- Loads assets/audio/<name>.ogg|.wav from the game folder, or straight from
-- disk when the game runs from somewhere else (like src/assets.lua does).
local function source(name, kind)
  for _, ext in ipairs({ ".ogg", ".wav" }) do
    local path = "assets/audio/" .. name .. ext
    if love.filesystem.getInfo(path) then
      local ok, s = pcall(love.audio.newSource, path, kind)
      if ok then return s end
    end
    local f = io.open(path, "rb")
    if f then
      local bytes = f:read("*a"); f:close()
      local ok, s = pcall(function()
        local data = love.filesystem.newFileData(bytes, name .. ext)
        if kind == "stream" then return love.audio.newSource(love.sound.newDecoder(data), "stream") end
        return love.audio.newSource(love.sound.newSoundData(data), "static")
      end)
      if ok then return s end
    end
  end
  return nil
end

function Audio:_load()
  for state, name in pairs(Audio.MUSIC) do
    local s = source(name, "stream")
    if s then s:setLooping(true); s:setVolume(0); self.music[state] = s end -- (starts when it is needed)
  end
  for _, e in ipairs(Audio.EMITTERS) do
    for _, name in ipairs({ e.sound, e.brokenSound }) do
      if name and not self.loops[e.id .. name] then
        local s = source(name, "static")
        if s then s:setLooping(true); s:setVolume(0); s:play(); self.loops[e.id .. name] = s end
      end
    end
  end
  local names = {}
  for _, n in ipairs(Audio.SFX) do names[#names + 1] = "sfx_" .. n end
  for _, surface in ipairs({ "metal", "rubber", "regolith" }) do
    for i = 1, 3 do names[#names + 1] = "step_" .. surface .. i end
  end
  for _, name in ipairs(names) do self.sfx[name] = source(name, "static") end
end

function Audio:toggleMute()
  self.muted = not self.muted
  return self.muted
end

function Audio:play(name, volume, pitch)
  if not self.enabled or self.muted then return end
  local s = self.sfx[name]
  if not s then return end
  local c = s:clone()
  c:setVolume((volume or 1) * Audio.VOLUME.sfx)
  c:setPitch(pitch or 1)
  c:play()
  if Audio.DUCK[name] then self.duckTime = math.max(self.duckTime, Audio.DUCK[name]) end
end

-- a queued sound can carry a pitch: "sfx_good@1.25"
function Audio.parse(entry)
  local name, pitch = entry:match("^(.-)@([%d%.]+)$")
  return name or entry, tonumber(pitch)
end

local function approach(current, target, rate)
  if current < target then return math.min(target, current + rate) end
  return math.max(target, current - rate)
end

-- Music only (menu, pause). level: 0..1, softer while the game is paused
function Audio:updateMusic(dt, state, level)
  self.state = state
  local rate = dt / Audio.FADE_SECONDS
  self.duckTime = math.max(0, self.duckTime - dt)
  local want = (level or 1) * (self.duckTime > 0 and Audio.DUCK_LEVEL or 1)
  self.duckGain = approach(self.duckGain, want, dt * (want < self.duckGain and 5 or 1.2))
  for st, s in pairs(self.music) do
    self.musicGain[st] = approach(self.musicGain[st], st == state and 1 or 0, rate)
    local g = self.musicGain[st]
    -- only what can be heard is played (six tracks at once would tire a phone)
    if g > 0 and not s:isPlaying() then s:play() elseif g <= 0 and s:isPlaying() then s:pause() end
    s:setVolume(self.muted and 0 or g * g * (3 - 2 * g) * self.duckGain * Audio.VOLUME.music)
  end
end

function Audio:silenceWorld(dt)
  for key, s in pairs(self.loops) do
    self.loopGain[key] = approach(self.loopGain[key] or 0, 0, dt * 2)
    s:setVolume(self.loopGain[key] * Audio.VOLUME.ambient)
  end
end

-- In game: music state, machine loops, footsteps, queued UI sounds
function Audio:update(dt, room)
  if not self.enabled then
    if room then room.sounds = {} end
    return
  end
  local ls = room.ls
  self:updateMusic(dt, Audio.musicState(ls, room))
  -- machine loops
  for _, e in ipairs(Audio.EMITTERS) do
    local gain = Audio.emitterGain(e, ls, room)
    local broken = e.brokenSound and e.broken and e.broken(ls)
    for _, name in ipairs({ e.sound, e.brokenSound }) do
      if name then
        local key = e.id .. name
        local s = self.loops[key]
        if s then
          local want = ((name == e.brokenSound) == (broken and true or false)) and gain or 0
          self.loopGain[key] = approach(self.loopGain[key] or 0, want, dt * 2)
          s:setVolume(self.muted and 0 or self.loopGain[key] * Audio.VOLUME.ambient)
        end
      end
    end
  end
  -- footsteps: on each foot contact of the walk cycle, only when Vulcan
  -- really moves (not while pushing against a wall)
  local v = room.vulcan
  local moved = self.lastX and ((v.x - self.lastX) ^ 2 + (v.y - self.lastY) ^ 2) > 0.04
  if v.moving and moved then
    local ft = require("src.vulcan").FRAME_TIME
    local steps = self.lastAnim and Audio.contactsBetween(self.lastAnim, v.anim, ft) or 1
    if steps > 0 then
      local surface = Audio.surfaceAt(v.x, v.y)
      self:play("step_" .. surface .. love.math.random(1, 3), Audio.STEP_VOLUME[surface], 0.94 + love.math.random() * 0.12)
    end
    self.lastAnim = v.anim
  elseif not v.moving then
    self.lastAnim = nil -- the first step sounds as soon as Vulcan starts walking
  end
  self.lastX, self.lastY = v.x, v.y
  -- UI / event sounds queued by the room
  for _, entry in ipairs(room.sounds or {}) do
    local name, pitch = Audio.parse(entry)
    self:play(name, 1, pitch or (name == "sfx_tap" and 0.95 + love.math.random() * 0.1 or 1))
  end
  room.sounds = {}
end

return Audio
