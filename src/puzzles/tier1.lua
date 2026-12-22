--[[
  Tier 1 - HUMAN SYSTEM mini-games
    sheep : "Count the Space Sheep"    (Bunk Bed)       runner: tap to jump the fences
    oven  : "Perfect Replicator Roast" (Food Dispenser) heat-gauge timing
    scrub : "Scrub & Rinse"            (Bathroom Pod)   wipe the fog away
]]
local Base = require("src.puzzles.base")
local P = {}

------------------------------------------------------------------------------
-- Count the Space Sheep: a runner game. The sheep runs by itself, lunar
-- crater fences slide towards it, and a tap (or SPACE) makes it JUMP.
-- Every fence cleared = 1 hour of sleep; 8 hours = rested. Bumping a fence
-- costs one FOCUS star (3 stars). Big, floaty jumps so young players can
-- time them; a tap just before landing still counts (jump buffer).
------------------------------------------------------------------------------
local Sheep = Base.extend({
  system = "HUMAN SYSTEM - SLEEP", title = "Count the Space Sheep",
  hint = "Tap or press SPACE to jump over the fences! 8 jumps = 8 hours of sleep!",
  GOAL = 8, MAX_MISSES = 3,
  SHEEP_X = 360, GROUND_Y = 536,          -- the sheep's feet stand on the ground line
  SHEEP_HALF = 26,                        -- half width of the sheep's body (bumping box)
  FENCE_HALF = 24, FENCE_H = 46,          -- the fence's bumping box (smaller than its picture)
  JUMP_V = 600, GRAVITY = 1200,           -- jump: 1 s in the air, 150 px high (floaty, easy to time)
  SPEED = 280, SPEED_UP = 10,             -- fences slide a little faster after each jump
  BUFFER = 0.18,                          -- a tap this long before landing still jumps
  FIRST = 1.6, GAP_MIN = 1.7, GAP_MAX = 2.5, -- seconds before the first fence / between fences
})
P.sheep = Sheep

function Sheep:setup()
  self.fences, self.counted, self.misses = {}, 0, 0
  self.h, self.vy = 0, 0          -- height of the sheep's feet above the ground, and its speed up
  self.spawn = self.FIRST
  self.buffer, self.bump, self.flash, self.jumps = 0, 0, 0, 0
  self.scroll = 0
end
function Sheep:progress() return self.counted / self.GOAL end
function Sheep:onGround() return self.h <= 0 and self.vy <= 0 end
function Sheep:speed() return self.SPEED + self.counted * self.SPEED_UP end

-- tap / SPACE: jump now if on the ground, or as soon as it lands
function Sheep:jump()
  if self.state ~= "play" then return false end
  if self:onGround() then
    self.vy = self.JUMP_V
    self.jumps = self.jumps + 1
    self.buffer = 0
    return true
  end
  self.buffer = self.BUFFER
  return false
end

function Sheep:update(dt)
  if not self:tick(dt) then return end
  self.bump = math.max(0, self.bump - dt)
  self.flash = math.max(0, self.flash - dt)
  -- the sheep's jump
  if not self:onGround() then
    self.h = self.h + self.vy * dt
    self.vy = self.vy - self.GRAVITY * dt
    if self.h <= 0 then
      self.h, self.vy = 0, 0
      if self.buffer > 0 then self:jump() end
    end
  end
  self.buffer = math.max(0, self.buffer - dt)
  -- fences slide towards the sheep
  local v = self:speed()
  self.scroll = self.scroll + v * dt
  self.spawn = self.spawn - dt
  if self.spawn <= 0 then
    self.fences[#self.fences + 1] = { x = Base.AX + Base.AW + 120 }
    self.spawn = self.GAP_MIN + self:rand() * (self.GAP_MAX - self.GAP_MIN)
  end
  for i = #self.fences, 1, -1 do
    local f = self.fences[i]
    f.x = f.x - v * dt
    local touching = math.abs(f.x - self.SHEEP_X) < self.FENCE_HALF + self.SHEEP_HALF
    if not f.hit and not f.cleared and touching and self.h < self.FENCE_H then
      f.hit = true
      self.bump = 0.6
      self:_miss()
      if self.state ~= "play" then return end
    elseif not f.hit and not f.cleared and f.x + self.FENCE_HALF < self.SHEEP_X - self.SHEEP_HALF then
      f.cleared = true
      self.counted = self.counted + 1
      self.flash = 0.6
      if self.counted >= self.GOAL then self:win("8 jumps: 8 hours of deep sleep!") return end
    end
    if f.x < Base.AX - 150 then table.remove(self.fences, i) end
  end
end

function Sheep:_miss()
  self.misses = self.misses + 1
  if self.misses >= self.MAX_MISSES then self:lose("Vulcan lost focus and woke up! Try again.") end
end

function Sheep:mousepressed(x, y) Base.mousepressed(self, x, y); self:jump() end
function Sheep:keypressed(k)
  if k == "space" or k == "return" or k == "up" or k == "w" then self:jump() end
end
function Sheep:solve()
  self.counted = self.GOAL - 1
  self:win("8 jumps: 8 hours of deep sleep!")
  self.counted = self.GOAL
end

-- the next fence still coming (for the "JUMP!" helper)
function Sheep:nextFence()
  local best
  for _, f in ipairs(self.fences) do
    if not f.cleared and not f.hit and f.x > self.SHEEP_X and (not best or f.x < best.x) then best = f end
  end
  return best
end

function Sheep:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  local ax, ay, aw, ah = Base.AX, Base.AY, Base.AW, Base.AH
  local gy = self.GROUND_Y
  -- night sky with drifting stars (slow parallax: it feels like running)
  lg.setColor(0.05, 0.06, 0.2); lg.rectangle("fill", ax, ay, aw, ah, 12, 12)
  lg.push("all")
  -- clip to the play area (a scissor is in screen units: map the corners
  -- through the current transform, which is bigger on phones)
  local x0, y0 = lg.transformPoint(ax, ay)
  local x1, y1 = lg.transformPoint(ax + aw, ay + ah)
  lg.setScissor(x0, y0, x1 - x0, y1 - y0)
  for i = 1, 60 do
    local sx = ax + ((i * 157) - self.scroll * 0.15) % aw
    lg.setColor(1, 1, 1, 0.4 + 0.4 * math.sin(t * 2 + i))
    lg.circle("fill", sx, ay + (i * 83) % (gy - ay - 40), 1.5)
  end
  Base.sprite("zzz", ax + aw - 110, ay + 70 + math.sin(t * 2) * 8, 120)
  -- the Moon ground scrolls by under the sheep
  T.set(C.cream); lg.rectangle("fill", ax, gy, aw, ay + ah - gy)
  T.set(C.ink); lg.setLineWidth(3); lg.line(ax, gy, ax + aw, gy); lg.setLineWidth(1)
  for k = 0, 8 do
    local cx = ax + ((k * 170) - self.scroll) % (aw + 170) - 60
    T.set(C.craterShade or C.metalShade, 0.55)
    lg.ellipse("fill", cx, gy + 30 + (k % 2) * 18, 34 - (k % 3) * 8, 8)
  end
  -- fences
  for _, f in ipairs(self.fences) do
    local wob = f.hit and math.sin(t * 40) * 3 or 0
    local fw = 190
    local fh = Base.spriteHeight("crater_fence", fw)
    Base.sprite("crater_fence", f.x + wob, gy - fh / 2 + 20, fw, 0, f.hit and 0.5 or 1)
    if f.cleared and f.x > self.SHEEP_X - 260 then
      Base.text("+1 hour", f.x - 60, gy - 150, 120, 22, C.good)
    end
  end
  -- "JUMP!" helper when a fence is close and the sheep is on the ground
  local nf = self:nextFence()
  -- (shown a little before the best moment: a child needs a moment to react)
  if nf and self:onGround() and nf.x - self.SHEEP_X < 250 then
    local a = 0.6 + 0.4 * math.sin(t * 12)
    Base.text("JUMP!", self.SHEEP_X - 80, gy - 230, 160, 34, T.lighten and T.lighten(C.caution, 0.1) or C.caution)
    T.set(C.caution, a); lg.setLineWidth(4)
    lg.circle("line", self.SHEEP_X, gy - 60, 74 + 6 * math.sin(t * 12)); lg.setLineWidth(1)
  end
  -- the sheep: bobs while running, tilts in the air, wobbles after a bump
  local bob = self:onGround() and math.abs(math.sin(t * 14)) * -7 or 0
  local tilt = self:onGround() and 0 or (self.vy > 0 and -0.18 or 0.12)
  if self.bump > 0 then tilt = math.sin(t * 50) * 0.25 end
  local sw = 120
  local sh = Base.spriteHeight("space_sheep", sw)
  -- shadow on the ground (smaller when high up)
  local shadow = math.max(0.25, 1 - self.h / 260)
  lg.setColor(0, 0, 0, 0.25 * shadow); lg.ellipse("fill", self.SHEEP_X, gy + 4, 44 * shadow, 9 * shadow)
  local blink = self.bump > 0 and (math.floor(t * 20) % 2 == 0) and 0.45 or 1
  Base.sprite("space_sheep", self.SHEEP_X, gy - sh / 2 - self.h + bob + 6, sw, tilt, blink, true) -- (the art faces left: mirrored)
  if self.bump > 0 then Base.text("Oops!", self.SHEEP_X - 70, gy - sh - self.h - 40, 140, 26, C.critical) end
  if self.flash > 0 then
    T.set(C.good, self.flash); lg.setLineWidth(5)
    lg.circle("line", self.SHEEP_X, gy - sh / 2 - self.h, 70 + (0.6 - self.flash) * 80); lg.setLineWidth(1)
  end
  lg.pop()
  -- first seconds: show how to play
  if self.jumps == 0 then
    local a = 0.7 + 0.3 * math.sin(t * 6)
    T.set(C.space, 0.85); lg.rectangle("fill", ax + aw / 2 - 170, ay + 110, 340, 64, 14, 14)
    T.set(C.cyan, a); lg.setLineWidth(3); lg.rectangle("line", ax + aw / 2 - 170, ay + 110, 340, 64, 14, 14); lg.setLineWidth(1)
    Base.text(require("src.ui.hud").touchMode and "TAP TO JUMP!" or "CLICK TO JUMP!", ax + aw / 2 - 170, ay + 124, 340, 32, C.white)
  end
  -- score: hours slept + focus stars
  Base.text(string.format("HOURS SLEPT  %d / %d", self.counted, self.GOAL), ax + 20, ay + 16, 400, 24, C.white, "left")
  for i = 1, self.GOAL do
    T.set(i <= self.counted and C.good or C.metalDark); lg.circle("fill", ax + 34 + (i - 1) * 30, ay + 60, 10)
  end
  Base.text("FOCUS", ax + 20, ay + 82, 120, 15, C.caution, "left")
  for i = 1, self.MAX_MISSES do
    T.circle(ax + 108 + (i - 1) * 32, ay + 92, 11, i <= self.MAX_MISSES - self.misses and C.caution or C.metalDark, 2)
  end
end

------------------------------------------------------------------------------
-- Perfect Replicator Roast: pull the meal out while the heat is green.
------------------------------------------------------------------------------
local Oven = Base.extend({
  system = "HUMAN SYSTEM - FOOD PREP", title = "Perfect Replicator Roast",
  hint = "The heat rises... click PULL OUT (or SPACE) when the needle is in the GREEN zone!",
  ZONE = 20,
})
P.oven = Oven

function Oven:setup()
  self.heat, self.zoneLo, self.pulled = 0, 48 + self:rand() * 20, nil
  self.button = { x = 850, y = 526, w = 220, h = 62 }
end
function Oven:progress() return math.min(1, self.heat / 100) end
function Oven:zone() return self.zoneLo, self.zoneLo + self.ZONE end

function Oven:update(dt)
  if not self:tick(dt) then return end
  self.heat = self.heat + (18 + self.heat * 0.14) * dt
  if self.heat >= 100 then self.heat = 100; self.pulled = "burnt"; self:lose("Too late - the ration burnt to a crisp!") end
end

function Oven:pull()
  if self.state ~= "play" then return end
  local lo, hi = self:zone()
  if self.heat < lo then self.pulled = "raw"; self:lose("Too early - the ration is still frozen!")
  elseif self.heat > hi then self.pulled = "burnt"; self:lose("Too late - the ration is burnt!")
  else self.pulled = "cooked"; self:win("A perfect, golden meal. Yum!") end
end

function Oven:mousepressed(x, y) Base.mousepressed(self, x, y); self:pull() end
function Oven:keypressed(k) if k == "space" or k == "return" then self:pull() end end
function Oven:solve() local lo, hi = self:zone(); self.heat = (lo + hi) / 2; self:pull() end

function Oven:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  local lo, hi = self:zone()
  Base.sprite("oven", 480, 360, 560)
  -- glow inside the oven's opening
  lg.setBlendMode("add"); T.set(C.danger, 0.05 + 0.3 * self.heat / 100); lg.rectangle("fill", 362, 250, 236, 142, 18, 18); lg.setBlendMode("alpha")
  local food = self.pulled or (self.heat < lo and "raw" or (self.heat <= hi and "cooked" or "burnt"))
  Base.sprite("ration_" .. food, 450, 350 - (self.pulled and 40 or 0), 220)
  -- heat gauge: one smooth tube with three clean zones
  local gx, gy, gw, gh = 930, 172, 58, 330
  local function yOf(heat) return gy + gh * (1 - heat / 100) end
  Base.tube(gx, gy, gw, gh, { { 0, lo / 100, T.hex("#4FA8FF") }, { lo / 100, hi / 100, T.hex("#58D977") }, { hi / 100, 1, T.hex("#FF6B5E") } }, self.heat / 100)
  Base.text("HEAT", gx - 40, gy - 34, gw + 80, 18, C.cyanLight)
  local lx = gx + gw + 24
  Base.text("BURNT", lx, (gy + yOf(hi)) / 2 - 10, 110, 17, T.hex("#FF8A7F"), "left")
  Base.text("PERFECT", lx, (yOf(lo) + yOf(hi)) / 2 - 12, 110, 20, C.good, "left")
  Base.text("FROZEN", lx, (yOf(lo) + gy + gh) / 2 - 10, 110, 17, T.hex("#7FC0FF"), "left")
  local b = self.button
  Base.button("PULL OUT!", b.x, b.y, b.w, b.h, C.caution, Base.inside(self.mx, self.my, b))
end

------------------------------------------------------------------------------
-- Scrub & Rinse: wipe the fogged mirror clean before time runs out.
------------------------------------------------------------------------------
local Scrub = Base.extend({
  system = "HUMAN SYSTEM - HYGIENE", title = "Scrub & Rinse",
  hint = "Rub the sponge over the foggy mirror until it is clean!",
  timeLimit = 60, COLS = 16, ROWS = 9, RADIUS = 72, GOAL = 0.92,
  MIRROR = { x = 380, y = 200, w = 520, h = 300 },
})
P.scrub = Scrub

function Scrub:setup()
  self.grime = {}
  for i = 1, self.COLS * self.ROWS do self.grime[i] = 1 end
end

function Scrub:cell(i)
  local m = self.MIRROR
  local c, r = (i - 1) % self.COLS, math.floor((i - 1) / self.COLS)
  return m.x + (c + 0.5) * m.w / self.COLS, m.y + (r + 0.5) * m.h / self.ROWS
end

function Scrub:cleanliness()
  local sum = 0
  for _, g in ipairs(self.grime) do sum = sum + g end
  return 1 - sum / #self.grime
end
function Scrub:progress() return self:cleanliness() end

function Scrub:scrubAt(x, y, power)
  for i = 1, #self.grime do
    local cx, cy = self:cell(i)
    if Base.dist(x, y, cx, cy) < self.RADIUS then self.grime[i] = math.max(0, self.grime[i] - power) end
  end
  if self:cleanliness() >= self.GOAL then self:win("Sparkling clean! Germs don't stand a chance.") end
end

function Scrub:update(dt)
  if not self:tick(dt) then return end
  if self.down then self:scrubAt(self.mx, self.my, dt * 0.9) end
end

function Scrub:mousepressed(x, y) Base.mousepressed(self, x, y); self:scrubAt(x, y, 0.2) end
function Scrub:mousemoved(x, y)
  local d = Base.dist(x, y, self.mx, self.my)
  Base.mousemoved(self, x, y)
  if self.down then self:scrubAt(x, y, math.min(0.5, d * 0.012)) end
end
function Scrub:solve() for i = 1, #self.grime do self.grime[i] = 0 end; self:scrubAt(-999, -999, 0) end

function Scrub:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  local m = self.MIRROR
  local fw = m.w * 1.18
  -- clear reflection behind the fog
  T.set(T.hex("#BDEBFF")); lg.rectangle("fill", m.x, m.y, m.w, m.h)
  T.set(C.white, 0.5); lg.polygon("fill", m.x + 40, m.y, m.x + 120, m.y, m.x + 40, m.y + m.h, m.x - 40 + 0, m.y + m.h)
  local A = require("src.assets")
  local v = A.image("assets/vulcan_idle.png")
  if v then lg.setColor(1, 1, 1); local s = 230 / v:getHeight(); lg.draw(v, m.x + m.w / 2, m.y + m.h, 0, s, s, v:getWidth() / 2, v:getHeight()) end
  -- fog
  for i, g in ipairs(self.grime) do
    if g > 0.02 then
      local cx, cy = self:cell(i)
      lg.setColor(0.86, 0.88, 0.86, 0.55 * g); lg.circle("fill", cx, cy, 44)
      lg.setColor(0.9, 0.92, 0.9, 0.5 * g); lg.circle("fill", cx - 8, cy + 6, 30)
      lg.setColor(0.6, 0.55, 0.45, 0.25 * g); lg.circle("fill", cx + 10, cy - 6, 14)
    end
  end
  -- frame: the team's mirror art, glass cut out by drawing only its border
  lg.push("all")
  lg.stencil(function() lg.rectangle("fill", m.x, m.y, m.w, m.h) end, "replace", 1)
  lg.setStencilTest("equal", 0)
  Base.sprite("fogged_mirror", m.x + m.w / 2, m.y + m.h / 2, fw)
  lg.pop()
  Base.text(string.format("CLEAN  %d%%", math.floor(self:cleanliness() * 100)), m.x, m.y + m.h + 40, m.w, 20, C.good)
  Base.sprite("sponge", self.mx, self.my, 130, self.down and math.sin(t * 25) * 0.15 or 0)
  if self.down then
    for k = 0, 4 do lg.setColor(1, 1, 1, 0.8); lg.circle("line", self.mx + math.sin(t * 9 + k) * 40, self.my - 30 - k * 12, 5 + k) end
  end
end

return P
