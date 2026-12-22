--[[
  Radiation - configuration (src/radiation_system.lua)
  ====================================================
  [REAL-WORLD RELATIONSHIP] The Moon has no thick atmosphere or magnetic
  field, so solar storms reach the surface. Piling lunar soil (regolith)
  around a habitat blocks much of that radiation.
  [GAME RULE] The three-minute warning, storm length, nine shield units and
  nine sections are simplifications chosen for play.
]]

local config = {}

config.FIRST_WARNING_AT_SEC = 180   -- [GAME RULE] first warning 3 minutes in
config.WARNING_LEAD_SEC     = 180   -- [GAME RULE] three real minutes to prepare (was 2: too short
                                    -- for slower children; the storm comes early once shields are up)
config.STORM_DURATION_SEC   = 35    -- [GAME RULE] (was 45: nothing to do but wait)
-- [GAME RULE] radiation is fast: an unshielded crew runs the emergency
-- countdown 1.5x faster (45 s limit -> 30 s), so it still fails in a storm
config.EXPOSED_TIMER_SPEED  = 1.5
-- [GAME RULE] once every shield is placed the storm arrives soon, instead
-- of leaving the child waiting minutes with nothing to do
config.READY_STORM_LEAD_SEC = 12
config.STORM_INTERVAL_SEC   = 20 * 60 -- [GAME RULE] next warning after a storm ends

-- [GAME RULE] Regolith is represented by 9 shield units, one per section.
config.SHIELD_UNITS = 9
config.SECTIONS = {
  { id = "crew",       name = "Crew & sleep" },
  { id = "air",        name = "Air" },
  { id = "water",      name = "Water" },
  { id = "food",       name = "Food" },
  { id = "power",      name = "Power" },
  { id = "greenhouse", name = "Greenhouse" },
  { id = "waste",      name = "Waste" },
  { id = "entrance",   name = "Entrance" },
  { id = "storage",    name = "Storage" },
}

config.LOADER_UNITS_PER_USE = 3     -- [GAME RULE] regolith units loaded per click
config.LOADER_POWER_COST    = 2     -- [GAME RULE]
config.DEPLOY_POWER_COST    = 2     -- [GAME RULE] per Shield Control Panel click

-- [GAME RULE] Unshielded sections lose integrity during a storm. Crossing
-- the damage line breaks equipment there: salvage parts + a little dust.
config.SECTION_DAMAGE_PER_SEC = 2
config.SECTION_DAMAGE_LINE = 50
config.DAMAGE_SALVAGE_PARTS = 2
config.DAMAGE_CABIN_DUST = 5

return config
