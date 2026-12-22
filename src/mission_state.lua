--[[
  Mission progression: 8 life-support systems, one mission day each
  ==================================================================
  Pure logic (no love.*). Each LEVEL is one DAY on the Moon and unlocks one
  system's room(s). A day is a list of tasks at real astronaut times (see
  src/schedule.lua): breakfast, the day's lesson, a surprise, free time on
  the Moon, dinner, wash, bed. Going to bed ends the day.

  Systems the player has not unlocked yet are run by "Mission Control"
  (LifeSupport autopilot) so they stay safe until the child learns them.

    Day 1 Human     Crew Quarters        eat, bathroom, health check, sleep
    Day 2 Dust      Airlock              moonwalk + photo, brush, new filter
    Day 3 Water     Hydro-Plumbing Bay   reconnect pipes, balance tank valves
    Day 4 Food      Pantry & Hydroponics tune grow lights, harvest, store
    Day 5 Waste     Recycling Workshop   compost, recycle broken parts
    Day 6 Air       Atmosphere Hub       oxygen, CO2 cleaner, CO2 recycler
    Day 7 Power     Power Grid + Battery Power Saver, aim solar panels
    Day 8 Radiation Radiation Command    regolith, shields, survive the storm
  After Day 8 the base is the child's: free play, a new mixed day every day.

  Task fields: id, station, text, time (hour), and
    quick    : a routine the child already knows - no mini-game this time
    routine  : meals, wash, bed (never counted early)
    optional : free time; ends by itself at dinner time
    surprise : filled in at the start of the day (src/surprises.lua)
]]
local S = require("src.schedule")
local Mission = {}
Mission.__index = Mission

-- the routine around each day's lesson; cook / wash / sheep = with mini-game
local function day(work, o)
  local t = { { id = "breakfast", station = "foodstation", text = "Good morning! Eat your breakfast.", time = S.BREAKFAST, routine = true, quick = true } }
  for _, w in ipairs(work) do t[#t + 1] = w end
  t[#t + 1] = { id = "dinner", station = "foodstation", text = "Dinner time! Cook a warm meal.", time = S.DINNER, routine = true, quick = not o.cook }
  t[#t + 1] = { id = "wash", station = "toilet", text = "Wash up before bed in the Bathroom Pod.", time = S.WASH, routine = true, quick = not o.wash }
  t[#t + 1] = { id = "sleep", station = "sleep", text = "Bedtime! Sleep until 06:00.", time = S.BED, routine = true, quick = not o.sheep }
  return t
end
local SURPRISE = { id = "surprise", surprise = true, time = S.SURPRISE }

-- jobs on the Moon's surface (free time): level -> task
Mission.MOON_JOBS = {
  [1] = { id = "photo", station = "photo", text = "Take a photo of Earth at the flag." },
  [3] = { id = "ice", station = "ice", text = "Free time! Hunt for ice on the Moon.", time = S.FREE, optional = true },
  [4] = { id = "dome", station = "dome", text = "Free time! Patch the Greenhouse Dome outside.", time = S.FREE, optional = true },
  [5] = { id = "scrap", station = "scrap", text = "Free time! Fly the scrap drone outside.", time = S.FREE, optional = true },
  [6] = { id = "rocks", station = "rocks", text = "Free time! Find oxygen rocks on the Moon.", time = S.FREE, optional = true },
  [7] = { id = "panels", station = "panels", text = "Free time! Wipe the dust off the solar panels.", time = S.FREE, optional = true },
}
local MOON = Mission.MOON_JOBS

Mission.LEVELS = {
  { id = "human", name = "HUMAN SYSTEM", room = "Crew Quarters", rooms = { "quarters" },
    lesson = "Astronauts need food, the bathroom and sleep - just like on Earth!",
    tasks = {
      { id = "foodstation", station = "foodstation", text = "Eat breakfast at the Food Dispenser.", time = S.BREAKFAST, routine = true },
      { id = "toilet", station = "toilet", text = "Use the Bathroom Pod.", routine = true },
      { id = "vitals", station = "vitals", text = "Check your health at the Health Monitor.", time = S.WORK },
      { id = "dinner", station = "foodstation", text = "Dinner time! Get a warm meal.", time = S.DINNER, routine = true, quick = true },
      { id = "sleep", station = "sleep", text = "Bedtime! Sleep until 06:00.", time = S.BED, routine = true },
    } },
  { id = "dust", name = "DUST SYSTEM", room = "Airlock & Decon Bay", rooms = { "airlock" }, exterior = true,
    lesson = "Moon dust is sharp! Brush it off before it gets into the air.",
    tasks = day({
      { id = "outside", station = "outside", text = "Go out through the airlock onto the Moon.", time = S.WORK },
      MOON[1],
      { id = "dustoff", station = "dustoff", text = "Come back and brush the dust off your suit." },
      { id = "entrance", station = "entrance", text = "Walk in through the inner airlock door." },
      -- (after a day of use, not the moment you walk in)
      { id = "trace", station = "trace", text = "The dust filter worked all day. Now it is full: change it!", time = S.AFTERNOON },
    }, { cook = true }) },
  { id = "water", name = "WATER SYSTEM", room = "Hydro-Plumbing Bay", rooms = { "water" },
    lesson = "On the Moon, used water is cleaned and used again and again.",
    tasks = day({
      { id = "water", station = "water", text = "Reconnect the pipes at the Water Recycler.", time = S.WORK },
      { id = "valves", station = "valves", text = "Balance the Tank Valves." },
      MOON[3],
    }, { wash = true, sheep = true }) },
  { id = "food", name = "FOOD SYSTEM", room = "Pantry & Hydroponics", rooms = { "food" },
    lesson = "Plants grow without soil under special lights: hydroponics!",
    tasks = day({
      { id = "growlight", station = "growlight", text = "Tune the Grow-Light Timer.", time = S.WORK },
      { id = "greenhouse", station = "greenhouse", text = "Plant and harvest at the Hydroponic Garden." },
      { id = "foodstorage", station = "foodstorage", text = "Put the crops in the Food Cooler." },
      MOON[4],
    }, { cook = true }) },
  { id = "waste", name = "WASTE SYSTEM", room = "Recycling Workshop", rooms = { "waste" },
    lesson = "Nothing is thrown away: scraps become fertilizer, broken parts become spares.",
    tasks = day({
      { id = "compost", station = "compost", text = "Turn plant scraps into fertilizer.", time = S.WORK },
      { id = "recycle", station = "recycle", text = "Recycle the broken rover parts." },
      SURPRISE, MOON[5],
    }, { sheep = true }) },
  { id = "air", name = "AIR SYSTEM", room = "Atmosphere Hub", rooms = { "air" },
    lesson = "Oxygen comes from splitting water; CO2 is caught and recycled.",
    tasks = day({
      { id = "oxygen", station = "oxygen", text = "Make oxygen from water.", time = S.WORK },
      { id = "co2", station = "co2", text = "Clean the CO2 out of the air." },
      { id = "recycler", station = "recycler", text = "Recycle the CO2 into water." },
      SURPRISE, MOON[6],
    }, { cook = true }) },
  { id = "power", name = "POWER SYSTEM", room = "Power Grid & Battery Bank", rooms = { "power", "batteries" },
    lesson = "Solar panels make power by day; batteries keep the lights on at night.",
    tasks = day({
      { id = "battery", station = "battery", text = "Switch Power Saver at the Battery Bank.", time = S.WORK },
      { id = "solar", station = "solar", text = "Aim the solar panels at the Sun." },
      SURPRISE, MOON[7],
    }, { wash = true, sheep = true }) },
  { id = "radiation", name = "RADIATION SYSTEM", room = "Radiation Command", rooms = { "comms" },
    lesson = "Moon soil (regolith) piled on the habitat blocks solar storm radiation.",
    tasks = {
      { id = "regolith", station = "regolith", text = "A storm is coming! Load regolith." },
      { id = "shield", station = "shield", text = "Place all 9 shields at the holo-table." },
      { id = "survive", station = nil, text = "Stay safe until the solar storm is over." },
    } },
}

Mission.STORM_EVERY = 4 -- free play: a solar storm every 4th day

-- Free play after Day 8: a new, mixed day. rand(n) -> 1..n
function Mission.freeDayTasks(dayNumber, rand)
  local work = {}
  if dayNumber % Mission.STORM_EVERY == 0 then
    work[1] = { id = "regolith", station = "regolith", text = "A new storm is coming! Load regolith.", time = S.WORK }
    work[2] = { id = "shield", station = "shield", text = "Place all 9 shields at the holo-table." }
    work[3] = { id = "survive", station = nil, text = "Stay safe until the solar storm is over." }
  else
    work[1] = { id = "surprise", surprise = true, time = S.WORK }
    work[2] = { id = "surprise", surprise = true, time = S.SURPRISE }
    local jobs = { 1, 3, 4, 5, 6, 7 }
    local j = MOON[jobs[rand(#jobs)]]
    work[3] = { id = j.id, station = j.station, text = j.text, time = S.FREE, optional = true }
  end
  local turn = dayNumber % 3
  return day(work, { cook = turn == 0, wash = turn == 1, sheep = turn == 2 })
end

-- Systems each level hands over from Mission Control to the player
Mission.SYSTEMS = {
  human = { "human" }, dust = { "dust" }, water = { "water" }, food = { "food" },
  waste = { "waste" }, air = { "air" }, power = { "power" }, radiation = { "radiation" },
}

function Mission.new(opts)
  opts = opts or {}
  local self = setmetatable({}, Mission)
  self.level = 1        -- highest unlocked level
  self.task = 1         -- task index inside that level
  self.completed = {}
  self.done = false
  self:_startTasks()
  if opts.unlockAll then self.level, self.task, self.done = #Mission.LEVELS, 1, true end
  return self
end

-- Continue a saved game: jump to the start of `level` with every earlier
-- level finished (out-of-range values are clamped).
function Mission:startAt(level)
  level = math.max(1, math.min(#Mission.LEVELS, math.floor(tonumber(level) or 1)))
  self.level, self.task, self.done, self.early = level, 1, false, {}
  self.completed = {}
  for i = 1, level - 1 do
    for _, t in ipairs(Mission.LEVELS[i].tasks) do self.completed[t.id] = true end
  end
  self.freeDay = nil
  self:_startTasks()
  return self
end

-- today's own copy of the task list (surprises are filled in per game)
function Mission:_startTasks(list)
  self.tasks = {}
  for i, t in ipairs(list or Mission.LEVELS[self.level].tasks) do self.tasks[i] = t end
end

-- Free play: every system open, one mixed day after the other
function Mission:startFreeDay(dayNumber, tasks)
  self.level, self.task, self.done, self.early = #Mission.LEVELS, 1, false, {}
  self.freeDay = dayNumber
  self:_startTasks(tasks)
end

-- Replaces each "surprise" of today with a real one from pick(), or drops it
function Mission:fillSurprises(pick)
  for i = #self.tasks, 1, -1 do
    local t = self.tasks[i]
    if t.surprise then
      local s = pick()
      if s then
        self.tasks[i] = { id = "surprise_" .. s.id, station = s.station, text = s.text, time = t.time, event = s }
      else table.remove(self.tasks, i) end
    end
  end
end

function Mission:currentLevel() return Mission.LEVELS[self.level] end

-- Current objective { id, station, text, level } or nil when everything is done
function Mission:objective()
  if self.done then return nil end
  local t = self.tasks[self.task]
  return t and { id = t.id, station = t.station, text = t.text, level = self.level, time = t.time,
    quick = t.quick, optional = t.optional, event = t.event, routine = t.routine }
end

-- Tasks that only count at their turn (places to walk to, the storm). Machine
-- tasks done EARLY - before the mission asks for them - still count: without
-- this a quick player who, say, swapped the HEPA filter before walking in got
-- "already clean" later and was stuck on that step forever.
local IN_ORDER_ONLY = { outside = true, entrance = true, shield = true, survive = true }

function Mission:_laterTaskInLevel(id)
  for i = self.task + 1, #self.tasks do
    if self.tasks[i].id == id and not self.tasks[i].routine then return true end
  end
  return false
end

-- Moves to the next task; returns unlockedLevel, finishedGame
function Mission:_advance()
  if self.task < #self.tasks then
    self.task = self.task + 1
    return nil, false
  end
  if self.level < #Mission.LEVELS then
    self.level, self.task = self.level + 1, 1
    self.early = {}
    self:_startTasks()
    return Mission.LEVELS[self.level], false
  end
  self.done = true
  return nil, true
end

-- Completes the current task if `id` (a task or its station) matches (and any tasks right after it
-- that were already done early).
-- Returns completed (bool), unlockedLevel (table or nil), finishedGame (bool)
function Mission:complete(id)
  local o = self:objective()
  if not o then return false end
  self.early = self.early or {}
  if o.id ~= id and o.station ~= id then
    if not IN_ORDER_ONLY[id] and self:_laterTaskInLevel(id) then self.early[id] = true end
    return false
  end
  self.completed[o.id] = true
  local unlocked, finished = self:_advance()
  -- skip the following tasks of this level that were already done early
  while not unlocked and not finished do
    local nxt = self:objective()
    if not (nxt and self.early[nxt.id]) then break end
    self.completed[nxt.id] = true
    unlocked, finished = self:_advance()
  end
  return true, unlocked, finished
end

function Mission:isComplete() return self.done end

function Mission:levelOf(roomId)
  for i, lv in ipairs(Mission.LEVELS) do
    for _, r in ipairs(lv.rooms) do if r == roomId then return i, lv end end
  end
  return nil
end

function Mission:isRoomUnlocked(roomId)
  local i = self:levelOf(roomId)
  return i == nil or i <= self.level
end

function Mission:isLevelUnlocked(id)
  for i, lv in ipairs(Mission.LEVELS) do if lv.id == id then return i <= self.level end end
  return false
end

function Mission:exteriorUnlocked() return self:isLevelUnlocked("dust") end

-- Systems still run by Mission Control: { air = true, ... }
function Mission:autopilot()
  local a = {}
  for i, lv in ipairs(Mission.LEVELS) do
    if i > self.level then for _, s in ipairs(Mission.SYSTEMS[lv.id]) do a[s] = true end end
  end
  return a
end

return Mission
