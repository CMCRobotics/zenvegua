-- Converts polylines into filled polygons that cover the stroke outline.
-- Every piece (segment body, join, cap) is oriented counter-clockwise, so the
-- caller can fill all of them together with the nonzero rule without holes.
-- Supports joins miter/bevel/round and caps butt/square/round.
local M = {}

local CIRCLE_SEGMENTS = 24

-- Makes the flat polygon counter-clockwise (positive shoelace area).
local function orient(flat)
  local m = math.floor(#flat / 2)
  local area = 0
  for k = 0, m - 1 do
    local j = (k + 1) % m
    area = area + flat[2 * k + 1] * flat[2 * j + 2] - flat[2 * j + 1] * flat[2 * k + 2]
  end
  if area >= 0 then return flat end
  local r = {}
  for k = m - 1, 0, -1 do
    r[#r + 1] = flat[2 * k + 1]
    r[#r + 1] = flat[2 * k + 2]
  end
  return r
end

local function circle(cx, cy, r)
  local flat = {}
  for k = 0, CIRCLE_SEGMENTS - 1 do
    local t = 2 * math.pi * k / CIRCLE_SEGMENTS
    flat[#flat + 1] = cx + r * math.cos(t)
    flat[#flat + 1] = cy + r * math.sin(t)
  end
  return flat
end

-- polylines: list of {pts=flat, closed=bool} in user space.
-- opts: join ("miter"|"bevel"|"round"), cap ("butt"|"square"|"round"), miterlimit.
-- Returns a list of flat polygons in user space.
function M.stroke(polylines, width, opts)
  opts = opts or {}
  local hw = width / 2
  local join = opts.join or "miter"
  local cap = opts.cap or "butt"
  local miterlimit = opts.miterlimit or 4
  local out = {}

  local function add(flat)
    if #flat >= 6 then out[#out + 1] = orient(flat) end
  end

  local function cap_at(x, y, ux, uy)
    -- (ux, uy) is the unit direction pointing outward from the line end.
    if cap == "round" then
      add(circle(x, y, hw))
    elseif cap == "square" then
      local nx, ny = -uy * hw, ux * hw
      local ex, ey = ux * hw, uy * hw
      add({ x + nx, y + ny, x + nx + ex, y + ny + ey, x - nx + ex, y - ny + ey, x - nx, y - ny })
    end
  end

  local function join_at(s0, s1, vx, vy)
    local cross = s0.ux * s1.uy - s0.uy * s1.ux
    local dot = s0.ux * s1.ux + s0.uy * s1.uy
    if math.abs(cross) < 1e-12 and dot > 0 then return end -- straight continuation
    if join == "round" then
      add(circle(vx, vy, hw))
      return
    end
    -- The outer side of the turn is opposite the turning direction.
    local sg = (cross > 0) and -1 or 1
    local n0x, n0y = sg * (-s0.uy) * hw, sg * s0.ux * hw
    local n1x, n1y = sg * (-s1.uy) * hw, sg * s1.ux * hw
    if join == "miter" then
      -- miter length / stroke width = 1 / cos(phi/2), phi being the turn angle
      local c2 = math.sqrt(math.max(0, (1 + dot) / 2))
      if c2 > 1e-9 and 1 / c2 <= miterlimit then
        local mx, my = n0x + n1x, n0y + n1y
        local len = math.sqrt(mx * mx + my * my)
        if len > 1e-12 then
          local k = (hw / c2) / len
          add({ vx, vy, vx + n0x, vy + n0y, vx + mx * k, vy + my * k, vx + n1x, vy + n1y })
          return
        end
      end
    end
    add({ vx, vy, vx + n0x, vy + n0y, vx + n1x, vy + n1y }) -- bevel
  end

  for _, pl in ipairs(polylines) do
    local p = pl.pts
    local m = math.floor(#p / 2)
    local closed = pl.closed
    if closed and m > 1 and p[1] == p[2 * m - 1] and p[2] == p[2 * m] then
      m = m - 1 -- the closing point duplicates the first one
    end

    local segs = {}
    local count = closed and m or m - 1
    for k = 0, count - 1 do
      local j = (k + 1) % m
      local ax, ay = p[2 * k + 1], p[2 * k + 2]
      local bx, by = p[2 * j + 1], p[2 * j + 2]
      local dx, dy = bx - ax, by - ay
      local len = math.sqrt(dx * dx + dy * dy)
      if len > 1e-12 then
        segs[#segs + 1] = { ax = ax, ay = ay, bx = bx, by = by, ux = dx / len, uy = dy / len }
      end
    end
    if #segs == 0 then
      -- A lone point with a round cap still shows as a dot.
      if cap == "round" and m >= 1 then add(circle(p[1], p[2], hw)) end
    else
      for _, s in ipairs(segs) do
        local nx, ny = -s.uy * hw, s.ux * hw
        add({ s.ax + nx, s.ay + ny, s.bx + nx, s.by + ny, s.bx - nx, s.by - ny, s.ax - nx, s.ay - ny })
      end

      if closed then
        for k = 1, #segs do
          local s0 = segs[(k - 2) % #segs + 1]
          local s1 = segs[k]
          join_at(s0, s1, s1.ax, s1.ay)
        end
      else
        for k = 1, #segs - 1 do
          join_at(segs[k], segs[k + 1], segs[k + 1].ax, segs[k + 1].ay)
        end
        local first, last = segs[1], segs[#segs]
        cap_at(first.ax, first.ay, -first.ux, -first.uy)
        cap_at(last.bx, last.by, last.ux, last.uy)
      end
    end
  end

  return out
end

return M
