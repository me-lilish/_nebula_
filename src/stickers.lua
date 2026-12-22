--[[
  Stickers: small goals to collect while playing (pure data)
  ==========================================================
  Nothing in the mission needs them; they reward exploring and playing.
    goal  : how many times it must happen
    image : the team's picture on the sticker (assets/...), or star / rock
  Counts are saved (src/progress.lua) and kept after "Start over".
]]
return {
  { id = "jump", goal = 10, name = "Moon Hopper", how = "Jump 10 times outside on the Moon.", image = "vulcan_idle" },
  { id = "photo", goal = 1, name = "Photographer", how = "Take a photo of Earth at the flag.", image = "menu/menu_earth" },
  { id = "clean", goal = 3, name = "Dust Buster", how = "Come home from the Moon with a clean suit 3 times.", image = "props/brush_station" },
  { id = "cook", goal = 3, name = "Space Chef", how = "Win the cooking game 3 times.", image = "props/food_dispenser" },
  { id = "rock", goal = 6, name = "Rock Hunter", how = "Find 6 Moon rocks.", rock = true },
  { id = "help", goal = 3, name = "Super Helper", how = "Solve 3 surprise problems for Mission Control.", image = "props/plumbing_bench" },
  { id = "win", goal = 15, name = "Game Champion", how = "Win 15 mini-games.", star = true },
  { id = "storm", goal = 1, name = "Storm Hero", how = "Keep the base safe in a solar storm.", image = "props/holo_table" },
}
