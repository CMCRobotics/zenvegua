-- Scanline rasterizer and compositing.
--
-- A buffer is { w = width, h = height, data = flat array }. Pixel (x, y) with
-- zero-based x and y holds its premultiplied RGBA floats (0..1) at indices
-- (y*w + x)*4 + 1 .. +4.
--
-- Antialiasing: each pixel row is sampled on SUB sub-scanlines. Horizontal
-- coverage of each span is exact, so the result is 4 vertical samples per pixel.
local M = {}

local SUB = 4

function M.newbuffer(w, h)
  local data = {}
  for i = 1, w * h * 4 do data[i] = 0 end
  return { w = w, h = h, data = data }
end

-- Adds the horizontal coverage of span [xa, xb) to acc, for columns x0..x1.
local function add_span(acc, xa, xb, x0, x1)
  local lo, hi = x0, x1 + 1
  if xa < lo then xa = lo end
  if xb > hi then xb = hi end
  if xb <= xa then return end
  local ia = math.floor(xa)
  local ib = math.floor(xb)
  if ia == ib then
    acc[ia] = (acc[ia] or 0) + (xb - xa) / SUB
    return
  end
  acc[ia] = (acc[ia] or 0) + (ia + 1 - xa) / SUB
  for k = ia + 1, ib - 1 do
    acc[k] = (acc[k] or 0) + 1 / SUB
  end
  local f = xb - ib
  if f > 0 then acc[ib] = (acc[ib] or 0) + f / SUB end
end

-- Fills polygons (flat device-space arrays) with a paint.
-- paint: {r=,g=,b=,a=} (non-premultiplied, 0..1) or function(px, py) -> r,g,b,a
-- evenodd: true for the even-odd rule, false for nonzero.
function M.fill(buf, polys, evenodd, paint)
  local W, H = buf.w, buf.h
  local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
  local edges = {}

  for _, p in ipairs(polys) do
    local m = math.floor(#p / 2)
    for k = 0, m - 1 do
      local j = (k + 1) % m
      local ax, ay = p[2 * k + 1], p[2 * k + 2]
      local bx, by = p[2 * j + 1], p[2 * j + 2]
      if ax < minx then minx = ax end
      if ax > maxx then maxx = ax end
      if ay < miny then miny = ay end
      if ay > maxy then maxy = ay end
      if ay ~= by then
        if ay < by then
          edges[#edges + 1] = { ya = ay, yb = by, xa = ax, xb = bx, dir = 1 }
        else
          edges[#edges + 1] = { ya = by, yb = ay, xa = bx, xb = ax, dir = -1 }
        end
      end
    end
  end

  if #edges == 0 then return end
  local y0 = math.max(0, math.floor(miny))
  local y1 = math.min(H - 1, math.ceil(maxy) - 1)
  local x0 = math.max(0, math.floor(minx))
  local x1 = math.min(W - 1, math.ceil(maxx) - 1)
  if y0 > y1 or x0 > x1 then return end

  local data = buf.data
  local is_fn = type(paint) == "function"
  local pr, pg, pb, pa = 0, 0, 0, 0
  if not is_fn then pr, pg, pb, pa = paint.r, paint.g, paint.b, paint.a end

  for py = y0, y1 do
    local acc = {}
    local any = false
    for s = 0, SUB - 1 do
      local sy = py + (s + 0.5) / SUB
      local xs = {}
      for _, e in ipairs(edges) do
        if sy >= e.ya and sy < e.yb then
          local x = e.xa + (sy - e.ya) * (e.xb - e.xa) / (e.yb - e.ya)
          xs[#xs + 1] = { x, e.dir }
        end
      end
      table.sort(xs, function(a, b) return a[1] < b[1] end)
      local wind = 0
      for k = 1, #xs - 1 do
        wind = wind + xs[k][2]
        local inside
        if evenodd then inside = (wind % 2) ~= 0 else inside = wind ~= 0 end
        if inside then
          add_span(acc, xs[k][1], xs[k + 1][1], x0, x1)
          any = true
        end
      end
    end

    if any then
      for px = x0, x1 do
        local cov = acc[px]
        if cov and cov > 0 then
          if cov > 1 then cov = 1 end
          local r, g, b, a
          if is_fn then
            r, g, b, a = paint(px + 0.5, py + 0.5)
          else
            r, g, b, a = pr, pg, pb, pa
          end
          a = a * cov
          if a > 0 then
            local i = (py * W + px) * 4 + 1
            local ia = 1 - a
            data[i] = r * a + data[i] * ia
            data[i + 1] = g * a + data[i + 1] * ia
            data[i + 2] = b * a + data[i + 2] * ia
            data[i + 3] = a + data[i + 3] * ia
          end
        end
      end
    end
  end
end

-- Source-over composites layer src onto dst, scaled by alpha.
function M.composite(dst, src, alpha)
  local d, s = dst.data, src.data
  for i = 1, #d, 4 do
    local sa = s[i + 3] * alpha
    if sa > 0 then
      local ia = 1 - sa
      d[i] = s[i] * alpha + d[i] * ia
      d[i + 1] = s[i + 1] * alpha + d[i + 1] * ia
      d[i + 2] = s[i + 2] * alpha + d[i + 2] * ia
      d[i + 3] = sa + d[i + 3] * ia
    end
  end
end

-- Inclusive bounding box {x=, y=, w=, h=} of pixels that differ between a and b.
-- A nil a means "everything is new". Returns nil when nothing changed.
function M.diff(a, b)
  if not a then return { x = 0, y = 0, w = b.w, h = b.h } end
  local x0, y0, x1, y1 = math.huge, math.huge, -1, -1
  local da, db = a.data, b.data
  for y = 0, b.h - 1 do
    for x = 0, b.w - 1 do
      local i = (y * b.w + x) * 4 + 1
      if math.abs(da[i] - db[i]) > 1e-6 or math.abs(da[i + 1] - db[i + 1]) > 1e-6
        or math.abs(da[i + 2] - db[i + 2]) > 1e-6 or math.abs(da[i + 3] - db[i + 3]) > 1e-6 then
        if x < x0 then x0 = x end
        if x > x1 then x1 = x end
        if y < y0 then y0 = y end
        if y > y1 then y1 = y end
      end
    end
  end
  if x1 < 0 then return nil end
  return { x = x0, y = y0, w = x1 - x0 + 1, h = y1 - y0 + 1 }
end

local function byte(v)
  local n = math.floor(v * 255 + 0.5)
  if n < 0 then n = 0 elseif n > 255 then n = 255 end
  return string.char(n)
end

-- Serialises the buffer to an RGBA8 byte string, rows top to bottom.
-- bg = nil keeps alpha (non-premultiplied output). bg = {r,g,b} (0..1) composites
-- onto an opaque background and yields alpha 255 everywhere.
function M.to_rgba8(buf, bg)
  local d = buf.data
  local out = {}
  for i = 1, #d, 4 do
    local r, g, b, a = d[i], d[i + 1], d[i + 2], d[i + 3]
    if bg then
      local ia = 1 - a
      r = r + bg[1] * ia
      g = g + bg[2] * ia
      b = b + bg[3] * ia
      a = 1
    elseif a > 0 then
      r, g, b = r / a, g / a, b / a
    end
    out[#out + 1] = byte(r) .. byte(g) .. byte(b) .. byte(a)
  end
  return table.concat(out)
end

return M
