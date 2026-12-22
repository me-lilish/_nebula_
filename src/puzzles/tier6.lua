--[[
  Tier 6 - AIR SYSTEM mini-games
    chemmix : "Chemical Absorbent Mix"  (CO2 Scrubber)     load canisters in order
    gasmix  : "21% O2 Sweet Spot"       (Oxygen Generator) balance O2 and N2 valves
]]
local Base = require("src.puzzles.base")
local P = {}

local CANISTERS = {
  B = { label = "O2-B", color = { 0.25, 0.55, 1, 1 } },
  Y = { label = "CO2-A", color = { 1, 0.82, 0.25, 1 } },
  G = { label = "N2-C", color = { 0.35, 0.85, 0.4, 1 } },
}
local ORDER = { "B", "Y", "G" }

local function drawCanister(x, y, key, scale, alpha)
  local T = require("src.ui.theme")
  local lg = love.graphics
  local c = CANISTERS[key]
  local s = scale or 1
  lg.push(); lg.translate(x, y); lg.scale(s)
  T.set(T.C.ink, alpha); lg.rectangle("fill", -28, -54, 56, 108, 14, 14)
  T.set(T.C.metal, alpha); lg.rectangle("fill", -24, -50, 48, 100, 12, 12)
  lg.setColor(c.color[1], c.color[2], c.color[3], alpha or 1); lg.rectangle("fill", -18, -30, 36, 62, 6, 6)
  lg.setColor(1, 1, 1, 0.6 * (alpha or 1))
  for k = 0, 5 do lg.circle("fill", -8 + (k % 3) * 8, -18 + math.floor(k / 3) * 30, 4) end
  T.set(T.C.metalDark, alpha); lg.rectangle("fill", -14, -60, 28, 12, 4, 4)
  lg.pop()
  Base.text(c.label, x - 50, y + 58 * s, 100, 13, T.C.white)
end

------------------------------------------------------------------------------
-- Chemical Absorbent Mix
------------------------------------------------------------------------------
local Mix = Base.extend({
  system = "AIR SYSTEM - CO2 SCRUBBER", title = "Chemical Absorbent Mix",
  hint = "Load the canisters into the scrubber in the SAME order as the chart on the wall.",
  timeLimit = 120, LENGTH = 4, MAX_MISTAKES = 4,
})
P.chemmix = Mix
Mix.CANISTERS = CANISTERS

function Mix:setup()
  self.sequence = {}
  for i = 1, self.LENGTH do self.sequence[i] = ORDER[self:rand(1, 3)] end
  self.loaded = {}
  self.buttons = {}
  for i, k in ipairs(ORDER) do self.buttons[i] = { key = k, x = 420 + (i - 1) * 220, y = 470 } end
  self.flash = 0
end
function Mix:progress() return #self.loaded / self.LENGTH end
function Mix:co2() return 1.2 - 0.85 * (#self.loaded / self.LENGTH) end

function Mix:load(key)
  if self.state ~= "play" then return end
  if self.sequence[#self.loaded + 1] == key then
    self.loaded[#self.loaded + 1] = key
    if #self.loaded == self.LENGTH then self:win("Scrubber packed! CO2 drops below 0.5% - easy breathing.") end
  else
    self.mistakes = self.mistakes + 1 -- (what is already loaded stays loaded)
    self.flash = 0.5
    if self.mistakes >= self.MAX_MISTAKES then self:lose("Wrong chemical mix - the scrubber clogged!") end
  end
end

function Mix:update(dt)
  if not self:tick(dt) then return end
  self.flash = math.max(0, self.flash - dt)
end
function Mix:mousepressed(x, y)
  Base.mousepressed(self, x, y)
  for _, b in ipairs(self.buttons) do
    if math.abs(x - b.x) < 50 and math.abs(y - b.y) < 70 then self:load(b.key) end
  end
end
function Mix:keypressed(k)
  if k == "1" then self:load("B") elseif k == "2" then self:load("Y") elseif k == "3" then self:load("G") end
end
function Mix:solve() for i = #self.loaded + 1, self.LENGTH do self:load(self.sequence[i]) end end

function Mix:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  -- wall chart with the recipe
  T.box(170, 160, 330, 120, T.hex("#0B1830"), 10, 3)
  Base.text("ATMOSPHERE CHART - LOAD ORDER", 170, 168, 330, 13, C.cyanLight)
  for i, k in ipairs(self.sequence) do
    local cx = 215 + (i - 1) * 78
    local done = i <= #self.loaded
    if i == #self.loaded + 1 and self.state == "play" then -- this one is next
      T.set(C.caution, 0.6 + 0.4 * math.sin(t * 7)); lg.setLineWidth(5); lg.circle("line", cx, 230, 29); lg.setLineWidth(1)
    end
    lg.setColor(CANISTERS[k].color); lg.circle("fill", cx, 230, 20)
    T.set(C.ink); lg.setLineWidth(3); lg.circle("line", cx, 230, 20); lg.setLineWidth(1)
    if done then T.set(C.white); lg.setLineWidth(4); lg.line(cx - 9, 230, cx - 2, 238, cx + 11, 220); lg.setLineWidth(1) end
    Base.text(tostring(i), cx - 20, 254, 40, 12, C.offWhite)
  end
  -- rotating scrubber chambers
  local cx, cy, r = 760, 250, 90
  T.set(C.ink); lg.circle("fill", cx, cy, r + 14)
  T.set(self.flash > 0 and C.critical or C.metalShade); lg.circle("fill", cx, cy, r + 8)
  T.set(T.hex("#1B2140")); lg.circle("fill", cx, cy, r)
  local spin = t * 0.6
  for i = 1, self.LENGTH do
    local a = spin + (i - 1) * 2 * math.pi / self.LENGTH
    local x, y = cx + math.cos(a) * 58, cy + math.sin(a) * 58
    T.set(C.ink); lg.circle("fill", x, y, 22)
    if self.loaded[i] then lg.setColor(CANISTERS[self.loaded[i]].color) else T.set(C.metalDark) end
    lg.circle("fill", x, y, 18)
  end
  -- CO2 readout
  local co2 = self:co2()
  Base.text("CABIN CO2", 920, 180, 180, 15, C.cyanLight)
  Base.text(string.format("%.2f%%", co2), 920, 202, 180, 34, co2 < 0.5 and C.good or C.critical)
  T.meter(940, 250, 140, 10, co2 / 1.2, co2 < 0.5 and C.good or C.critical)
  for _, b in ipairs(self.buttons) do
    local hot = math.abs(self.mx - b.x) < 50 and math.abs(self.my - b.y) < 70
    drawCanister(b.x, b.y - (hot and 6 or 0), b.key, 1)
  end
  for i = 1, self.MAX_MISTAKES do
    T.circle(Base.AX + 30 + i * 30, Base.AY + 410, 10, i <= self.MAX_MISTAKES - self.mistakes and C.caution or C.critical, 2)
  end
end

------------------------------------------------------------------------------
-- Just the Right Air: two big buttons add or let out oxygen. Keep the gauge
-- in the green while Vulcan takes five breaths (breathing uses oxygen up, so
-- it slowly sinks). Vulcan shows how the air feels.
------------------------------------------------------------------------------
local Gas = Base.extend({
  system = "AIR SYSTEM - OXYGEN", title = "Just the Right Air",
  hint = "Click + or - to keep the oxygen in the GREEN zone while Vulcan takes 5 breaths!",
  LO = 18, HI = 24, TOP = 36, STEP = 3, USE = 0.9, BREATH = 1.2, GOAL = 5,
  PLUS = { x = 860, y = 210, w = 230, h = 120 }, MINUS = { x = 860, y = 370, w = 230, h = 120 },
})
P.gasmix = Gas

function Gas:setup()
  self.o2 = self:rand() < 0.65 and 8 or 32
  self.breaths, self.breathTime = 0, 0
end
function Gas:ok() return self.o2 >= self.LO and self.o2 <= self.HI end
function Gas:progress() return self.state == "won" and 1 or (self.breaths + self.breathTime / self.BREATH) / self.GOAL end
function Gas:update(dt)
  if not self:tick(dt) then return end
  self.o2 = math.max(2, self.o2 - self.USE * dt)
  if self:ok() then
    self.breathTime = self.breathTime + dt
    if self.breathTime >= self.BREATH then
      self.breathTime, self.breaths = 0, self.breaths + 1
      if self.breaths >= self.GOAL then self:win("Just right! About 21% oxygen, like the air on Earth.") end
    end
  end
end
function Gas:change(d) if self.state == "play" then self.o2 = Base.clamp(self.o2 + d, 2, self.TOP) end end
function Gas:mousepressed(x, y)
  Base.mousepressed(self, x, y)
  if Base.inside(x, y, self.PLUS) then self:change(self.STEP) elseif Base.inside(x, y, self.MINUS) then self:change(-self.STEP) end
end
function Gas:keypressed(k)
  if k == "up" or k == "right" or k == "=" then self:change(self.STEP) elseif k == "down" or k == "left" or k == "-" then self:change(-self.STEP) end
end
function Gas:solve()
  while self.state == "play" do self.o2 = 21; self:update(0.1) end
end

function Gas:draw(t)
  local T = require("src.ui.theme")
  local C, lg = T.C, love.graphics
  local x, y, w, h = 250, 180, 64, 340
  local lo, hi = self.LO / self.TOP, self.HI / self.TOP
  Base.tube(x, y, w, h, { { 0, lo, T.hex("#4FA8FF") }, { lo, hi, T.hex("#58D977") }, { hi, 1, T.hex("#FF6B5E") } }, self.o2 / self.TOP)
  Base.text("OXYGEN", x - 40, y - 34, w + 80, 18, C.cyanLight)
  Base.text(string.format("%d%%", math.floor(self.o2 + 0.5)), x - 40, y + h + 14, w + 80, 26, self:ok() and C.good or C.white)
  local lx = x + w + 24
  Base.text("TOO MUCH", lx, y + h * (1 - hi) / 2 - 10, 130, 17, T.hex("#FF8A7F"), "left")
  Base.text("JUST RIGHT", lx, y + h * (1 - (lo + hi) / 2) - 11, 130, 19, C.good, "left")
  Base.text("TOO LITTLE", lx, y + h * (1 - lo / 2) - 10, 130, 17, T.hex("#7FC0FF"), "left")
  -- Vulcan: breathing, sleepy or dizzy
  local vx, vy = 640, 510
  local img = require("src.assets").image("assets/vulcan_idle.png")
  local ok, low = self:ok(), self.o2 < self.LO
  if img then
    local s = 270 / img:getHeight()
    local breathe = ok and 1 + 0.03 * math.sin(self.breathTime / self.BREATH * 2 * math.pi) or 1
    local lean = low and 0.16 or (not ok and math.sin(t * 9) * 0.07 or 0)
    lg.setColor(1, 1, 1); lg.draw(img, vx, vy, lean, s * breathe, s * breathe, img:getWidth() / 2, img:getHeight())
  end
  local feel = ok and "Ahh, fresh air!" or (low and "So sleepy..." or "I feel dizzy!")
  T.set(C.ink); lg.rectangle("fill", vx - 113, 163, 226, 56, 16, 16)
  T.set(C.offWhite); lg.rectangle("fill", vx - 110, 166, 220, 50, 14, 14); lg.polygon("fill", vx - 12, 215, vx + 12, 215, vx, 232)
  Base.text(feel, vx - 110, 179, 220, 20, C.ink)
  if ok then
    for k = 0, 3 do
      local q = (t * 0.6 + k / 4) % 1
      T.set(C.oxygen, 0.8 * (1 - q)); lg.circle("line", vx + 60 + 20 * math.sin(k * 2 + t), 380 - q * 120, 6 + k * 2)
    end
  end
  for i = 1, self.GOAL do
    T.circle(vx - 88 + (i - 1) * 44, 540, 15, i <= self.breaths and C.good or C.metalDark, 3)
  end
  Base.text("BREATHS", vx - 100, 560, 200, 14, C.cyanLight)
  -- the two buttons; the helpful one pulses
  for _, b in ipairs({ { self.PLUS, "+ OXYGEN", C.oxygen, low }, { self.MINUS, "- OXYGEN", C.caution, not ok and not low } }) do
    local r = b[1]
    if b[4] and self.state == "play" then
      T.set(C.white, 0.5 + 0.5 * math.sin(t * 7)); lg.setLineWidth(6); lg.rectangle("line", r.x - 9, r.y - 9, r.w + 18, r.h + 18, 18, 18); lg.setLineWidth(1)
    end
    Base.button("", r.x, r.y, r.w, r.h, b[3], Base.inside(self.mx, self.my, r))
    Base.text(b[2], r.x, r.y + r.h / 2 - 16, r.w, 28, C.ink)
  end
end

return P
