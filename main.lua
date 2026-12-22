-- Nebula: Junior Astronaut Mission Trainer - Love2D entry point.
-- Run from the repository root with:
--   love .          main menu -> briefing -> the Moon habitat
--   love . debug    the life-support debug readout
--
-- The game draws to a fixed 1280 x 720 virtual screen that is scaled to fit
-- any window size (the window is resizable).
-- In the game: Esc or P = pause menu (language, read aloud, sound, restart).
-- Progress (the level reached) and settings are saved automatically
-- (src/progress.lua, src/settings.lua; in a browser also in localStorage).

local RoomScene = require("src.room_scene")
local Layout = require("src.ui.layout")
local Theme = require("src.ui.theme")
local DebugScene = require("src.debug_scene")
local Menu = require("src.menu_scene")
local Audio = require("src.audio")
local Touch = require("src.ui.touch")
local I18n = require("src.i18n")
local TTS = require("src.tts")
local Settings = require("src.settings")
local PauseMenu = require("src.pause_menu")
local HUD = require("src.ui.hud")
local Store = require("src.store")
local Progress = require("src.progress")

local VW, VH = 1280, 720
local canvas
local scene, menu, room, audio
local touch = Touch.new()
local mode = "menu" -- "menu" | "game" | "debug"
local paused = false
local pause

local function viewTransform()
  local ww, wh = love.graphics.getDimensions()
  local s = Layout.scale
  return s, (ww - Layout.VW * s) / 2, (wh - VH * s) / 2
end

-- Fits the game to the window (see src/ui/layout.lua). The game is drawn
-- into a canvas at the screen's REAL resolution (dpiscale) and fonts are
-- made at that resolution too, so everything is sharp on phones.
local function refreshLayout()
  local changed = Layout.fit(love.graphics.getDimensions())
  if canvas and not changed then return end
  -- (Retina screens: several real pixels per window unit; 2 is plenty)
  local density = love.graphics.getDPIScale and love.graphics.getDPIScale() or 1
  local k = math.max(1, Layout.scale, math.min(2, Layout.scale * density))
  canvas = love.graphics.newCanvas(Layout.VW, VH, { dpiscale = k })
  -- (x the station zoom: the room signs are drawn zoomed in)
  if Theme.setPixelScale(k * RoomScene.ZOOM) and room and room.renderer then room.renderer:build() end
end

local function toVirtual(x, y)
  local s, ox, oy = viewTransform()
  return (x - ox) / s, (y - oy) / s
end

-- auto-save: a new level unlocked, or the whole mission finished
local function onProgress(kind, value)
  if kind == "level" then Progress.reachLevel(value)
  elseif kind == "complete" then
    -- the mission is done: next time the game goes on in free play (Day 9)
    Progress.finish(value); Progress.reachFreeDay(9)
  elseif kind == "free" then Progress.reachFreeDay(value)
  elseif kind == "rock" then Progress.addRock(value)
  elseif kind == "stickers" then Progress.saveStickers(value) end
end

-- continues from the saved level (Level 1 for a new game)
local function startGame()
  if not room then
    room = RoomScene.new({ campaign = true, puzzles = true,
      isDown = function(k) return not paused and (love.keyboard.isDown(k) or touch:isDown(k)) end })
    room.onProgress = onProgress
    room.onMainMenu = function() paused = false; menu.state = "menu"; mode = "menu" end
  end
  room.rocksFound, room.stickers = Progress.foundRocks(), Progress.stickerCounts()
  -- rocks found before there were stickers count too
  room.stickers.rock = math.max(room.stickers.rock or 0, math.min(6, room:rockCount()))
  if Progress.free > 0 then room:reset(8); room:startFreePlay(Progress.free)
  else room:reset(Progress.level) end
  mode = "game"
  paused = false
end

------------------------------------------------------------------------------
-- Settings shared by the main menu and the pause menu
------------------------------------------------------------------------------
local function setLanguage(lang)
  I18n.setLanguage(lang)
  -- the voice speaks English only: read aloud is greyed out in Arabic
  -- (and on phones, which have no voice the game can use)
  TTS.blocked = lang ~= "en" or not TTS.supported()
  if TTS.blocked then TTS.speak("") end
  Settings.lang = lang
  Settings.save()
  -- room signs are painted once into the station canvas: repaint them
  if room and room.renderer then room.renderer:build() end
end

local function nextLanguage()
  setLanguage(I18n.lang == "en" and "ar" or "en")
end

local function toggleReadAloud()
  if TTS.blocked then audio:play("sfx_error") return end
  TTS.setEnabled(not TTS.enabled)
  Settings.tts = TTS.enabled
  Settings.save()
  if TTS.enabled then TTS.speak("Read aloud is on.") end
end

local function toggleSound()
  Settings.mute = audio:toggleMute()
  Settings.save()
end

local function settingValue(id)
  if id == "lang" or id == "language" then return I18n.NAMES[I18n.lang] end
  if id == "tts" then
    if not TTS.supported() then return "PC & web only" end
    if TTS.blocked then return "English only" end
    return TTS.enabled and "ON" or "OFF"
  end
  if id == "sound" then return audio.muted and "OFF" or "ON" end
  return ""
end

local function openPause()
  paused = true
  touch.stick = nil
  pause:open()
  audio:play("sfx_click")
end

function love.load(args)
  love.graphics.setDefaultFilter("linear", "linear")
  local debug = false
  for _, a in ipairs(args or {}) do if a == "debug" then debug = true end end
  if debug then
    love.window.setTitle("Nebula - life support (debug)")
    love.window.setMode(1000, 640)
    scene = DebugScene.new()
    mode = "debug"
    return
  end
  love.window.setTitle("Space Mission - Junior Astronaut Trainer")
  local os_ = love.system.getOS()
  if os_ == "Web" then
    -- in a browser the page scales the 1280 x 720 canvas to fit the screen
    love.window.setMode(VW, VH, { resizable = false })
  elseif os_ == "Android" or os_ == "iOS" then
    -- phone app: the whole screen, landscape (the game scales to fit), and
    -- the touch controls from the very start
    love.window.setMode(VW, VH, { fullscreen = true, highdpi = os_ == "iOS" }) -- (Retina, see conf.lua)
    touch.enabled = true
    require("src.ui.hud").touchMode = true
  else
    love.window.setMode(VW, VH, { resizable = true, minwidth = 640, minheight = 360 })
  end
  local ok, icon = pcall(love.image.newImageData, "assets/icon.png")
  if ok then love.window.setIcon(icon) end
  refreshLayout()
  -- in a web browser there is nothing to quit to, and iPhone apps must not
  -- close themselves: Abort just stays on the menu there
  local onWeb = os_ == "Web" or os_ == "iOS"
  menu = Menu.new(startGame, function() if not onWeb then love.event.quit() end end)
  menu.touch = touch.enabled
  audio = Audio.new()
  menu.sound = function(name) audio:play(name) end

  -- saved settings and progress (the web page hands over its localStorage
  -- copies as start-up arguments, see src/store.lua)
  local startArgs = {}
  for _, list in ipairs({ args or {}, arg or {} }) do
    for _, a in ipairs(list) do startArgs[#startArgs + 1] = a end
  end
  Store.init(startArgs)
  Progress.load()
  menu.savedLevel = function() return Progress.hasSave() and Progress.level or nil end
  menu.savedFree = function() return Progress.free > 0 and Progress.free or nil end

  -- languages, read aloud, settings, pause menu
  I18n.install()
  Settings.load()
  setLanguage(Settings.lang)
  TTS.setEnabled(Settings.tts)
  if Settings.mute and not audio.muted then audio:toggleMute() end
  menu.onLanguage, menu.onTTS = nextLanguage, toggleReadAloud
  menu.onSpeak = function(text) TTS.speak(text) end
  menu.valueOf = settingValue
  menu.isDisabled = function(id) return id == "tts" and TTS.blocked end
  pause = PauseMenu.new({
    resume = function() paused = false end,
    language = nextLanguage,
    tts = toggleReadAloud,
    sound = toggleSound,
    restart = function() room:retry(); paused = false end,
    startover = function() Progress.startOver(); room:reset(1); paused = false end,
    menu = function() paused = false; menu.state = "menu"; mode = "menu" end,
    value = settingValue,
    disabled = function(id) return id == "tts" and TTS.blocked end,
  })
end

function love.quit()
  TTS.shutdown()
end

function love.update(dt)
  dt = math.min(dt, 0.1) -- a dragged window must not skip seconds of simulation
  if mode == "debug" then scene:update(dt) return end
  if mode == "menu" then
    local mx, my = toVirtual(love.mouse.getPosition())
    menu:update(dt, mx - Layout.OX, my)
    audio:updateMusic(dt, "menu")
    audio:silenceWorld(dt)
  elseif paused then
    audio:updateMusic(dt, audio.state or "ambient", 0.4)
    audio:silenceWorld(dt)
  else
    room:update(dt)
    audio:update(dt, room)
  end
end

function love.draw()
  if mode == "debug" then scene:draw() return end
  refreshLayout()
  love.graphics.setCanvas({ canvas, stencil = true })
  love.graphics.clear(0, 0, 0, 1)
  if mode == "menu" then
    -- the menu is centred on wide screens (its background fills the sides)
    love.graphics.push(); love.graphics.translate(Layout.OX, 0); menu:draw(); love.graphics.pop()
  else
    room:draw()
    if paused then
      Layout.push("pause")
      pause:draw(love.timer.getTime())
      love.graphics.pop()
    else
      if not room:endScreen() then
        touch:draw(room.puzzles:isOpen(), room.showTablet)
        if not room.puzzles:isOpen() and not room.showTablet then HUD.drawPauseButton(HUD.hitPause(toVirtual(love.mouse.getPosition()))) end
      end
    end
  end
  love.graphics.setCanvas()
  love.graphics.clear(0.03, 0.03, 0.08)
  local s, ox, oy = viewTransform()
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(canvas, ox, oy, 0, s, s)
end

function love.keypressed(key)
  if mode == "debug" then scene:keypressed(key) return end
  if key == "m" then toggleSound() return end
  if mode == "menu" then
    menu:keypressed(key)
  elseif paused then
    if pause:keypressed(key) then audio:play("sfx_click") end
  elseif (key == "escape" or key == "p") and not room.puzzles:isOpen() and not room:endScreen() then
    openPause()
  else
    room:keypressed(key)
  end
end

-- Touches arrive as touch events; the copies the system also sends as mouse
-- events (istouch = true) are ignored so nothing happens twice.
function love.mousereleased(x, y, button, istouch)
  if mode ~= "game" or istouch then return end
  local vx, vy = toVirtual(x, y)
  room:mousereleased(vx, vy, button)
end

function love.mousemoved(x, y, dx, dy, istouch)
  if mode ~= "game" or istouch then return end
  local vx, vy = toVirtual(x, y)
  if paused then pause:mousemoved(Layout.toGroup("pause", vx, vy)) return end
  room:mousemoved(vx, vy)
end

function love.mousepressed(x, y, button, istouch)
  if mode == "debug" or istouch then return end
  local vx, vy = toVirtual(x, y)
  if mode == "menu" then menu:mousepressed(vx - Layout.OX, vy, button)
  elseif paused then if pause:mousepressed(Layout.toGroup("pause", vx, vy)) then audio:play("sfx_click") end
  elseif button == 1 and not room.puzzles:isOpen() and not room:endScreen() and not room.showTablet and HUD.hitPause(vx, vy) then openPause()
  else room:mousepressed(vx, vy, button) end
end

------------------------------------------------------------------------------
-- Touch screens (phones / tablets, also in the browser build)
------------------------------------------------------------------------------
local puzzleTouch = nil -- the finger that is playing a mini-game

function love.touchpressed(id, x, y)
  if mode == "debug" then return end
  touch.enabled = true
  require("src.ui.hud").touchMode = true
  menu.touch = true
  local vx, vy = toVirtual(x, y)
  if mode == "menu" then menu:mousepressed(vx - Layout.OX, vy, 1) return end
  if paused then if pause:mousepressed(Layout.toGroup("pause", vx, vy)) then audio:play("sfx_click") end return end
  -- MISSION COMPLETE / game over: their own big buttons, no pause, no stick
  if room:endScreen() and not room.puzzles:isOpen() then
    room:mousemoved(vx, vy); room:mousepressed(vx, vy, 1)
    return
  end
  if not room.puzzles:isOpen() and not room.showTablet and HUD.hitPause(vx, vy) then openPause() return end
  if room.puzzles:isOpen() then
    if Touch.hit(Touch.CLOSE, Layout.toGroup("center", vx, vy)) then room:keypressed("escape") return end
    puzzleTouch = id
    room:mousemoved(vx, vy)
    room:mousepressed(vx, vy, 1)
    return
  end
  if room.showTablet then -- only the TABLET button (closes it) and taps on the page
    touch.stick = nil
    local b = touch:buttonAt(vx, vy)
    if b and b.id == "tab" then room:keypressed("tab") else room:mousepressed(vx, vy, 1) end
    return
  end
  local action = touch:press(id, vx, vy)
  if action == "use" then room:keypressed("e")
  elseif action == "tab" then room:keypressed("tab")
  elseif action == "jump" then room:keypressed("space")
  elseif action == nil then room:mousepressed(vx, vy, 1) end
end

function love.touchmoved(id, x, y)
  if mode ~= "game" or paused then return end
  local vx, vy = toVirtual(x, y)
  if puzzleTouch == id then room:mousemoved(vx, vy) else touch:move(id, vx, vy) end
end

function love.touchreleased(id, x, y)
  if mode ~= "game" then return end
  local vx, vy = toVirtual(x, y)
  if puzzleTouch == id then puzzleTouch = nil; room:mousereleased(vx, vy, 1) end
  touch:release(id)
end
