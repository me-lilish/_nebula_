--[[
  In-game HUD (screen space, 1280 x 720), styled after the team's menu:
  cut-corner navy panels with cyan edges, Bahnschrift text, drawn icons.
    clock card (top-left) | guide / emergency banner (top-centre)
    7 system cards (right) | minimap (bottom-left) | news ticker (bottom)
]]
local Theme = require("src.ui.theme")
local Icons = require("src.ui.icons")
local Map = require("src.station_map")
local Layout = require("src.ui.layout")
local C = Theme.C

local Stickers = require("src.stickers")
local HUD = {}

HUD.PANEL_X, HUD.PANEL_W = 1030, 240
HUD.PAUSE = { x = 1236, y = 114, r = 30, hit = 48 } -- pause button (mouse + touch); hit = thumb-sized touch area
HUD.MINIMAP = { x = 14, y = 720 - 182, size = 168 }

local function f0(x) return math.floor(x + 0.5) end
local function statusColor(s) return Theme.STATUS[s] or C.cyan end

local function card(y, h, icon, iconColor, status, title, value, frac, msg, t)
  local lg = love.graphics
  local x, w = HUD.PANEL_X + Layout.RX, HUD.PANEL_W -- right group
  local col = statusColor(status)
  local alarm = status == "critical" or status == "danger"
  Theme.panel(x, y, w, h, { cut = 10, edge = alarm and col or C.cyanMid, edgeAlpha = alarm and (0.6 + 0.4 * math.sin(t * 6)) or 0.9 })
  Theme.set(col); lg.rectangle("fill", x + 3, y + 12, 4, h - 24, 2, 2)
  -- icon bubble
  Theme.set(C.spaceDeep); lg.circle("fill", x + 32, y + 30, 21)
  Theme.set(col); lg.setLineWidth(2); lg.circle("line", x + 32, y + 30, 21); lg.setLineWidth(1)
  Icons.draw(icon, x + 32, y + 30, 26, iconColor)
  lg.setFont(Theme.font(14)); Theme.set(C.cyanLight)
  lg.print(title, x + 60, y + 7)
  local vs = 17
  while vs > 11 and require("src.i18n").width(Theme.font(vs), value) > w - 68 do vs = vs - 1 end
  lg.setFont(Theme.font(vs)); Theme.set(C.white)
  lg.print(value, x + 60, y + 26)
  Theme.meter(x + 60, y + 50, w - 74, 7, frac, col)
  local size, I18n = 12, require("src.i18n") -- (long messages shrink a little, then use two lines)
  while size > 10 and I18n.width(Theme.font(size), msg or "") > w - 22 do size = size - 1 end
  lg.setFont(Theme.font(size)); Theme.set(C.offWhite, 0.9)
  lg.printf(msg or "", x + 12, y + 58, w - 16, "left")
end

function HUD.drawCards(ls, t)
  local y, h, gap = 10, 82, 4
  local function row(i) return y + (i - 1) * (h + gap) end
  local a = ls:getAirFeedback()
  card(row(1), h, "air", C.oxygen, a.status, "AIR",
    string.format("O2 %.1f%%  CO2 %.2f%%", ls.air.oxygenPercent, ls.air.carbonDioxidePercent),
    ls.air.airQuality / 100, a.message, t)
  local w = ls:getWaterFeedback()
  card(row(2), h, "water", C.water, w.status, "WATER",
    string.format("Drink %d%%  O2 line %d", f0(ls.potableWater), f0(ls.processWater)),
    ls.potableWater / 100, w.message, t)
  local d = ls:getDustFeedback()
  card(row(3), h, "clean", C.cyanLight, d.cabinStatus, "CABIN CLEANLINESS",
    string.format("%d%%  (filter %d)", f0(d.cleanliness), ls.dust.filterUses),
    d.cleanliness / 100, d.cabinMessage, t)
  local p = ls:getPowerFeedback()
  card(row(4), h, "power", C.power, p.status, "POWER",
    ls.powerSaver and string.format("Battery %d%%  %s", f0(ls.battery), "SAVER") or string.format("Battery %d%%", f0(ls.battery)),
    ls.battery / 100, string.format("Sun +%d/min  Use -%d/min", f0(p.genPerMin), f0(p.usePerMin)), t)
  local fd = ls:getFoodFeedback()
  card(row(5), h, "food", C.food, fd.status, "FOOD",
    string.format("%d%%  Plants %d%%", f0(ls.food), math.floor(ls.growth)),
    ls.food / 100, fd.greenhouse, t)
  local hm = ls:getHumanFeedback()
  card(row(6), h, "health", C.critical, hm.status, "VULCAN",
    string.format("Health %d", f0(ls.human.health)), ls.human.health / 100, hm.message, t)
  local r = ls:getRadiationFeedback()
  card(row(7), h, "radiation", C.caution, r.status, "RADIATION",
    string.format("%s  Shields %d/%d", r.phase:upper(), r.deployed, r.total), r.deployed / r.total, r.message, t)
  -- (values use a smaller font so every card fits)
end

-- The three things that keep the base alive: air, water, power. A box only
-- appears once that system is the child's own job (before that Mission
-- Control runs it and a box would just sit there). Each says how it is doing
-- in one word and, when clicked, what it means and which machine fixes it.
local AIR_WORDS = { good = "FRESH", caution = "STUFFY", danger = "BAD!", critical = "DANGER!" }
local WATER_WORDS = { good = "PLENTY", caution = "GET MORE", danger = "LOW!", critical = "EMPTY!" }
local POWER_WORDS = { good = "FULL", caution = "OK", danger = "LOW!", critical = "EMPTY!" }
function HUD.vitalItems(ls, autopilot)
  autopilot = autopilot or {}
  local air, water, power = ls:getAirFeedback().status, ls:getWaterFeedback().status, ls:getPowerFeedback().status
  local all = {
    { id = "water", icon = "water", title = "WATER", word = WATER_WORDS[water], frac = ls.potableWater / 100, status = water, color = C.water,
      off = autopilot.water, help = "This is our clean water, for drinking and making oxygen. Low? Run the Water Recycler!" },
    { id = "air", icon = "air", title = "AIR", word = AIR_WORDS[air], frac = ls.air.airQuality / 100, status = air, color = C.oxygen,
      off = autopilot.air, help = "This is the air we breathe. Stuffy? Use the Oxygen Generator and the CO2 Scrubber!" },
    { id = "power", icon = "power", title = "BATTERY", word = POWER_WORDS[power], frac = ls.battery / 100, status = power, color = C.power,
      off = autopilot.power, help = "The battery runs every machine. The Sun fills it by day. Low? Aim the solar panels!" },
  }
  local items = {}
  for _, it in ipairs(all) do if not it.off then items[#items + 1] = it end end
  -- from the right edge inwards
  for i, it in ipairs(items) do it.x, it.y, it.w, it.h = 1272 - (#items - i + 1) * 130, 8, 124, 58 end
  return items
end

function HUD.vitalAt(ls, autopilot, x, y)
  for _, it in ipairs(HUD.vitalItems(ls, autopilot)) do
    if x >= it.x and x <= it.x + it.w and y >= it.y and y <= it.y + it.h then return it end
  end
end

function HUD.drawVitals(ls, t, autopilot)
  local lg = love.graphics
  for _, it in ipairs(HUD.vitalItems(ls, autopilot)) do
    local col = statusColor(it.status)
    local bad = it.status == "danger" or it.status == "critical"
    Theme.panel(it.x, it.y, it.w, it.h, { cut = 8, edge = col, edgeAlpha = bad and 0.6 + 0.4 * math.sin(t * 7) or 1, lineWidth = bad and 4 or 2 })
    Theme.set(col, 0.22); lg.circle("fill", it.x + 24, it.y + 24, 18)
    Icons.draw(it.icon, it.x + 24, it.y + 24, bad and 28 + 3 * math.sin(t * 7) or 28, it.color)
    lg.setFont(Theme.font(12)); Theme.set(C.cyanLight); lg.printf(it.title, it.x + 44, it.y + 5, it.w - 48, "center")
    local size = 17
    while size > 11 and require("src.i18n").width(Theme.font(size), it.word) > it.w - 48 do size = size - 1 end
    lg.setFont(Theme.font(size)); Theme.set(bad and C.critical or C.white)
    lg.printf(it.word, it.x + 43, it.y + 30 - Theme.font(size):getHeight() / 2, it.w - 46, "center")
    Theme.meter(it.x + 10, it.y + 46, it.w - 20, 7, it.frac, it.color)
    -- charging (Sun) or running down (night)
    if it.id == "power" then Icons.draw(ls:isSunUp() and "sun" or "moon", it.x + it.w - 14, it.y + 13, 14, ls:isSunUp() and C.power or C.cream) end
  end
end

-- Vulcan's own needs (bottom-left group): health, food and sleep
function HUD.drawHealth(ls)
  local lg = love.graphics
  local h = ls.human
  local c = h.config
  Theme.panel(14, 608, 176, 92, { cut = 10, edge = statusColor(h.healthStatus) })
  lg.setFont(Theme.font(14)); Theme.set(C.white); lg.printf("VULCAN", 18, 612, 168, "center")
  local awake = 1 - math.min(1, math.max(0, h.timeAwake or 0) / (18 * c.HOUR_SEC))
  local rows = {
    { "health", h.health / 100, C.critical },
    { "food", 1 - math.min(1, h.timeSinceFood / (16 * c.HOUR_SEC)), C.food },
    { "moon", awake, C.cream },
  }
  for i, r in ipairs(rows) do
    local y = 640 + (i - 1) * 20
    Icons.draw(r[1], 34, y, 18, r[3])
    Theme.meter(52, y - 5, 122, 10, r[2], r[2] < 0.15 and C.critical or r[3])
  end
end

-- keyboard reminder (bottom-right group; on phones the touch buttons are there)
function HUD.drawKeysHint()
  if HUD.touchMode then return end
  local lg = love.graphics
  Theme.panel(1114, 652, 152, 44, { cut = 8, edge = C.cyanMid })
  lg.setFont(Theme.font(14)); Theme.set(C.cyanLight); lg.printf("SPACE  jump", 1118, 655, 144, "center"); lg.printf("TAB  tablet", 1118, 674, 144, "center")
end

function HUD.drawClock(ls, outside, playDay)
  local lg = love.graphics
  local day, hour, minute = ls:clock()
  day = playDay or day -- (the day being played, also after midnight)
  Theme.panel(14, 10, 210, 46, { cut = 10 })
  local sun = ls:isSunUp()
  Icons.draw(sun and "sun" or "moon", 40, 33, 30, sun and C.power or C.cream)
  lg.setFont(Theme.font(22)); Theme.set(C.white)
  lg.print(string.format("DAY %d  %02d:%02d", day, hour, minute), 64, 19)
  if outside then
    Theme.panel(14, 120, 210, 30, { cut = 8, edge = C.caution })
    lg.setFont(Theme.font(14)); Theme.set(C.caution); lg.printf("ON THE MOON SURFACE", 14, 127, 210, "center")
  end
end

-- Today: the system of the day and one icon per job (green tick = done)
local TASK_ICON = { foodstation = "food", toilet = "clean", sleep = "moon", vitals = "health", outside = "sun", photo = "sun", ice = "water",
  dome = "food", scrap = "power", rocks = "air", panels = "power", dustoff = "clean", entrance = "clean", trace = "clean", water = "water",
  valves = "water", growlight = "food", greenhouse = "food", foodstorage = "food", compost = "food", recycle = "power", oxygen = "air",
  co2 = "air", recycler = "air", battery = "power", solar = "sun", regolith = "radiation", shield = "radiation" }
function HUD.drawLevel(mission, t)
  local lg = love.graphics
  local x, y, w, h = 14, 62, 210, 54
  local lv = mission:currentLevel()
  Theme.panel(x, y, w, h, { cut = 10, edge = C.cyan })
  local title = mission.freeDay and "FREE PLAY" or (mission:isComplete() and "ALL DAYS DONE!" or lv.name)
  local size = 14
  while size > 10 and require("src.i18n").width(Theme.font(size), title) > w - 22 do size = size - 1 end
  lg.setFont(Theme.font(size)); Theme.set(C.cyan)
  lg.print(title, x + 12, y + 5)
  local tasks = mission.tasks or {}
  local step = math.min(26, (w - 24) / math.max(1, #tasks))
  for i, task in ipairs(tasks) do
    local px, py = x + 22 + (i - 1) * step, y + 38
    local done = i < mission.task or mission:isComplete()
    local cur = i == mission.task and not mission:isComplete()
    if cur then Theme.set(C.cyan, 0.35 + 0.25 * math.sin(t * 5)); lg.circle("fill", px, py, 14) end
    Icons.draw(TASK_ICON[task.station or "regolith"] or "alert", px, py, cur and 22 or 17, done and C.good or (cur and C.white or C.metalShade))
    if done then Theme.set(C.good); lg.setLineWidth(3); lg.line(px - 1, py + 7, px + 3, py + 11, px + 10, py + 2); lg.setLineWidth(1) end
  end
end

-- Mission Tablet: today's timetable and the Moon rock collection
local PLAN = { x = 300, y = 62, w = 560, h = 626 }
HUD.STICKER_Y = PLAN.y + 558
local function stickerX(i) return PLAN.x + 50 + (i - 1) * 66 end
function HUD.inPlan(x, y) return x >= PLAN.x and x <= PLAN.x + PLAN.w and y >= PLAN.y and y <= PLAN.y + PLAN.h end
function HUD.stickerAt(x, y)
  for i, st in ipairs(Stickers) do
    if math.abs(x - stickerX(i)) <= 32 and math.abs(y - HUD.STICKER_Y) <= 36 then return st end
  end
end

-- one round sticker; have = earned (coloured) or still grey
function HUD.drawSticker(st, x, y, r, have, t)
  local lg = love.graphics
  Theme.set(C.white, have and 1 or 0.25); lg.circle("fill", x, y, r)
  Theme.set(have and C.caution or C.metalDark); lg.circle("fill", x, y, r * 0.88)
  Theme.set(have and Theme.hex("#2B3B78") or C.spaceDeep); lg.circle("fill", x, y, r * 0.76)
  local img = st.image and require("src.assets").image("assets/" .. st.image .. ".png")
  if img then
    local k = r * 1.15 / math.max(img:getWidth(), img:getHeight())
    if have then lg.setColor(1, 1, 1) else lg.setColor(0.6, 0.64, 0.8, 0.75) end
    lg.draw(img, x, y, 0, k, k, img:getWidth() / 2, img:getHeight() / 2)
  elseif st.rock then
    require("src.puzzles.outdoor").drawRock(x, y + r * 0.1, r / 62, Theme.hex(have and "#F08A2E" or "#4A5070"), have, t)
  else
    local pts = {}
    for i = 0, 9 do
      local a, rr = -math.pi / 2 + i * math.pi / 5, (i % 2 == 0) and r * 0.6 or r * 0.27
      pts[#pts + 1] = x + math.cos(a) * rr; pts[#pts + 1] = y + math.sin(a) * rr
    end
    Theme.set(have and C.caution or C.metalDark)
    for _, tri in ipairs(love.math.triangulate(pts)) do lg.polygon("fill", tri) end
  end
end

-- "NEW STICKER!" pops up for a few seconds (the game goes on behind it)
function HUD.drawStickerCard(card, t)
  local lg = love.graphics
  local st = card.sticker
  local pop = math.min(1, card.t * 4)
  local a = math.min(pop, (4 - card.t) * 3)
  local x, y, w, h = 420, 120, 440, 128
  Theme.panel(x, y, w, h, { cut = 20, fill = C.space, alpha = 0.96 * a, edge = C.caution, lineWidth = 3 })
  if a < 0.9 then return end
  for i = 0, 11 do -- rays
    local g = i * math.pi / 6 + t * 0.6
    Theme.set(C.caution, 0.25); lg.setLineWidth(6)
    lg.line(x + 72 + math.cos(g) * 52, y + 64 + math.sin(g) * 52, x + 72 + math.cos(g) * 62, y + 64 + math.sin(g) * 62)
  end
  lg.setLineWidth(1)
  HUD.drawSticker(st, x + 72, y + 64, 46 + 3 * math.sin(t * 6), true, t)
  lg.setFont(Theme.font(18)); Theme.set(C.cyanLight); lg.printf("NEW STICKER!", x + 134, y + 26, w - 150, "center")
  lg.setFont(Theme.font(30)); Theme.set(C.white); lg.printf(st.name, x + 134, y + 54, w - 150, "center")
end

function HUD.drawPlan(mission, rocks, found, t, counts, info)
  local lg = love.graphics
  local x, y, w, h = PLAN.x, PLAN.y, PLAN.w, PLAN.h
  Theme.panel(x, y, w, h, { cut = 18, fill = C.space, alpha = 0.96, edge = C.cyan, lineWidth = 3 })
  lg.setFont(Theme.font(26)); Theme.set(C.cyan); lg.printf("TODAY'S PLAN", x, y + 14, w, "center")
  local S = require("src.schedule")
  local tasks = mission.tasks or {}
  local rowH = math.min(38, 318 / math.max(1, #tasks))
  local last
  for i, task in ipairs(tasks) do
    local ry = y + 58 + (i - 1) * rowH
    local done = i < mission.task or mission:isComplete()
    local cur = i == mission.task and not mission:isComplete()
    if cur then Theme.set(C.cyanMid, 0.6); lg.rectangle("fill", x + 14, ry - 2, w - 28, rowH - 3, 8, 8) end
    Icons.draw(TASK_ICON[task.station or "regolith"] or "alert", x + 36, ry + rowH / 2 - 3, 24, done and C.good or C.cyanLight)
    lg.setFont(Theme.font(16)); Theme.set(C.caution)
    if task.time and task.time ~= last then lg.printf(S.text(task.time), x + 54, ry + rowH / 2 - 13, 62, "center") end
    last = task.time or last
    local size = 16
    while size > 11 and require("src.i18n").width(Theme.font(size), task.text or "") > w - 176 do size = size - 1 end
    lg.setFont(Theme.font(size)); Theme.set(done and C.metalShade or C.white)
    lg.printf(task.text or "", x + 122, ry + rowH / 2 - 13, w - 170, "left")
    if done then Theme.set(C.good); lg.setLineWidth(4); lg.line(x + w - 40, ry + 12, x + w - 33, ry + 20, x + w - 20, ry + 5); lg.setLineWidth(1) end
  end
  -- the rock collection
  local n = 0
  for _ in pairs(found) do n = n + 1 end
  Theme.set(C.cyanMid); lg.rectangle("fill", x + 24, y + 392, w - 48, 2)
  lg.setFont(Theme.font(18)); Theme.set(C.caution); lg.printf(string.format("MOON ROCKS  %d / %d", n, #rocks), x, y + 402, w, "center")
  for i, r in ipairs(rocks) do
    local cx, cy = x + 52 + ((i - 1) % 12) * 41.5, y + 460
    if found[i] then require("src.puzzles.outdoor").drawRock(cx, cy, 0.34, Theme.hex(r.color), r.shiny, t)
    else Theme.set(C.metalDark, 0.7); lg.circle("line", cx, cy, 15); lg.setFont(Theme.font(16)); lg.printf("?", cx - 15, cy - 11, 30, "center") end
  end
  lg.setFont(Theme.font(13)); Theme.set(C.metalShade); lg.printf("Find rocks while you walk on the Moon!", x, y + 484, w, "center")
  -- the sticker collection
  counts = counts or {}
  Theme.set(C.cyanMid); lg.rectangle("fill", x + 24, y + 508, w - 48, 2)
  for i, st in ipairs(Stickers) do
    local n = math.min(st.goal, counts[st.id] or 0)
    HUD.drawSticker(st, stickerX(i), HUD.STICKER_Y - 8, info == st and 30 or 26, n >= st.goal, t)
    if n < st.goal then
      lg.setFont(Theme.font(13)); Theme.set(C.offWhite); lg.printf(n .. "/" .. st.goal, stickerX(i) - 30, HUD.STICKER_Y + 20, 60, "center")
    end
  end
  lg.setFont(Theme.font(14)); Theme.set(info and C.caution or C.metalShade)
  lg.printf(info and info.how or "STICKERS: pick one to see how to win it!", x + 10, y + 600, w - 20, "center")
end

-- "Later that day": the clock moves on to the next planned job
function HUD.drawSkip(skip)
  local lg = love.graphics
  local S = require("src.schedule")
  local a = math.min(1, skip.t * 5, (2.6 - skip.t) * 3)
  local k = math.min(1, skip.t / 1.3)
  local h = skip.from + (skip.to - skip.from) * (1 - (1 - k) ^ 3)
  local w, x, y = 380, 450, 236
  Theme.panel(x, y, w, 128, { cut = 20, fill = C.space, alpha = 0.95 * a, edge = C.caution, lineWidth = 3 })
  Icons.draw(h % 24 >= 6 and h % 24 < 22 and "sun" or "moon", x + 66, y + 64, 60, { C.power[1], C.power[2], C.power[3], a })
  lg.setFont(Theme.font(17)); Theme.set(C.cyanLight, a); lg.printf(S.partOfDay(skip.to % 24), x + 110, y + 20, w - 130, "center")
  lg.setFont(Theme.font(48)); Theme.set(C.white, a); lg.printf(S.text(h), x + 110, y + 44, w - 130, "center")
end

-- Big "NEW AREA UNLOCKED" card
function HUD.drawUnlock(card, t)
  local lg = love.graphics
  local a = math.min(1, card.timer * 2, (6 - card.timer) * 4)
  local w, h = 560, 190
  local x, y = 640 - w / 2, 150 - (1 - a) * 30
  Theme.panel(x, y, w, h, { cut = 22, fill = C.space, alpha = 0.96 * a, edge = C.good, lineWidth = 3 })
  lg.setFont(Theme.font(16)); Theme.set(C.good, a)
  lg.printf(string.format("DAY %d", card.index), x, y + 16, w, "center")
  lg.setFont(Theme.font(30)); Theme.set(C.white, a)
  lg.printf(card.level.name, x, y + 40, w, "center")
  lg.setFont(Theme.font(18)); Theme.set(C.cyanLight, a)
  lg.printf("New area: " .. card.level.room, x, y + 82, w, "center")
  lg.setFont(Theme.font(15)); Theme.set(C.offWhite, a * 0.9)
  lg.printf(card.level.lesson, x + 30, y + 114, w - 60, "center")
  lg.setFont(Theme.font(12)); Theme.set(C.metalShade, a)
  lg.printf("click to continue", x, y + h - 24, w, "center")
end

-- Guide banner, or the red emergency countdown
function HUD.drawBanner(ls, guide, t)
  local lg = love.graphics
  local x, w = 240, 584
  if ls:isAnyCritical() and not ls.missionFailed then
    local names = { air = "AIR", water = "WATER", power = "POWER", radiation = "RADIATION", health = "HEALTH", dust = "DUST" }
    local parts = {}
    for _, s in ipairs(ls:criticalSystems()) do parts[#parts + 1] = names[s] end
    local pulse = 0.75 + 0.25 * math.sin(t * 8)
    Theme.panel(x, 10, w, 52, { cut = 14, fill = Theme.darken(C.critical, 0.45), edge = C.critical, alpha = 0.95, lineWidth = 3 })
    Icons.draw("alert", x + 34, 36, 32, C.critical)
    lg.setFont(Theme.font(24)); Theme.set(C.white, pulse)
    lg.printf(string.format("EMERGENCY: %s  -  %d s", table.concat(parts, " + "), math.ceil(ls:getCriticalTimeLeft())),
      x + 60, 16, w - 80, "left")
    if guide then
      lg.setFont(Theme.font(13)); Theme.set(C.offWhite)
      lg.printf(guide.text, x + 60, 43, w - 80, "left")
    end
    return
  end
  if not guide then return end
  local col = statusColor(guide.level == "tip" and "good" or guide.level)
  if guide.level == "tip" then col = C.cyan end
  Theme.panel(x, 10, w, 46, { cut = 12, edge = col })
  Icons.draw("arrow", x + 32, 33, 30, col)
  lg.setFont(Theme.font(14)); Theme.set(col)
  lg.print(guide.level == "tip" and "NEXT TASK" or "NEEDS YOU", x + 60, 12)
  local size = 19
  local I18n = require("src.i18n")
  while size > 12 and I18n.width(Theme.font(size), guide.text) > w - 76 do size = size - 1 end
  lg.setFont(Theme.font(size)); Theme.set(C.white)
  lg.print(guide.text, x + 60, 29 + (19 - size) * 0.5)
end

-- (x, y on the whole screen: the pause button is in the right group)
-- (bigger on touch screens)
HUD.PAUSE_TOUCH = { x = 1230, y = 126, r = 40, hit = 56 }
local function pauseButton() return HUD.touchMode and HUD.PAUSE_TOUCH or HUD.PAUSE end

function HUD.hitPause(x, y)
  local b = pauseButton()
  return (x - b.x - Layout.RX) ^ 2 + (y - b.y) ^ 2 <= b.hit ^ 2
end

function HUD.drawPauseButton(hot)
  local lg = love.graphics
  local p = pauseButton()
  local b = { x = p.x + Layout.RX, y = p.y, r = p.r }
  Theme.set(C.ink); lg.circle("fill", b.x, b.y, b.r + 3)
  Theme.set(hot and C.cyanMid or C.space); lg.circle("fill", b.x, b.y, b.r)
  Theme.set(C.cyan); lg.setLineWidth(3); lg.circle("line", b.x, b.y, b.r); lg.setLineWidth(1)
  Theme.set(C.white)
  lg.rectangle("fill", b.x - 10, b.y - 11, 7, 22, 2, 2)
  lg.rectangle("fill", b.x + 3, b.y - 11, 7, 22, 2, 2)
end

-- read-aloud button (English text-to-speech)
function HUD.drawSpeaker(b, autoOn, t, disabled)
  local lg = love.graphics
  Theme.set(C.ink); lg.circle("fill", b.x, b.y, b.r + 3)
  Theme.set(autoOn and not disabled and C.cyan or C.space, disabled and 0.6 or 1); lg.circle("fill", b.x, b.y, b.r)
  Theme.set(disabled and C.metalDark or C.cyan); lg.setLineWidth(2); lg.circle("line", b.x, b.y, b.r); lg.setLineWidth(1)
  Icons.draw("speaker", b.x, b.y, b.r * 1.3, disabled and C.metalShade or (autoOn and C.ink or C.white))
end

function HUD.drawMinimap(machines, vulcan, cam, view, ls, guide, t)
  local lg = love.graphics
  local mm = HUD.MINIMAP
  local s = mm.size / Map.WIDTH
  local x0, y0 = mm.x, mm.y
  Theme.panel(x0 - 6, y0 - 6, mm.size + 12, mm.size + 12, { cut = 10 })
  Theme.set(C.cream, 0.25); lg.rectangle("fill", x0, y0, mm.size, mm.size)
  Theme.set(C.metalDark)
  for _, c in ipairs(Map.corridors) do lg.rectangle("fill", x0 + c.x * s, y0 + c.y * s, c.w * s, c.h * s) end
  local needs = {}
  for _, m in ipairs(machines) do
    local ok, reason = m.check(ls)
    if not ok and m.redReasons and m.redReasons[reason] then needs[m.room] = true end
  end
  local pulse = 0.5 + 0.5 * math.sin(t * 6)
  for _, r in ipairs(Map.rooms) do
    local col = Theme.ROOM[r.id] or C.cyan
    if needs[r.id] then Theme.set(C.critical, 0.6 + 0.4 * pulse) else Theme.set(col, 0.85) end
    lg.rectangle("fill", x0 + r.x * s, y0 + r.y * s, r.w * s, r.h * s, 2, 2)
    if r.extra then for _, e in ipairs(r.extra) do lg.rectangle("fill", x0 + e.x * s, y0 + e.y * s, e.w * s, e.h * s) end end
  end
  -- guide target
  if guide and guide.target then
    Theme.set(C.white, pulse); lg.circle("line", x0 + guide.target.x * s, y0 + guide.target.y * s, 5 + 3 * pulse)
  end
  Theme.set(C.white, 0.7); lg.rectangle("line", x0 + cam.x * s, y0 + cam.y * s, view.w * s, view.h * s)
  Theme.circle(x0 + vulcan.x * s, y0 + vulcan.y * s, 4, C.caution, 1)
end

function HUD.drawNews(text)
  if not text then return end
  local lg = love.graphics
  local x, w = 200, 816
  Theme.panel(x, 720 - 54, w, 46, { cut = 10, edge = C.cyanMid })
  lg.setFont(Theme.font(17)); Theme.set(C.white)
  lg.printf(text, x + 16, 720 - 42, w - 32, "center")
end

return HUD
