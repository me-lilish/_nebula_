--[[
  Human needs - configuration (src/human_system.lua)
  ==================================================
  [REAL-WORLD RELATIONSHIP] Astronauts need sleep, food and bathroom breaks;
  missing them makes people tired, weak and unwell.
  [GAME RULE] Every number below is a simplified game value, not medical
  advice. Times are REAL seconds; 15 real seconds = 1 game hour.
]]

local config = {}

-- Must match REAL_SECONDS_PER_GAME_HOUR in src/life_support_config.lua
config.HOUR_SEC = 15
local H = config.HOUR_SEC

config.HEALTH_START = 100
config.HEALTH_MAX = 100
-- Health status: good >= 70, caution >= 40, danger > 0, critical at 0
config.HEALTH_CAUTION_BELOW = 70
config.HEALTH_DANGER_BELOW = 40

-- Sleep. [GAME RULE] Sleep is counted over the last game day as
-- 24 one-hour buckets, so a night that crosses midnight
-- still counts as one night.
config.SLEEP_TARGET_SEC = 8 * H          -- 8 simulated hours
config.SLEEP_MIN_SEC = 6 * H             -- below this -> fatigue
config.SLEEP_WINDOW_SEC = 24 * H         -- rolling simulated day
config.SLEEP_BUCKET_SEC = H
config.FATIGUE_HEALTH_LOSS_PER_SEC = 0.02

-- Hunger
-- [BALANCE] longer gaps (were 10/15 and 9/14 game hours): a meal and a
-- bathroom trip each came about once a real minute, on top of everything else
-- Meals are at fixed times (see src/schedule.lua): the longest normal gap is
-- dinner 19:00 -> breakfast 07:00, so the warning only comes after a missed meal.
config.HUNGER_WARNING_SEC = 14 * H
config.HUNGER_DANGER_SEC = 22 * H
config.HUNGER_HEALTH_LOSS_PER_SEC = 0.05

-- Bathroom
config.BATHROOM_NEED_SEC = 40 * H    -- (once a day, before bed)
config.BATHROOM_DANGER_SEC = 50 * H
config.BATHROOM_HEALTH_LOSS_PER_SEC = 0.03

-- Other health effects passed in by the coordinator
config.DUST_HEALTH_LOSS_PER_SEC = 0.01      -- Cabin Cleanliness at danger
config.HYGIENE_HEALTH_LOSS_PER_SEC = 0.01   -- toilet left full too long
config.RADIATION_HEALTH_LOSS_PER_SEC = 0.5  -- crew unshielded in a storm

-- Slow recovery when no need is unmet and nothing is hurting the crew
config.HEALTH_REGEN_PER_SEC = 0.02

return config
