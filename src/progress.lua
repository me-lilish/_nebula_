--[[
  Saved mission progress (kept between games, see src/store.lua)
  ==============================================================
    level : the level to continue from (a checkpoint: each new level that
            unlocks is saved straight away, so closing the game, a crash or a
            dead phone battery never loses more than the level being played)
    best  : best star rating on MISSION COMPLETE (1 - 3), 0 = not finished
    wins  : how many times the whole mission was completed
    free  : free play - the day to continue from (0 = not in free play)
    rocks : Moon rocks found, as one digit per rock (0 / 1)

    stickers : counts towards each sticker, "jump:3,cook:1" (src/stickers.lua)

  Pure Lua (Store does the file / browser work).
]]
local Store = require("src.store")

local Progress = { NAME = "progress", MAX_LEVEL = 8 }
Progress.level, Progress.best, Progress.wins = 1, 0, 0
Progress.free, Progress.rocks, Progress.stickers = 0, "", ""

local function int(v, lo, hi, default)
  v = tonumber(v)
  if not v or v ~= v or v ~= math.floor(v) or v < lo or v > hi then return default end
  return v
end

-- text -> { level, best, wins }; anything broken or missing falls back to a new game
function Progress.parse(text)
  local p = { level = 1, best = 0, wins = 0, free = 0, rocks = "", stickers = "" }
  for k, v in (text or ""):gmatch("(%w+)=([^\n]*)") do
    if k == "level" then p.level = int(v, 1, Progress.MAX_LEVEL, 1)
    elseif k == "best" then p.best = int(v, 0, 3, 0)
    elseif k == "wins" then p.wins = int(v, 0, 1e9, 0)
    elseif k == "free" then p.free = int(v, 0, 1e6, 0)
    elseif k == "rocks" then p.rocks = v:match("^[01]+$") and v:sub(1, 64) or ""
    elseif k == "stickers" then p.stickers = v:match("^[%a:%d,]+$") and v:sub(1, 400) or "" end
  end
  return p
end

function Progress.serialize(p)
  return string.format("level=%d\nbest=%d\nwins=%d\nfree=%d\nrocks=%s\nstickers=%s\n", p.level, p.best, p.wins, p.free or 0, p.rocks or "", p.stickers or "")
end

function Progress.load()
  local p = Progress.parse(Store.read(Progress.NAME))
  Progress.level, Progress.best, Progress.wins = p.level, p.best, p.wins
  Progress.free, Progress.rocks, Progress.stickers = p.free, p.rocks, p.stickers
  return Progress
end

function Progress.save()
  return Store.write(Progress.NAME, Progress.serialize(Progress))
end

-- a new level unlocked: continue from here next time
function Progress.reachLevel(level)
  level = int(level, 1, Progress.MAX_LEVEL, nil)
  if not level or level == Progress.level then return end
  Progress.level = level
  Progress.save()
end

-- the whole mission is done: keep the best stars, next game starts at Level 1
function Progress.finish(stars)
  Progress.best = math.max(Progress.best, int(stars, 1, 3, 1))
  Progress.wins = Progress.wins + 1
  Progress.level = 1
  Progress.save()
end

-- free play: continue from this day next time
function Progress.reachFreeDay(day)
  Progress.free = int(day, 0, 1e6, 0)
  Progress.save()
end

-- Moon rock number i was found; foundRocks() -> { [i] = true }
function Progress.addRock(i)
  local found = Progress.foundRocks()
  found[i] = true
  local t = {}
  for k = 1, math.max(i, #Progress.rocks) do t[k] = found[k] and "1" or "0" end
  Progress.rocks = table.concat(t)
  Progress.save()
end
function Progress.foundRocks()
  local found = {}
  for k = 1, #Progress.rocks do if Progress.rocks:sub(k, k) == "1" then found[k] = true end end
  return found
end

-- sticker counts: { jump = 3, ... }
function Progress.stickerCounts()
  local c = {}
  for id, n in Progress.stickers:gmatch("(%a+):(%d+)") do c[id] = math.min(tonumber(n), 1e6) end
  return c
end
function Progress.saveStickers(counts)
  local t = {}
  for id, n in pairs(counts) do t[#t + 1] = id .. ":" .. n end
  table.sort(t)
  Progress.stickers = table.concat(t, ",")
  Progress.save()
end

-- "Start over" in the pause menu (stars, wins, Moon rocks and stickers are kept)
function Progress.startOver()
  Progress.level, Progress.free = 1, 0
  Progress.save()
end

function Progress.hasSave() return Progress.level > 1 or Progress.free > 0 end

return Progress
