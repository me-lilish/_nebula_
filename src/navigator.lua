--[[
  Navigator: the walking route to the next task
  =============================================
  The guide arrow used to point straight at the goal, through walls and
  through locked rooms. This finds a route Vulcan can really walk: a coarse
  grid of standing spots (walls, locked rooms and furniture all respected)
  and the distance from every spot to the goal. The route from anywhere is
  then "always step to the closer neighbour".

  Pure Lua (no love.*). The grid is rebuilt only when a level opens rooms,
  the distances only when the goal changes.
]]
local Navigator = {}
Navigator.__index = Navigator

Navigator.STEP = 40
Navigator.X0, Navigator.Y0 = -1300, 0
Navigator.COLS, Navigator.ROWS = 93, 61 -- covers x -1300..2380, y 0..2400

local SIDE, DIAG, NEAR_WALL = 10, 14, 8 -- step costs; hugging a wall costs extra
local NB = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

-- blocked(x, y) -> true when Vulcan cannot stand there
function Navigator.new(blocked)
  local self = setmetatable({ free = {}, dist = nil, extra = {} }, Navigator)
  for r = 0, Navigator.ROWS - 1 do
    for c = 0, Navigator.COLS - 1 do
      local x, y = self:center(c, r)
      self.free[r * Navigator.COLS + c] = not blocked(x, y)
    end
  end
  for r = 0, Navigator.ROWS - 1 do
    for c = 0, Navigator.COLS - 1 do
      for _, n in ipairs(NB) do
        if not self:isFree(c + n[1], r + n[2]) then self.extra[r * Navigator.COLS + c] = NEAR_WALL break end
      end
    end
  end
  return self
end

function Navigator:center(c, r) return Navigator.X0 + c * Navigator.STEP, Navigator.Y0 + r * Navigator.STEP end

function Navigator:isFree(c, r)
  return c >= 0 and r >= 0 and c < Navigator.COLS and r < Navigator.ROWS and self.free[r * Navigator.COLS + c] == true
end

-- the best free spot near (x, y); reachable = only spots with a route to the goal
function Navigator:nearest(x, y, reachable)
  local c0 = math.floor((x - Navigator.X0) / Navigator.STEP + 0.5)
  local r0 = math.floor((y - Navigator.Y0) / Navigator.STEP + 0.5)
  local best, bestD
  for r = r0 - 3, r0 + 3 do
    for c = c0 - 3, c0 + 3 do
      if self:isFree(c, r) and (not reachable or self.dist[r * Navigator.COLS + c]) then
        local cx, cy = self:center(c, r)
        local d = (cx - x) ^ 2 + (cy - y) ^ 2
        if not bestD or d < bestD then best, bestD = { c, r }, d end
      end
    end
  end
  if best then return best[1], best[2] end
end

-- can Vulcan step from (c, r) to its neighbour n? (no cutting corners)
function Navigator:canStep(c, r, n)
  if not self:isFree(c + n[1], r + n[2]) then return false end
  return n[1] == 0 or n[2] == 0 or (self:isFree(c + n[1], r) and self:isFree(c, r + n[2]))
end

-- Distances from every spot to the goal (Dijkstra; small whole-number costs,
-- so a list of "buckets" per distance is enough).
function Navigator:setGoal(x, y)
  if self.goalX == x and self.goalY == y then return end
  self.goalX, self.goalY = x, y
  self.dist = {}
  local gc, gr = self:nearest(x, y)
  if not gc then return end
  local W = Navigator.COLS
  local buckets, last = { [0] = { gr * W + gc } }, 0
  self.dist[gr * W + gc] = 0
  local d = 0
  while d <= last do
    for _, id in ipairs(buckets[d] or {}) do
      if self.dist[id] == d then
        local c, r = id % W, math.floor(id / W)
        for _, n in ipairs(NB) do
          if self:canStep(c, r, n) then
            local to = (r + n[2]) * W + c + n[1]
            local nd = d + ((n[1] == 0 or n[2] == 0) and SIDE or DIAG) + (self.extra[to] or 0)
            if not self.dist[to] or nd < self.dist[to] then
              self.dist[to] = nd
              buckets[nd] = buckets[nd] or {}
              table.insert(buckets[nd], to)
              if nd > last then last = nd end
            end
          end
        end
      end
    end
    buckets[d] = nil
    d = d + 1
  end
end

-- The route from (x, y) to the goal: a list of { x, y } points, or nil when
-- there is no way to walk there.
function Navigator:route(x, y)
  if not self.dist then return nil end
  local c, r = self:nearest(x, y, true)
  if not c then return nil end
  local W = Navigator.COLS
  local path = {}
  while true do
    local cx, cy = self:center(c, r)
    path[#path + 1] = { cx, cy }
    local here = self.dist[r * W + c]
    if here == 0 or #path > 600 then break end
    local best, bestD
    for _, n in ipairs(NB) do
      if self:canStep(c, r, n) then
        local nd = self.dist[(r + n[2]) * W + c + n[1]]
        if nd and nd < here then
          -- total cost of going that way
          local cost = nd + ((n[1] == 0 or n[2] == 0) and SIDE or DIAG)
          if not bestD or cost < bestD then best, bestD = n, cost end
        end
      end
    end
    if not best then break end
    c, r = c + best[1], r + best[2]
  end
  return path
end

return Navigator
