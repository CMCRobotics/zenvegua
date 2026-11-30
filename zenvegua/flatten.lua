-- Converts path commands to polylines. Curves are subdivided so that the chord
-- error stays below `tol` (in the same units as the path coordinates).
-- Output: list of { pts = {x1,y1,x2,y2,...}, closed = bool }.
local M = {}

local function clamp(n, lo, hi)
  if n < lo then return lo end
  if n > hi then return hi end
  return n
end

local function cubic_pts(out, x0, y0, x1, y1, x2, y2, x3, y3, tol)
  -- Bound on the second derivative controls the subdivision count:
  -- chord error <= 0.75 * dd / n^2.
  local ax, ay = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
  local bx, by = x1 - 2 * x2 + x3, y1 - 2 * y2 + y3
  local dd = math.max(math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by))
  local n = clamp(math.ceil(math.sqrt(0.75 * dd / tol)), 1, 500)
  for k = 1, n do
    local t = k / n
    local mt = 1 - t
    local a = mt * mt * mt
    local b = 3 * mt * mt * t
    local c = 3 * mt * t * t
    local d = t * t * t
    out[#out + 1] = a * x0 + b * x1 + c * x2 + d * x3
    out[#out + 1] = a * y0 + b * y1 + c * y2 + d * y3
  end
end

local function quad_pts(out, x0, y0, x1, y1, x2, y2, tol)
  local ax, ay = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
  local dd = math.sqrt(ax * ax + ay * ay)
  local n = clamp(math.ceil(math.sqrt(dd / (4 * tol))), 1, 500)
  for k = 1, n do
    local t = k / n
    local mt = 1 - t
    out[#out + 1] = mt * mt * x0 + 2 * mt * t * x1 + t * t * x2
    out[#out + 1] = mt * mt * y0 + 2 * mt * t * y1 + t * t * y2
  end
end

-- Endpoint-to-centre arc conversion (SVG implementation notes F.6.5).
local function arc_pts(out, x0, y0, rx, ry, phi_deg, fa, fs, x, y, tol)
  if x0 == x and y0 == y then return end
  rx, ry = math.abs(rx), math.abs(ry)
  if rx == 0 or ry == 0 then
    out[#out + 1] = x
    out[#out + 1] = y
    return
  end

  local phi = math.rad(phi_deg)
  local cp, sp = math.cos(phi), math.sin(phi)
  local dx2, dy2 = (x0 - x) / 2, (y0 - y) / 2
  local x1p = cp * dx2 + sp * dy2
  local y1p = -sp * dx2 + cp * dy2

  local lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
  if lam > 1 then
    local s = math.sqrt(lam)
    rx, ry = rx * s, ry * s
  end

  local rx2, ry2 = rx * rx, ry * ry
  local num = rx2 * ry2 - rx2 * y1p * y1p - ry2 * x1p * x1p
  local den = rx2 * y1p * y1p + ry2 * x1p * x1p
  local coef = 0
  if den > 0 then coef = math.sqrt(math.max(0, num / den)) end
  if fa == fs then coef = -coef end

  local cxp = coef * rx * y1p / ry
  local cyp = -coef * ry * x1p / rx
  local ccx = cp * cxp - sp * cyp + (x0 + x) / 2
  local ccy = sp * cxp + cp * cyp + (y0 + y) / 2

  local function angle(ux, uy, vx, vy)
    return math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
  end
  local ux, uy = (x1p - cxp) / rx, (y1p - cyp) / ry
  local vx, vy = (-x1p - cxp) / rx, (-y1p - cyp) / ry
  local th1 = angle(1, 0, ux, uy)
  local dth = angle(ux, uy, vx, vy)
  if fs == 0 and dth > 0 then
    dth = dth - 2 * math.pi
  elseif fs == 1 and dth < 0 then
    dth = dth + 2 * math.pi
  end

  local r = math.max(rx, ry)
  local step
  if tol >= r then step = math.pi / 2 else step = 2 * math.acos(1 - tol / r) end
  local n = clamp(math.ceil(math.abs(dth) / step), 1, 1000)

  for k = 1, n do
    local t = th1 + dth * k / n
    local ct, st = math.cos(t), math.sin(t)
    out[#out + 1] = ccx + rx * ct * cp - ry * st * sp
    out[#out + 1] = ccy + rx * ct * sp + ry * st * cp
  end
end

function M.polylines(cmds, tol)
  local out, cur = {}, nil
  local cx, cy, sx, sy = 0, 0, 0, 0

  local function start(x, y)
    cur = { pts = { x, y }, closed = false }
    out[#out + 1] = cur
  end

  local function ensure()
    if not cur then start(cx, cy) end
  end

  local function add(x, y)
    local p = cur.pts
    local n = #p
    if p[n - 1] == x and p[n] == y then return end -- skip repeated points
    p[n + 1] = x
    p[n + 2] = y
  end

  for _, c in ipairs(cmds) do
    if c.op == "M" then
      start(c.x, c.y)
      cx, cy = c.x, c.y
      sx, sy = cx, cy
    elseif c.op == "Z" then
      if cur then cur.closed = true end
      cur = nil
      cx, cy = sx, sy
    else
      ensure()
      if c.op == "L" then
        add(c.x, c.y)
      elseif c.op == "C" then
        local pts = {}
        cubic_pts(pts, cx, cy, c.x1, c.y1, c.x2, c.y2, c.x, c.y, tol)
        for k = 1, #pts, 2 do add(pts[k], pts[k + 1]) end
      elseif c.op == "Q" then
        local pts = {}
        quad_pts(pts, cx, cy, c.x1, c.y1, c.x, c.y, tol)
        for k = 1, #pts, 2 do add(pts[k], pts[k + 1]) end
      elseif c.op == "A" then
        local pts = {}
        arc_pts(pts, cx, cy, c.rx, c.ry, c.phi, c.fa, c.fs, c.x, c.y, tol)
        for k = 1, #pts, 2 do add(pts[k], pts[k + 1]) end
      end
      cx, cy = c.x, c.y
    end
  end

  return out
end

-- Bounding box of polylines as {x=, y=, w=, h=}, or nil when there are no points.
function M.bbox(polys)
  local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
  for _, pl in ipairs(polys) do
    local p = pl.pts
    for k = 1, #p, 2 do
      if p[k] < x0 then x0 = p[k] end
      if p[k] > x1 then x1 = p[k] end
      if p[k + 1] < y0 then y0 = p[k + 1] end
      if p[k + 1] > y1 then y1 = p[k + 1] end
    end
  end
  if x0 > x1 then return nil end
  return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

return M
