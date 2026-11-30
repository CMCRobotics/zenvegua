-- 2D affine matrices {a,b,c,d,e,f} with x' = a*x + c*y + e, y' = b*x + d*y + f.
-- mul(p, q) returns p*q, which applies q first and then p.
local M = {}

function M.identity()
  return { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
end

function M.mul(p, q)
  return {
    a = p.a * q.a + p.c * q.b,
    b = p.b * q.a + p.d * q.b,
    c = p.a * q.c + p.c * q.d,
    d = p.b * q.c + p.d * q.d,
    e = p.a * q.e + p.c * q.f + p.e,
    f = p.b * q.e + p.d * q.f + p.f,
  }
end

function M.apply(m, x, y)
  return m.a * x + m.c * y + m.e, m.b * x + m.d * y + m.f
end

function M.invert(m)
  local det = m.a * m.d - m.b * m.c
  if det == 0 then return nil end
  local ia, ib = m.d / det, -m.b / det
  local ic, id = -m.c / det, m.a / det
  return {
    a = ia, b = ib, c = ic, d = id,
    e = -(ia * m.e + ic * m.f),
    f = -(ib * m.e + id * m.f),
  }
end

function M.translate(tx, ty)
  return { a = 1, b = 0, c = 0, d = 1, e = tx or 0, f = ty or 0 }
end

function M.scale(sx, sy)
  sy = sy or sx
  return { a = sx, b = 0, c = 0, d = sy, e = 0, f = 0 }
end

function M.rotate(deg)
  local r = math.rad(deg)
  local cs, sn = math.cos(r), math.sin(r)
  return { a = cs, b = sn, c = -sn, d = cs, e = 0, f = 0 }
end

function M.skewX(deg)
  return { a = 1, b = 0, c = math.tan(math.rad(deg)), d = 1, e = 0, f = 0 }
end

function M.skewY(deg)
  return { a = 1, b = math.tan(math.rad(deg)), c = 0, d = 1, e = 0, f = 0 }
end

-- m conjugated so that it rotates/scales about the point (cx, cy).
function M.about(m, cx, cy)
  return M.mul(M.translate(cx, cy), M.mul(m, M.translate(-cx, -cy)))
end

-- Parses an SVG transform attribute, e.g. "translate(10 20) rotate(45 5 5)".
function M.parse(str)
  local m = M.identity()
  if not str then return m end
  for name, args in str:gmatch("(%a+%d*)%s*%(([^%)]*)%)") do
    local v = {}
    for tok in args:gmatch("[^%s,]+") do
      local n = tonumber(tok)
      if n then v[#v + 1] = n end
    end
    local t = nil
    if name == "matrix" and #v == 6 then
      t = { a = v[1], b = v[2], c = v[3], d = v[4], e = v[5], f = v[6] }
    elseif name == "translate" and #v >= 1 then
      t = M.translate(v[1], v[2] or 0)
    elseif name == "scale" and #v >= 1 then
      t = M.scale(v[1], v[2] or v[1])
    elseif name == "rotate" and #v >= 1 then
      t = M.rotate(v[1])
      if #v >= 3 then t = M.about(t, v[2], v[3]) end
    elseif name == "skewX" and #v == 1 then
      t = M.skewX(v[1])
    elseif name == "skewY" and #v == 1 then
      t = M.skewY(v[1])
    end
    if t then m = M.mul(m, t) end
  end
  return m
end

return M
