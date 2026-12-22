--[[
  The astronaut's day
  ===================
  [REAL-WORLD] Space station crews follow a planned timetable: wake up at
  06:00, wash and eat breakfast, work, lunch around 13:00, more work, dinner,
  and bed at 21:30 (8.5 hours of sleep). The game's day uses those times.
  [GAME RULE] One real minute is four game hours, and the clock moves on to
  the next job when one is finished, so nobody has to wait.
  Hours are decimal: 19.5 = 19:30.
]]
local S = {}
S.WAKE = 6
S.BREAKFAST = 7
S.WORK = 8          -- the day's lesson
S.LUNCH = 13        -- a packed lunch: eaten without stopping the game
S.SURPRISE = 13.5   -- something Mission Control needs help with
S.AFTERNOON = 14.5  -- maintenance after a day of use (e.g. the dust filter)
S.FREE = 15.5       -- free time: a job outside, if you like
S.DINNER = 19
S.WASH = 20.5
S.BED = 21.5

function S.text(h)
  return string.format("%02d:%02d", math.floor(h) % 24, math.floor((h % 1) * 60 + 0.5))
end

-- which part of the day is it? (shown when the clock moves on)
function S.partOfDay(h)
  if h < 12 then return "MORNING" elseif h < 14 then return "MIDDAY" elseif h < 18 then return "AFTERNOON" end
  return "EVENING"
end
return S
