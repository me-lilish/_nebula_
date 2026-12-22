-- Screen fitting (plain Lua): wide phones get a wider game instead of black
-- bars, the panels stay at their edges and grow on phones, taps map back.
-- Run from the repository root:  lua tests/test_layout.lua
package.path = "./?.lua;" .. package.path
local T = require("tests.helpers")
local test, eq = T.test, T.eq
local Layout = require("src.ui.layout")
local Touch = require("src.ui.touch")
local HUD = require("src.ui.hud")

local function near(a, b, msg) eq(math.abs(a - b) < 0.01, true, (msg or "") .. " " .. tostring(a) .. " vs " .. tostring(b)) end

test("a 16:9 screen keeps the 1280 x 720 layout at normal size", function()
  Layout.fit(1920, 1080)
  eq(Layout.VW, 1280); eq(Layout.OX, 0); eq(Layout.RX, 0); near(Layout.ui, 1); near(Layout.scale, 1.5)
end)

test("a 20:9 phone fills its width, panels at the edges and 20% bigger", function()
  Layout.fit(2400, 1080)
  eq(Layout.VW, 1600); eq(Layout.RX, 320); eq(Layout.OX, 160); near(Layout.ui, 1.2); near(Layout.scale, 1.5)
  -- the right group's right edge stays at the screen's right edge
  local x = Layout.fromGroup("right", 1280, 10); near(x, 1600)
  -- the left group's left edge stays at the screen's left edge
  local lx = Layout.fromGroup("left", 0, 0); near(lx, 0)
  -- the pause panel (rows 46..634) fits on screen when bigger
  local _, top = Layout.fromGroup("pause", 640, 46); local _, bottom = Layout.fromGroup("pause", 640, 634)
  eq(top >= 0 and bottom <= 720, true, "pause panel fits")
  local _, mt = Layout.fromGroup("center", 640, 64); local _, mb = Layout.fromGroup("center", 640, 656)
  eq(mt >= 0 and mb <= 720, true, "mini-game panel fits")
end)

test("taps map back exactly into every group", function()
  Layout.fit(2400, 1080)
  for _, g in ipairs({ "left", "leftBottom", "right", "rightBottom", "top", "bottom", "center", "pause" }) do
    local sx, sy = Layout.fromGroup(g, 321, 456)
    local x, y = Layout.toGroup(g, sx, sy)
    near(x, 321, g); near(y, 456, g)
  end
end)

test("touch buttons and the pause button follow the right edge", function()
  Layout.fit(2400, 1080)
  local t = Touch.new()
  for _, b in ipairs(Touch.BUTTONS) do eq(t:press(10, b.x + Layout.RX, b.y), b.id); t:release(10) end
  eq(HUD.hitPause(HUD.PAUSE.x + Layout.RX, HUD.PAUSE.y), true)
  eq(HUD.hitPause(HUD.PAUSE.x, HUD.PAUSE.y), false)
  Layout.fit(1280, 720) -- back to the default for other tests
end)

T.finish()
