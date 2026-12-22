--[[
  Surprises: small problems Mission Control calls about, so every day is a
  little different. Each one only touches a system the child has learned.
    level   : the system's level (it can happen on later days)
    apply   : makes the problem real, so the station really has work to do
]]
return {
  { id = "leak", level = 3, station = "water", text = "A water pipe is leaking! Fix it at the Water Recycler.",
    news = "MISSION CONTROL: Water leak! Can you help?",
    apply = function(ls) ls.potableWater = math.max(35, ls.potableWater - 25); ls.wastewater = math.max(ls.wastewater, 20) end },
  { id = "dusty", level = 2, station = "trace", text = "The air is dusty! Change the filter in the Dust Filter Unit.",
    news = "MISSION CONTROL: Moon dust got into the air. Can you help?",
    apply = function(ls) ls.dust:addCabinDust(math.max(0, 35 - ls.dust.cabinDust)); ls.dust.filterUses = 1 end },
  { id = "plants", level = 4, station = "growlight", text = "The plants look sad. Tune their lights at the Grow-Light Timer.",
    news = "MISSION CONTROL: The plants need better light!",
    apply = function(ls) ls.growth = math.min(ls.growth, 60) end },
  { id = "rover", level = 5, station = "recycle", text = "The rover broke down! Save its parts at the Machine Recycler.",
    news = "MISSION CONTROL: The rover broke down. We need spare parts!",
    apply = function(ls) ls.salvageParts = ls.salvageParts + 3 end },
  { id = "stuffy", level = 6, station = "co2", text = "The air feels stuffy. Run the CO2 Scrubber!",
    news = "MISSION CONTROL: Too much CO2 in the air. Can you help?",
    apply = function(ls) ls.air.carbonDioxidePercent = math.max(ls.air.carbonDioxidePercent, 0.6); ls.air:_refresh(); ls.capturedCO2 = math.min(ls.capturedCO2, 10) end },
  { id = "cloudy", level = 7, station = "solar", text = "The solar panels turned away! Aim them at the Sun again.",
    news = "MISSION CONTROL: The solar panels are pointing the wrong way!",
    apply = function(ls) ls.solarAim = math.min(ls.solarAim, 50); ls.battery = math.min(ls.battery, 65) end },
}
