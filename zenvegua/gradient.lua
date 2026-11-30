-- Linear and radial gradients.
--
-- resolve(doc, node) collects the gradient description, following href / xlink:href
-- inheritance for attributes and stops.
-- paint(spec, m) returns a per-pixel paint function for a gradient whose space maps
-- to device space through the matrix m (m already includes bounding box and CTM).
local matrix = require("zenvegua.matrix")
local util = require("zenvegua.util")
local color = require("zenvegua.color")

local M = {}

local function own(node, prop)
  local o = node.overrides[prop]
  if o ~= nil then return o end
  return node.props[prop]
end

function M.resolve(doc, node)
  -- Inheritance chain: the node first, then whatever it references.
  local chain, seen = {}, {}
  local n = node
  while n and not seen[n] do
    chain[#chain + 1] = n
    seen[n] = true
    local href = n.attrs.href or n.attrs["xlink:href"]
    local id = href and href:match("^#(.+)$")
    n = id and doc.ids[id] or nil
  end

  local function attr(name)
    for _, c in ipairs(chain) do
      if c.attrs[name] ~= nil then return c.attrs[name] end
    end
    return nil
  end

  -- Stops come from the first element in the chain that defines any.
  local stop_nodes = {}
  for _, c in ipairs(chain) do
    for _, ch in ipairs(c.children) do
      if ch.tag == "stop" then stop_nodes[#stop_nodes + 1] = ch end
    end
    if #stop_nodes > 0 then break end
  end

  local stops = {}
  local last = 0
  for _, s in ipairs(stop_nodes) do
    local off = util.opacity(own(s, "offset") or "0")
    if off < last then off = last end
    last = off
    local col = color.parse(own(s, "stop-color") or "black")
      or { r = 0, g = 0, b = 0, a = 0 }
    local so = util.opacity(own(s, "stop-opacity"))
    stops[#stops + 1] = { offset = off, r = col.r, g = col.g, b = col.b, a = col.a * so }
  end

  local units = attr("gradientUnits") or "objectBoundingBox"
  local bb = units ~= "userSpaceOnUse"
  local function ref_for(axis)
    if bb then return 1 end
    if axis == "x" then return doc.vbw end
    if axis == "y" then return doc.vbh end
    return math.sqrt((doc.vbw * doc.vbw + doc.vbh * doc.vbh) / 2)
  end
  -- frac is the default expressed as a fraction of the reference length.
  local function coord(name, frac, axis)
    local ref = ref_for(axis)
    return util.length(attr(name), ref, frac * ref)
  end

  local spec = {
    kind = node.tag == "radialGradient" and "radial" or "linear",
    units = bb and "objectBoundingBox" or "userSpaceOnUse",
    spread = attr("spreadMethod") or "pad",
    transform = matrix.parse(attr("gradientTransform")),
    stops = stops,
  }

  if spec.kind == "linear" then
    spec.x1 = coord("x1", 0, "x")
    spec.y1 = coord("y1", 0, "y")
    spec.x2 = coord("x2", 1, "x")
    spec.y2 = coord("y2", 0, "y")
  else
    spec.cx = coord("cx", 0.5, "x")
    spec.cy = coord("cy", 0.5, "y")
    spec.r = coord("r", 0.5, "r")
    spec.fx = attr("fx") and coord("fx", 0.5, "x") or spec.cx
    spec.fy = attr("fy") and coord("fy", 0.5, "y") or spec.cy
  end
  return spec
end

local function spread_t(t, mode)
  if mode == "reflect" then
    t = t % 2
    if t > 1 then t = 2 - t end
  elseif mode == "repeat" then
    t = t - math.floor(t)
  else
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
  end
  return t
end

-- Returns a function(px, py) -> r, g, b, a for device-space pixel centres, or nil.
function M.paint(spec, m)
  local stops = spec.stops
  local ns = #stops
  local inv = matrix.invert(m)
  if ns == 0 or not inv then return nil end

  local first, last = stops[1], stops[ns]

  local function color_at(t)
    if ns == 1 or t <= first.offset then return first.r, first.g, first.b, first.a end
    if t >= last.offset then return last.r, last.g, last.b, last.a end
    for k = 1, ns - 1 do
      local a, b = stops[k], stops[k + 1]
      if t <= b.offset then
        local d = b.offset - a.offset
        local f = d > 0 and (t - a.offset) / d or 1
        return a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f,
          a.b + (b.b - a.b) * f, a.a + (b.a - a.a) * f
      end
    end
    return last.r, last.g, last.b, last.a
  end

  if spec.kind == "linear" then
    local x1, y1 = spec.x1, spec.y1
    local dX, dY = spec.x2 - x1, spec.y2 - y1
    local L = dX * dX + dY * dY
    return function(px, py)
      if L == 0 then return last.r, last.g, last.b, last.a end
      local gx, gy = matrix.apply(inv, px, py)
      local t = ((gx - x1) * dX + (gy - y1) * dY) / L
      return color_at(spread_t(t, spec.spread))
    end
  end

  -- Radial: find the largest t such that the point lies on the circle centred at
  -- f + t*(c - f) with radius t*r. The focal point is kept strictly inside the circle.
  local cx, cy, r = spec.cx, spec.cy, spec.r
  local fx, fy = spec.fx, spec.fy
  local dx, dy = cx - fx, cy - fy
  local dist = math.sqrt(dx * dx + dy * dy)
  local lim = r * 0.999
  if dist > lim and dist > 0 then
    local k = lim / dist
    fx, fy = cx - dx * k, cy - dy * k
    dx, dy = cx - fx, cy - fy
  end
  local aA = dx * dx + dy * dy - r * r

  return function(px, py)
    if r <= 0 then return last.r, last.g, last.b, last.a end
    local gx, gy = matrix.apply(inv, px, py)
    local qx, qy = gx - fx, gy - fy
    local bB = -2 * (qx * dx + qy * dy)
    local cC = qx * qx + qy * qy
    local t
    if math.abs(aA) < 1e-12 then
      if math.abs(bB) > 1e-12 then t = -cC / bB end
    else
      local disc = bB * bB - 4 * aA * cC
      if disc >= 0 then
        local sq = math.sqrt(disc)
        t = math.max((-bB + sq) / (2 * aA), (-bB - sq) / (2 * aA))
      end
    end
    if t == nil then return 0, 0, 0, 0 end
    return color_at(spread_t(t, spec.spread))
  end
end

return M
