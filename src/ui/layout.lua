--[[
  Layout: how the game's virtual screen fits the real screen
  ===========================================================
  The game is laid out for 1280 x 720. On wider screens (most phones are
  about 20:9) the virtual screen grows wider (up to MAX_W) instead of
  showing black bars: the station fills the whole width, and the on-screen
  panels keep their places relative to the edges they belong to:
    left group   (clock, level, health, thumb-stick)  stays at the left edge
    middle group (task banner, mini-games, menus)     stays centred   (+OX)
    right group  (air / water / battery, buttons)     stays at the right (+RX)
  `scale` is real pixels per virtual pixel: the game draws at the screen's
  real resolution, so text and pictures stay sharp on phones.

  Pure Lua (no love.* calls): tests use the default 1280 x 720.
]]
local Layout = {}

Layout.BASE_W, Layout.VH = 1280, 720
Layout.MAX_W = 1600
Layout.VW = 1280   -- virtual width now in use
Layout.OX = 0      -- offset of the middle group
Layout.RX = 0      -- offset of the right group
Layout.scale = 1   -- real pixels per virtual pixel

-- Fits the virtual screen to a real window of ww x wh pixels.
-- Returns true when the layout changed.
function Layout.fit(ww, wh)
  if not ww or not wh or ww <= 0 or wh <= 0 then return false end
  local vw = math.floor(Layout.VH * ww / wh + 0.5)
  vw = math.max(Layout.BASE_W, math.min(Layout.MAX_W, vw))
  local scale = math.min(ww / vw, wh / Layout.VH)
  local changed = vw ~= Layout.VW or math.abs(scale - Layout.scale) > 0.001
  Layout.VW = vw
  Layout.RX = vw - Layout.BASE_W
  Layout.OX = math.floor(Layout.RX / 2)
  Layout.scale = scale
  local ui = 1 + (Layout.UI_MAX - 1) * Layout.RX / (Layout.MAX_W - Layout.BASE_W)
  changed = changed or math.abs(ui - Layout.ui) > 0.001
  Layout.ui = ui
  return changed
end

-- Dark backdrops behind menus and mini-games: a rectangle big enough to
-- cover the whole screen from inside any group (moved / scaled) frame.
function Layout.full()
  return -4000, -4000, 10000, 10000
end

------------------------------------------------------------------------------
-- Groups. On wide screens (phones) there is room to spare, so the panels are
-- drawn bigger (Layout.ui, up to 1.2x) for small hands and eyes; each group
-- grows from its own anchor (a corner, an edge middle or the centre), so the
-- groups never run into each other. Inside a group, coordinates are the
-- usual 1280 x 720 ones.
------------------------------------------------------------------------------
Layout.ui = 1
Layout.UI_MAX = 1.2

-- name -> { which offset, anchor x, anchor y [, screen y of the anchor] }
-- (anchor in 1280 x 720 coordinates; the pause panel is a little above the
-- middle, so its centre is moved to the screen's middle to fit when bigger)
local GROUPS = {
  left = { "none", 0, 0 }, leftBottom = { "none", 0, 720 },
  right = { "RX", 1280, 0 }, rightBottom = { "RX", 1280, 720 },
  top = { "OX", 640, 0 }, bottom = { "OX", 640, 720 }, center = { "OX", 640, 360 },
  pause = { "OX", 640, 340, 360 },
}

local function group(kind)
  local g = GROUPS[kind]
  local off = g[1] == "RX" and Layout.RX or (g[1] == "OX" and Layout.OX or 0)
  local ty = g[3]
  if g[4] and Layout.ui > 1 then ty = g[4] end
  return off, g[2], g[3], ty
end

-- group coordinates -> screen coordinates
function Layout.fromGroup(kind, x, y)
  local off, ax, ay, ty = group(kind)
  return off + ax + (x - ax) * Layout.ui, ty + (y - ay) * Layout.ui
end

-- screen coordinates (taps, the mouse) -> group coordinates
function Layout.toGroup(kind, x, y)
  local off, ax, ay, ty = group(kind)
  return (x - off - ax) / Layout.ui + ax, (y - ty) / Layout.ui + ay
end

-- love.graphics: draw the next things in that group (end with lg.pop())
function Layout.push(kind)
  local lg = love.graphics
  local off, ax, ay, ty = group(kind)
  lg.push()
  lg.translate(off + ax, ty)
  lg.scale(Layout.ui)
  lg.translate(-ax, -ay)
end

return Layout
