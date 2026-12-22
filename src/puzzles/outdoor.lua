--[[
  Jobs outside on the Moon's surface. Each one shows how a real Moon base
  could use what is already there, and helps one system:
    photo  : crew flag         a photo of Earth          -> Vulcan feels better
    ice    : water condensers  find ice in dark craters  -> more water
    dome   : greenhouse dome   patch meteorite holes     -> plants grow
    scrap  : scrap drones      fly a drone to scrap      -> parts to recycle
    rocks  : oxygen vents      pick oxygen-rich rocks    -> more oxygen
    panels : solar arrays      wipe off the Moon dust    -> more power
  No timers: outside jobs are calm. Every win shows a true space fact.
]]
local Base = require("src.puzzles.base")
local P = {}

local function moonGround(x, y, w, h, shade)
  local lg, T = love.graphics, require("src.ui.theme")
  local img = require("src.assets").image("assets/moon_tile.png")
  T.set(T.C.cream); lg.rectangle("fill", x, y, w, h)
  if img then
    img:setWrap("repeat", "repeat")
    local s = 200 / img:getWidth()
    shade = shade or 1
    lg.setColor(shade, shade, shade); lg.draw(img, lg.newQuad(0, 0, w / s, h / s, img:getWidth(), img:getHeight()), x, y, 0, s, s)
  end
end

local function stars(t, bottom)
  local lg = love.graphics
  lg.setColor(0.015, 0.015, 0.05); lg.rectangle("fill", Base.AX, Base.AY, Base.AW, bottom - Base.AY, 12, 12)
  for i = 1, 50 do
    lg.setColor(1, 1, 1, 0.4 + 0.3 * math.sin(t * 2 + i))
    lg.circle("fill", Base.AX + (i * 131) % Base.AW, Base.AY + (i * 71) % (bottom - Base.AY), 1.6)
  end
end

local function counter(text)
  local lg, T = love.graphics, require("src.ui.theme")
  T.set(T.C.space, 0.85); lg.rectangle("fill", Base.AX + 8, Base.AY + 8, 250, 38, 10, 10)
  Base.text(text, Base.AX + 20, Base.AY + 15, 230, 20, T.C.caution, "left")
end

local function nudge(p)
  if (p.nudgeTime or 0) <= 0 then return end
  local lg, T = love.graphics, require("src.ui.theme")
  T.set(T.C.space, 0.92); lg.rectangle("fill", 390, 520, 500, 48, 12, 12)
  Base.text(p.nudge, 390, 531, 500, 21, T.C.caution)
end
local function say(p, text) p.nudge, p.nudgeTime = text, 2 end
local function tick(p, dt)
  p.nudgeTime = math.max(0, (p.nudgeTime or 0) - dt)
  return p:tick(dt)
end

------------------------------------------------------------------------------
local Photo = Base.extend({
  system = "HUMAN SYSTEM - ON THE MOON", title = "Photo of Home",
  hint = "Move the camera until Earth is inside the frame, then click to take the photo!",
  FW = 260, FH = 190,
})
P.photo = Photo
function Photo:setup()
  self.earth = { x = 300 + self:rand() * 680, y = 220 + self:rand() * 120 }
  self.mx, self.my = 640, 430
end
function Photo:framed() return math.abs(self.earth.x - self.mx) < self.FW / 2 - 40 and math.abs(self.earth.y - self.my) < self.FH / 2 - 35 end
function Photo:progress() return self.state == "won" and 1 or Base.clamp(1 - Base.dist(self.mx, self.my, self.earth.x, self.earth.y) / 600, 0, 0.95) end
function Photo:update(dt) if tick(self, dt) then self.earth.x = self.earth.x + math.sin(self.time * 0.7) * 10 * dt end end
function Photo:snap()
  if self:framed() then self:win("Click! From the Moon, Earth looks about 4 times wider than the Moon looks from Earth.")
  else say(self, "Earth is not in the frame yet!") end
end
function Photo:mousepressed(x, y) Base.mousepressed(self, x, y); self:snap() end
function Photo:keypressed(k) if k == "space" or k == "return" then self:snap() end end
function Photo:solve() self.mx, self.my = self.earth.x, self.earth.y; self:snap() end
function Photo:draw(t)
  local T = require("src.ui.theme"); local C, lg = T.C, love.graphics
  stars(t, 480)
  local img = require("src.assets").image("assets/menu/menu_earth.png")
  if img then lg.setColor(1, 1, 1); local s = 130 / img:getWidth(); lg.draw(img, self.earth.x, self.earth.y, t * 0.05, s, s, img:getWidth() / 2, img:getHeight() / 2) end
  moonGround(Base.AX, 480, Base.AW, 100)
  local v = require("src.assets").image("assets/vulcan_idle.png")
  if v then lg.setColor(1, 1, 1); local s = 130 / v:getHeight(); lg.draw(v, 250, 570, 0, s, s, v:getWidth() / 2, v:getHeight()) end
  local x, y, w, h = self.mx - self.FW / 2, self.my - self.FH / 2, self.FW, self.FH
  local col = self:framed() and C.good or C.white
  for pass = 1, 2 do
    T.set(pass == 1 and C.ink or col); lg.setLineWidth(pass == 1 and 11 or 6)
    for _, c in ipairs({ { x, y, 1, 1 }, { x + w, y, -1, 1 }, { x, y + h, 1, -1 }, { x + w, y + h, -1, -1 } }) do
      lg.line(c[1] + 44 * c[3], c[2], c[1], c[2], c[1], c[2] + 44 * c[4])
    end
  end
  lg.setLineWidth(1)
  if self:framed() then Base.text("CLICK!", x, y + h + 10, w, 26, C.good) end
  nudge(self)
end

------------------------------------------------------------------------------
local Ice = Base.extend({
  system = "WATER SYSTEM - ON THE MOON", title = "Ice Hunt",
  hint = "Click a dark crater to drill. The scanner says WARMER when ice is close. Find 3 pockets of ice!",
  GOAL = 3,
})
P.ice = Ice
function Ice:setup()
  self.spots, self.found = {}, 0
  for i = 0, 9 do
    self.spots[i + 1] = { x = 250 + (i % 5) * 195 + self:rand(-20, 20), y = 270 + math.floor(i / 5) * 170 + self:rand(-15, 15) }
  end
  local left = self.GOAL
  while left > 0 do
    local s = self.spots[self:rand(1, 10)]
    if not s.ice then s.ice = true; left = left - 1 end
  end
end
function Ice:progress() return self.found / self.GOAL end
function Ice:update(dt) tick(self, dt) end
function Ice:drill(s)
  if s.drilled then return end
  s.drilled = true
  if s.ice then
    self.found = self.found + 1
    if self.found >= self.GOAL then self:win("Ice! Some craters near the Moon's poles never see the Sun, so ice stays frozen there.")
    else say(self, "ICE! Keep looking.") end
    return
  end
  local near = math.huge
  for _, o in ipairs(self.spots) do if o.ice and not o.drilled then near = math.min(near, Base.dist(o.x, o.y, s.x, s.y)) end end
  say(self, near < 260 and "HOT! Ice is right next to here!" or (near < 430 and "Warmer..." or "Cold. Try far away."))
end
function Ice:mousepressed(x, y)
  Base.mousepressed(self, x, y)
  for _, s in ipairs(self.spots) do if Base.dist(x, y, s.x, s.y) < 75 then self:drill(s) return end end
end
function Ice:solve() for _, s in ipairs(self.spots) do if s.ice then self:drill(s) end end end
function Ice:draw(t)
  local T = require("src.ui.theme"); local C, lg = T.C, love.graphics
  moonGround(Base.AX, Base.AY, Base.AW, Base.AH, 0.72)
  for _, s in ipairs(self.spots) do
    T.set(C.ink); lg.ellipse("fill", s.x, s.y + 3, 82, 49)
    T.set(T.hex("#C9C3B0")); lg.ellipse("fill", s.x, s.y, 78, 45)
    T.set(T.hex(s.drilled and "#23222F" or "#3B3A4E")); lg.ellipse("fill", s.x, s.y + 6, 65, 34)
    if s.drilled and s.ice then
      for k = 0, 4 do
        local x, h = s.x - 38 + k * 19, 26 + (k % 2) * 16
        T.set(C.ink); lg.polygon("fill", x - 11, s.y + 21, x, s.y + 16 - h, x + 11, s.y + 21)
        T.set(T.hex("#9FE3FF")); lg.polygon("fill", x - 8, s.y + 19, x, s.y + 21 - h, x + 8, s.y + 19)
      end
      T.outlinedText("ICE!", s.x - 60, s.y - 60, 120, "center", T.hex("#9FE3FF"), C.ink, T.font(26))
    elseif s.drilled then
      T.set(T.hex("#8E866C")); for k = 0, 3 do lg.circle("fill", s.x - 26 + k * 17, s.y + 10 + (k % 2) * 6, 6) end
    end
  end
  counter(string.format("ICE  %d / %d", self.found, self.GOAL))
  Base.sprite("geiger", self.mx + 44, self.my - 34, 64, -0.3)
  nudge(self)
end

------------------------------------------------------------------------------
local Dome = Base.extend({
  system = "FOOD SYSTEM - ON THE MOON", title = "Patch the Greenhouse Dome",
  hint = "Tiny space rocks made holes in the dome! Click each red hole to patch it.",
  GOAL = 6, CX = 640, CY = 530, R = 320,
})
P.dome = Dome
function Dome:setup() self.holes, self.patches, self.spawn = {}, {}, 0.3 end
function Dome:progress() return #self.patches / self.GOAL end
function Dome:update(dt)
  if not tick(self, dt) then return end
  self.spawn = self.spawn - dt
  if self.spawn <= 0 and #self.holes < 2 and #self.patches + #self.holes < self.GOAL then
    local a, r = math.pi * (1.12 + self:rand() * 0.76), 130 + self:rand() * 140
    self.holes[#self.holes + 1] = { x = self.CX + math.cos(a) * r, y = self.CY + math.sin(a) * r }
    self.spawn = 0.8
  end
end
function Dome:patch(i)
  self.patches[#self.patches + 1] = table.remove(self.holes, i)
  if #self.patches >= self.GOAL then self:win("Sealed! The Moon has no air to burn up space rocks, so buildings there need tough skins.") end
end
function Dome:mousepressed(x, y)
  Base.mousepressed(self, x, y)
  for i, h in ipairs(self.holes) do if Base.dist(x, y, h.x, h.y) < 55 then self:patch(i) return end end
end
function Dome:solve() while self.state == "play" do self.holes[1] = { x = 640, y = 350 }; self:patch(1) end end
function Dome:draw(t)
  local T = require("src.ui.theme"); local C, lg = T.C, love.graphics
  local cx, cy, r = self.CX, self.CY, self.R
  stars(t, cy)
  moonGround(Base.AX, cy, Base.AW, Base.AY + Base.AH - cy)
  Base.sprite("hydroponics", cx - 130, cy - 95, 230); Base.sprite("hydroponics", cx + 130, cy - 95, 230)
  Base.sprite("crop_plant", cx, cy - 55, 100)
  T.set(C.cyanLight, 0.16); lg.arc("fill", cx, cy, r, math.pi, 2 * math.pi, 40)
  T.set(C.metal, 0.6); lg.setLineWidth(4)
  for k = 1, 3 do local a = math.pi + k * math.pi / 4; lg.line(cx, cy, cx + math.cos(a) * r, cy + math.sin(a) * r) end
  lg.arc("line", "open", cx, cy, r * 0.6, math.pi, 2 * math.pi)
  T.set(C.ink); lg.setLineWidth(12); lg.arc("line", "open", cx, cy, r, math.pi, 2 * math.pi, 48)
  T.set(C.metal); lg.setLineWidth(6); lg.arc("line", "open", cx, cy, r, math.pi, 2 * math.pi, 48); lg.setLineWidth(1)
  for _, p in ipairs(self.patches) do
    T.box(p.x - 24, p.y - 24, 48, 48, C.metalShade, 7, 3)
    T.set(C.ink); for k = 0, 3 do lg.circle("fill", p.x - 15 + (k % 2) * 30, p.y - 15 + math.floor(k / 2) * 30, 3.5) end
  end
  for _, h in ipairs(self.holes) do
    T.set(C.critical, 0.5); lg.circle("fill", h.x, h.y, 34 + 6 * math.sin(t * 8))
    T.set(C.ink); lg.setLineWidth(4)
    for k = 0, 5 do local a = k * math.pi / 3 + 0.3; lg.line(h.x, h.y, h.x + math.cos(a) * (22 + (k % 2) * 12), h.y + math.sin(a) * (22 + (k % 2) * 12)) end
    lg.setLineWidth(1); lg.circle("fill", h.x, h.y, 10)
    T.set(C.white, 0.6); for k = 0, 2 do local q = (t * 40 + k * 14) % 44; lg.circle("fill", h.x + q * 0.8, h.y - q, 4) end
  end
  counter(string.format("PATCHED  %d / %d", #self.patches, self.GOAL))
end

------------------------------------------------------------------------------
local function scrapPiece(kind, x, y)
  local T = require("src.ui.theme"); local C, lg = T.C, love.graphics
  T.set(C.ink, 0.25); lg.ellipse("fill", x, y + 26, 36, 9)
  if kind == 1 then require("src.puzzles.tier5").drawGear(x, y, 22, C.metalShade)
  elseif kind == 2 then require("src.puzzles.tier5").drawBoard(x, y, false)
  else require("src.puzzles.tier5").drawBolt(x, y, 1, 0.8) end
end
local Scrap = Base.extend({
  system = "WASTE SYSTEM - ON THE MOON", title = "Scrap Hunt",
  hint = "Steer the drone over all 5 pieces of scrap!",
  GOAL = 5, SPEED = 430,
})
P.scrap = Scrap
function Scrap:setup()
  self.x, self.y, self.got, self.items = 640, 230, 0, {}
  for i = 1, self.GOAL do
    self.items[i] = { x = 210 + (i - 1) * 205 + self:rand(-30, 30), y = (i % 2 == 0 and 470 or 330) + self:rand(-40, 40), kind = i % 3 + 1 }
  end
end
function Scrap:progress() return self.got / self.GOAL end
function Scrap:update(dt)
  if not tick(self, dt) then return end
  local tx, ty = Base.clamp(self.mx, 190, 1090), Base.clamp(self.my, 190, 540)
  local d = Base.dist(self.x, self.y, tx, ty)
  if d > 1 then local s = math.min(1, self.SPEED * dt / d); self.x, self.y = self.x + (tx - self.x) * s, self.y + (ty - self.y) * s end
  for i = #self.items, 1, -1 do
    if Base.dist(self.x, self.y, self.items[i].x, self.items[i].y) < 58 then
      table.remove(self.items, i); self.got = self.got + 1
      if self.got >= self.GOAL then self:win("All collected! Sending things to the Moon costs a lot, so old metal is worth saving.") return end
    end
  end
end
function Scrap:keypressed(k)
  local d = ({ left = { -60, 0 }, right = { 60, 0 }, up = { 0, -60 }, down = { 0, 60 } })[k]
  if d then self.mx, self.my = Base.clamp(self.x + d[1] * 2, 190, 1090), Base.clamp(self.y + d[2] * 2, 190, 540) end
end
function Scrap:solve() while self.state == "play" do self.x, self.y = self.items[1].x, self.items[1].y; self.mx, self.my = self.x, self.y; self:update(0.01) end end
function Scrap:draw(t)
  local T = require("src.ui.theme"); local C, lg = T.C, love.graphics
  moonGround(Base.AX, Base.AY, Base.AW, Base.AH)
  for _, it in ipairs(self.items) do
    scrapPiece(it.kind, it.x, it.y)
    T.set(C.caution, 0.5 + 0.4 * math.sin(t * 6)); lg.setLineWidth(4); lg.circle("line", it.x, it.y, 48); lg.setLineWidth(1)
  end
  local x, y = self.x, self.y + math.sin(t * 5) * 5
  T.set(C.ink, 0.25); lg.ellipse("fill", x, self.y + 58, 40, 10)
  T.set(C.ink); lg.setLineWidth(8); lg.line(x - 50, y - 14, x + 50, y - 14); lg.setLineWidth(1)
  for _, s in ipairs({ -50, 50 }) do
    T.set(C.metalShade, 0.8); lg.ellipse("fill", x + s, y - 22, 28 * math.abs(math.sin(t * 22)) + 3, 5)
    T.set(C.ink); lg.circle("fill", x + s, y - 16, 6)
  end
  T.box(x - 34, y - 18, 68, 36, C.caution, 12, 3)
  T.circle(x, y, 11, (t % 0.6 < 0.3) and C.cyan or C.cyanLight, 3)
  counter(string.format("SCRAP  %d / %d", self.got, self.GOAL))
end

------------------------------------------------------------------------------
-- a Moon rock with a lit side and a shaded side (also used for the rocks
-- lying on the surface, see src/moon_rocks.lua)
function P.drawRock(x, y, s, color, shiny, t)
  local T = require("src.ui.theme"); local lg = love.graphics
  local pts, seed = {}, math.floor(x * 7 + y * 3)
  for k = 0, 8 do
    local a = k * 2 * math.pi / 9
    local r = 0.86 + ((seed + k * 37) % 10) / 45
    pts[#pts + 1] = x + math.cos(a) * 52 * s * r; pts[#pts + 1] = y + math.sin(a) * 36 * s * r
  end
  T.set(T.C.ink, 0.28); lg.ellipse("fill", x + 4 * s, y + 34 * s, 54 * s, 11 * s)
  T.set(color); lg.polygon("fill", pts)
  T.set(T.lighten(color, 0.28)); lg.polygon("fill", x - 36 * s, y - 12 * s, x - 6 * s, y - 28 * s, x + 26 * s, y - 20 * s, x + 2 * s, y - 2 * s)
  T.set(T.darken(color, 0.3)); lg.polygon("fill", x - 34 * s, y + 12 * s, x + 32 * s, y + 13 * s, x + 14 * s, y + 28 * s, x - 18 * s, y + 27 * s)
  T.set(T.C.ink); lg.setLineWidth(4 * math.max(0.7, s)); lg.polygon("line", pts); lg.setLineWidth(1)
  if shiny then
    T.set({ 0.85, 0.94, 1, 1 }); lg.setLineWidth(2.5)
    for k = 0, 2 do
      local gx, gy, g = x + (-22 + k * 20) * s, y + (-8 + (k % 2) * 14) * s, (4 + 4 * math.abs(math.sin((t or 0) * 4 + k + x))) * s
      lg.line(gx - g, gy, gx + g, gy); lg.line(gx, gy - g, gx, gy + g)
    end
    lg.setLineWidth(1)
  end
end
local Rocks = Base.extend({
  system = "AIR SYSTEM - ON THE MOON", title = "Oxygen from Rocks",
  hint = "Click the DARK, SHINY rocks. They are ilmenite and hold lots of oxygen. Leave the plain grey ones!",
  GOAL = 4,
})
P.rocks = Rocks
function Rocks:setup()
  self.got, self.rocks = 0, {}
  local kinds = { true, true, true, true, false, false, false, false }
  for i = 8, 2, -1 do local j = self:rand(1, i); kinds[i], kinds[j] = kinds[j], kinds[i] end
  for i = 1, 8 do self.rocks[i] = { good = kinds[i], x = 260 + ((i - 1) % 4) * 250, y = 280 + math.floor((i - 1) / 4) * 175 } end
end
function Rocks:progress() return self.got / self.GOAL end
function Rocks:update(dt) tick(self, dt) end
function Rocks:mousepressed(x, y)
  Base.mousepressed(self, x, y)
  for _, r in ipairs(self.rocks) do
    if not r.taken and Base.dist(x, y, r.x, r.y) < 72 then
      if not r.good then say(self, "That one is plain rock. Look for dark and shiny!") return end
      r.taken = true; self.got = self.got + 1
      if self.got >= self.GOAL then self:win("Moon rocks are almost half oxygen! Heating them can set it free to breathe.") end
      return
    end
  end
end
function Rocks:solve() for _, r in ipairs(self.rocks) do if r.good then self:mousepressed(r.x, r.y) end end end
function Rocks:draw(t)
  local T = require("src.ui.theme")
  moonGround(Base.AX, Base.AY, Base.AW, Base.AH)
  for _, r in ipairs(self.rocks) do
    if not r.taken then P.drawRock(r.x, r.y, 1.25, T.hex(r.good and "#34344A" or "#A8A29A"), r.good, t) end
  end
  counter(string.format("ILMENITE  %d / %d", self.got, self.GOAL))
  nudge(self)
end

------------------------------------------------------------------------------
local Panels = Base.extend({
  system = "POWER SYSTEM - ON THE MOON", title = "Dust Off the Solar Panels",
  hint = "Rub the grey Moon dust off the blue solar panels!",
  COLS = 16, ROWS = 6, GOAL = 0.92, BOX = { x = 230, y = 200, w = 820, h = 300 },
})
P.panels = Panels
function Panels:setup() self.dust = {}; for i = 1, self.COLS * self.ROWS do self.dust[i] = 1 end end
function Panels:cell(i)
  local b = self.BOX
  return b.x + (((i - 1) % self.COLS) + 0.5) * b.w / self.COLS, b.y + (math.floor((i - 1) / self.COLS) + 0.5) * b.h / self.ROWS
end
function Panels:clean() local s = 0; for _, d in ipairs(self.dust) do s = s + d end; return 1 - s / #self.dust end
function Panels:progress() return math.min(1, self:clean() / self.GOAL) end
function Panels:wipe(x, y, power)
  for i = 1, #self.dust do
    local cx, cy = self:cell(i)
    if Base.dist(x, y, cx, cy) < 76 then self.dust[i] = math.max(0, self.dust[i] - power) end
  end
  if self:clean() >= self.GOAL then self:win("Sparkling! Moon dust blocks sunlight, so clean panels make much more power.") end
end
function Panels:update(dt) if tick(self, dt) and self.down then self:wipe(self.mx, self.my, dt * 1.6) end end
function Panels:mousepressed(x, y) Base.mousepressed(self, x, y); self:wipe(x, y, 0.3) end
function Panels:mousemoved(x, y)
  local d = Base.dist(x, y, self.mx, self.my)
  Base.mousemoved(self, x, y)
  if self.down then self:wipe(x, y, math.min(0.6, d * 0.02)) end
end
function Panels:solve() for i = 1, #self.dust do self.dust[i] = 0 end; self:wipe(-999, -999, 0) end
function Panels:draw(t)
  local T = require("src.ui.theme"); local C, lg = T.C, love.graphics
  local b = self.BOX
  stars(t, 440); moonGround(Base.AX, 440, Base.AW, 140)
  for k = 0, 3 do
    local x, w = b.x + k * b.w / 4 + 6, b.w / 4 - 12
    T.box(x + w / 2 - 9, b.y + b.h - 6, 18, 50, C.metalShade, 4, 3)
    T.box(x, b.y, w, b.h, C.metal, 8, 4)
    T.set(T.hex("#2D5BD8"))
    for i = 0, 2 do for j = 0, 3 do lg.rectangle("fill", x + 9 + i * (w - 12) / 3, b.y + 9 + j * (b.h - 12) / 4, (w - 12) / 3 - 6, (b.h - 12) / 4 - 6, 4, 4) end end
    T.set(C.white, 0.35); lg.rectangle("fill", x + 14, b.y + 14, 60, 5, 2, 2)
  end
  for i, d in ipairs(self.dust) do
    if d > 0.02 then
      local x, y = self:cell(i)
      lg.setColor(0.72, 0.68, 0.58, 0.5 * d); lg.circle("fill", x + (i * 7 % 5) - 2, y + (i * 11 % 5) - 2, 40 + i * 13 % 9)
      lg.setColor(0.8, 0.76, 0.66, 0.45 * d); lg.circle("fill", x + (i * 17 % 23) - 11, y + (i * 29 % 19) - 9, 10 + i * 5 % 9)
    end
  end
  Base.sprite("mag_brush", self.mx + 20, self.my - 10, 120, -0.5 + (self.down and math.sin(t * 20) * 0.2 or 0))
end

return P
