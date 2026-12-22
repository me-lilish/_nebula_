--[[
  Tier 2 - DUST SYSTEM mini-games
    brush : "Static Brush-Off"          (Brush Station)    scrub the dust off the suit
    hepa  : "HEPA Cartridge Alignment"  (Dust Filter Unit) swap + lock a filter
]]
local Base = require("src.puzzles.base")
local P = {}

------------------------------------------------------------------------------
-- Static Brush-Off
------------------------------------------------------------------------------
local Brush = Base.extend({
  system = "DUST SYSTEM - SUIT", title = "Static Brush-Off",
  hint = "Rub the magnetic brush over every dust clump!",
  timeLimit = 60, RADIUS = 66,
  SPOTS = { { 520, 250 }, { 600, 230 }, { 470, 330 }, { 650, 330 }, { 560, 380 }, { 500, 450 },
    { 620, 450 }, { 470, 530 }, { 640, 530 } },
})
P.brush = Brush

function Brush:setup()
  self.clumps = {}
  for i, s in ipairs(self.SPOTS) do self.clumps[i] = { x = s[1], y = s[2], hp = 1, size = 70 + (i % 3) * 14 } end
end
function Brush:left()
  local n = 0
  for _, c in ipairs(self.clumps) do if c.hp > 0 then n = n + 1 end end
  return n
end
function Brush:progress() return 1 - self:left() / #self.clumps end

function Brush:sweep(x, y, power)
  for _, c in ipairs(self.clumps) do
    if c.hp > 0 and Base.dist(x, y, c.x, c.y) < self.RADIUS then c.hp = math.max(0, c.hp - power) end
  end
  if self:left() == 0 then self:win("Suit dust 0%! The static brush pulled every grain off.") end
end

function Brush:update(dt)
  if not self:tick(dt) then return end
  if self.down then self:sweep(self.mx, self.my, dt * 1.4) end
end
function Brush:mousepressed(x, y) Base.mousepressed(self, x, y); self:sweep(x, y, 0.15) end
function Brush:mousemoved(x, y)
  local d = Base.dist(x, y, self.mx, self.my)
  Base.mousemoved(self, x, y)
  if self.down then self:sweep(x, y, math.min(0.4, d * 0.01)) end
end
function Brush:solve() for _, c in ipairs(self.clumps) do c.hp = 0 end; self:sweep(-999, -999, 0) end

function Brush:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  T.set(T.hex("#1B2040")); lg.rectangle("fill", Base.AX, Base.AY, Base.AW, Base.AH, 12, 12)
  local A = require("src.assets")
  local v = A.image("assets/vulcan_idle.png")
  if v then lg.setColor(1, 1, 1); local s = 420 / v:getHeight(); lg.draw(v, 560, 575, 0, s, s, v:getWidth() / 2, v:getHeight()) end
  for _, c in ipairs(self.clumps) do
    if c.hp > 0 then Base.sprite("dust_clump", c.x, c.y, c.size * (0.45 + 0.55 * c.hp), t * 0.2, 0.3 + 0.7 * c.hp) end
  end
  local dust = math.floor((1 - self:progress()) * 100 + 0.5)
  Base.text("SUIT DUST", 860, 230, 200, 18, C.cyanLight)
  Base.text(dust .. "%", 860, 255, 200, 54, dust > 0 and C.dust or C.good)
  T.meter(880, 330, 160, 12, dust / 100, dust > 0 and C.dust or C.good)
  Base.sprite("mag_brush", self.mx + 20, self.my + 40, 130, self.down and (-0.5 + math.sin(t * 20) * 0.2) or -0.5)
  if self.down then
    lg.setColor(0.3, 0.9, 1, 0.8)
    for k = 1, 5 do lg.line(self.mx, self.my, self.mx + math.sin(t * 30 + k) * 30, self.my + math.cos(t * 23 + k) * 30) end
  end
end

------------------------------------------------------------------------------
-- HEPA Cartridge Alignment
------------------------------------------------------------------------------
local Hepa = Base.extend({
  system = "DUST SYSTEM - AIR FILTER", title = "Change the Dust Filter",
  LOCK_TIME = 0.8,
  HOUSING = { x = 290, y = 180, w = 270, h = 340 },
  BIN = { x = 830, y = 400, w = 220, h = 160 },
  SHELF = { x = 830, y = 170, w = 220, h = 190 },
  -- the two clamps that hold the filter: click to close each one
  CLAMPS = { { x = 330, y = 190, w = 190, h = 74 }, { x = 330, y = 446, w = 190, h = 74 } },
  PAD = { x = 690, y = 340 }, -- the big padlock
})
P.hepa = Hepa

local HINTS = {
  pull = "1. Drag the dirty filter out and drop it in the BIN.",
  clear = "2. Click the dust that is left inside.",
  insert = "3. Drag the clean, new filter into the empty box.",
  lock = "4. The filter is loose! Click the two yellow CLAMPS to lock it.",
}

function Hepa:setup()
  self.held, self.dust = nil, {}
  for i = 1, 4 do self.dust[i] = { x = 370 + (i % 2) * 110, y = 235 + i * 50, on = true } end
  self.closed = { false, false } -- the clamps
  self.swing = { 0, 0 }          -- 0 = open, 1 = shut (animation)
  self.lockTime = nil
  self:_go("pull")
end
function Hepa:_go(step) self.step = step; self.hint = HINTS[step] end
function Hepa:progress()
  if self.state == "won" then return 1 end
  if self.step == "lock" then return 0.7 + 0.15 * self:clampsClosed() end
  return ({ pull = 0, clear = 0.25, insert = 0.5 })[self.step]
end
function Hepa:clampsClosed() return (self.closed[1] and 1 or 0) + (self.closed[2] and 1 or 0) end

function Hepa:update(dt)
  if not self:tick(dt) then return end
  for i = 1, 2 do if self.closed[i] then self.swing[i] = math.min(1, self.swing[i] + dt * 5) end end
  if self.lockTime then
    self.lockTime = self.lockTime + dt
    if self.lockTime >= self.LOCK_TIME then self:win("Click! The new filter is locked in. Fresh, dust-free air!") end
  end
end

-- a click with a little extra room around the target (small hands)
local function hit(x, y, r, pad) return x >= r.x - pad and x <= r.x + r.w + pad and y >= r.y - pad and y <= r.y + r.h + pad end

function Hepa:closeClamp(i)
  if self.step ~= "lock" or self.closed[i] then return end
  self.closed[i] = true
  if self:clampsClosed() == 2 then self.lockTime = 0 end
end

function Hepa:mousepressed(x, y)
  Base.mousepressed(self, x, y)
  if self.step == "pull" and hit(x, y, self.HOUSING, 20) then self.held = "dirty"
  elseif self.step == "clear" then
    local left = 0
    for _, d in ipairs(self.dust) do
      if d.on and Base.dist(x, y, d.x, d.y) < 50 then d.on = false end
      if d.on then left = left + 1 end
    end
    if left == 0 then self:_go("insert") end
  elseif self.step == "insert" and hit(x, y, self.SHELF, 20) then self.held = "clean"
  elseif self.step == "lock" then
    for i, c in ipairs(self.CLAMPS) do if hit(x, y, c, 26) then self:closeClamp(i) return end end
  end
end

function Hepa:mousereleased(x, y)
  Base.mousereleased(self, x, y)
  if self.held == "dirty" and hit(x, y, self.BIN, 60) then self:_go("clear")
  elseif self.held == "clean" and hit(x, y, self.HOUSING, 60) then self:_go("lock") end
  self.held = nil
end
function Hepa:keypressed(k)
  if self.step == "lock" and (k == "space" or k == "return") then self:closeClamp(self.closed[1] and 2 or 1) end
end

function Hepa:solve()
  self:mousepressed(self.HOUSING.x + 50, self.HOUSING.y + 50); self:mousereleased(self.BIN.x + 50, self.BIN.y + 50)
  for _, d in ipairs(self.dust) do self:mousepressed(d.x, d.y) end
  self:mousepressed(self.SHELF.x + 50, self.SHELF.y + 50); self:mousereleased(self.HOUSING.x + 50, self.HOUSING.y + 50)
  self:closeClamp(1); self:closeClamp(2)
  self:update(self.LOCK_TIME + 0.01)
end

function Hepa:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  local h, b, s = self.HOUSING, self.BIN, self.SHELF
  local cx, cy = h.x + h.w / 2, h.y + h.h / 2
  local playing = self.state == "play"
  -- a glowing frame around the next place to click or drop
  local function glow(r)
    if not playing then return end
    T.set(C.caution, 0.55 + 0.45 * math.sin(t * 6)); lg.setLineWidth(6)
    lg.rectangle("line", r.x - 10, r.y - 10, r.w + 20, r.h + 20, 16, 16); lg.setLineWidth(1)
  end
  local function arrow(x, y)
    local bob = math.sin(t * 7) * 8
    T.set(C.caution); lg.polygon("fill", x + bob, y, x - 34 + bob, y - 22, x - 34 + bob, y + 22)
    T.set(C.ink); lg.setLineWidth(3); lg.polygon("line", x + bob, y, x - 34 + bob, y - 22, x - 34 + bob, y + 22); lg.setLineWidth(1)
  end
  Base.sprite("filter_housing", cx, cy, h.w + 50)
  if self.step == "pull" and self.held ~= "dirty" then Base.sprite("hepa_dirty", cx + 20, cy, 155) end
  if self.step == "clear" then
    for _, d in ipairs(self.dust) do if d.on then Base.sprite("dust_clump", d.x, d.y, 78 + 6 * math.sin(t * 6), t) end end
  end
  -- shelf and bin
  T.box(s.x, s.y, s.w, s.h, T.hex("#2D3B6E"), 14, 3)
  Base.text("NEW FILTER", s.x, s.y + 8, s.w, 18, C.cyanLight)
  if self.step ~= "lock" and self.held ~= "clean" and playing then Base.sprite("hepa_clean", s.x + s.w / 2, s.y + 112, 110) end
  T.box(b.x, b.y, b.w, b.h, C.metalDark, 14, 3)
  local barrel = require("src.assets").image("assets/props/biohazard.png") -- the team's waste barrels
  if barrel then
    local k = math.min((b.w - 24) / barrel:getWidth(), (b.h - 44) / barrel:getHeight())
    lg.setColor(1, 1, 1); lg.draw(barrel, b.x + b.w / 2 - barrel:getWidth() * k / 2, b.y + 8, 0, k, k)
  end
  if self.step ~= "pull" then Base.sprite("hepa_dirty", b.x + b.w / 2, b.y + 66, 80, 1.2) end
  Base.text("BIN", b.x, b.y + b.h - 34, b.w, 22, C.white)
  if self.step == "pull" then glow(self.held and b or h)
  elseif self.step == "insert" then glow(self.held and h or s) end
  -- 4: the new filter, two clamps and the padlock
  if self.step == "lock" or not playing then
    local loose = self:clampsClosed() < 2 and math.sin(t * 18) * 3 or 0 -- it wobbles until it is locked
    Base.sprite("hepa_clean", cx + 20 + loose, cy, 155)
    for i, c in ipairs(self.CLAMPS) do
      local k = self.swing[i]
      local shut = self.closed[i]
      local y = c.y + c.h / 2
      lg.push()
      lg.translate(c.x + 20, y); lg.rotate((1 - k) * (i == 1 and -0.95 or 0.42))
      T.box(-20, -17, c.w, 34, shut and C.good or C.caution, 12, 4)
      T.set(C.white, 0.4); lg.rectangle("fill", -8, -11, c.w - 24, 6, 3, 3)
      T.circle(0, 0, 12, C.metal, 3)
      lg.pop()
      -- the catch it snaps into
      T.box(c.x + c.w - 6, y - 24, 26, 48, shut and C.good or C.metalShade, 6, 3)
      if not shut and playing then
        arrow(c.x - 26, y)
        Base.text("CLICK", c.x - 130, y - 13, 70, 20, C.caution)
      end
    end
    -- padlock: open and red, then shut and green
    local locked = self.lockTime ~= nil or not playing
    local px, py = self.PAD.x, self.PAD.y
    local drop = locked and math.min(1, (self.lockTime or 1) * 5) or 0
    local col = locked and C.good or C.critical
    T.set(col, 0.14 + 0.06 * math.sin(t * 6)); lg.circle("fill", px, py, 104)
    lg.setLineWidth(20); T.set(C.ink); lg.arc("line", "open", px + 22 * (1 - drop), py - 18 - 26 * (1 - drop), 32, math.pi, 2 * math.pi)
    lg.setLineWidth(11); T.set(C.metal); lg.arc("line", "open", px + 22 * (1 - drop), py - 18 - 26 * (1 - drop), 32, math.pi, 2 * math.pi); lg.setLineWidth(1)
    T.box(px - 50, py - 18, 100, 80, col, 14, 5)
    T.set(C.ink); lg.circle("fill", px, py + 14, 11); lg.rectangle("fill", px - 5, py + 16, 10, 26, 3, 3)
    T.outlinedText(locked and "LOCKED!" or "NOT LOCKED", px - 120, py + 76, 240, "center", col, C.ink, T.font(28))
    Base.text(string.format("CLAMPS  %d / 2", self:clampsClosed()), px - 100, py + 114, 200, 18, C.offWhite)
  end
  if self.held then Base.sprite(self.held == "dirty" and "hepa_dirty" or "hepa_clean", self.mx, self.my, 150) end
end

return P
