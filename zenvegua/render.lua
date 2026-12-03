-- Walks the scene tree and rasterizes it into a buffer.
local matrix = require("zenvegua.matrix")
local path = require("zenvegua.path")
local flatten = require("zenvegua.flatten")
local stroke = require("zenvegua.stroke")
local raster = require("zenvegua.raster")
local color = require("zenvegua.color")
local gradient = require("zenvegua.gradient")
local util = require("zenvegua.util")
local font = require("zenvegua.font")

local M = {}

-- Elements that are never drawn directly.
local SKIP = {
  defs = true, symbol = true, clipPath = true, mask = true, pattern = true,
  marker = true, linearGradient = true, radialGradient = true, style = true,
  title = true, desc = true, metadata = true, filter = true, stop = true,
  script = true,
}

local SHAPES = {
  path = true, rect = true, circle = true, ellipse = true,
  line = true, polyline = true, polygon = true,
}

-- Inherited properties and their defaults.
local DEFAULTS = {
  fill = "black",
  ["fill-rule"] = "nonzero",
  stroke = "none",
  ["stroke-width"] = "1",
  ["stroke-linecap"] = "butt",
  ["stroke-linejoin"] = "miter",
  ["stroke-miterlimit"] = "4",
  ["fill-opacity"] = "1",
  ["stroke-opacity"] = "1",
  color = "black",
}

-- Value of a property on this node: an override from set() wins over the markup.
local function own(node, prop)
  local o = node.overrides[prop]
  if o ~= nil then return o end
  return node.props[prop]
end

local function inherit(parent, node)
  local t = {}
  for k, v in pairs(parent) do t[k] = v end
  for k in pairs(DEFAULTS) do
    local v = own(node, k)
    if v ~= nil and v ~= "inherit" then t[k] = v end
  end
  return t
end

-- An override table {translate={tx,ty}, rotate={deg,cx,cy}, scale={sx,sy}} composes
-- as T * R * S (scale applied first). A matrix table or a transform string is also accepted.
local function to_matrix(o)
  if type(o) == "string" then return matrix.parse(o) end
  if o.a ~= nil then return o end
  local m = matrix.identity()
  if o.translate then
    m = matrix.mul(m, matrix.translate(o.translate[1] or 0, o.translate[2] or 0))
  end
  if o.rotate then
    local r = o.rotate
    local deg, cx, cy = r, 0, 0
    if type(r) == "table" then deg, cx, cy = r[1], r[2] or 0, r[3] or 0 end
    m = matrix.mul(m, matrix.about(matrix.rotate(deg), cx, cy))
  end
  if o.scale then
    local s = o.scale
    local sx, sy = s, s
    if type(s) == "table" then sx, sy = s[1], s[2] or s[1] end
    m = matrix.mul(m, matrix.scale(sx, sy))
  end
  return m
end

-- Local transform of a node: override applied after the original transform.
local function local_matrix(node)
  local o = node.overrides.transform
  if o == nil then return node.orig_transform end
  return matrix.mul(to_matrix(o), node.orig_transform)
end

local function scale_of(m)
  local s = math.sqrt(math.abs(m.a * m.d - m.b * m.c))
  if s < 1e-9 then s = 1e-9 end
  return s
end

local function transform_flat(p, m)
  local out = {}
  for i = 1, #p, 2 do
    local x, y = matrix.apply(m, p[i], p[i + 1])
    out[#out + 1] = x
    out[#out + 1] = y
  end
  return out
end

local function with_alpha(paint, alpha)
  if paint == nil or alpha <= 0 then return nil end
  if type(paint) == "table" then
    return { r = paint.r, g = paint.g, b = paint.b, a = paint.a * alpha }
  end
  return function(x, y)
    local r, g, b, a = paint(x, y)
    return r, g, b, a * alpha
  end
end

local function gradient_paint(doc, g, ctm, bbox)
  local spec = gradient.resolve(doc, g)
  local m
  if spec.units == "userSpaceOnUse" then
    m = matrix.mul(ctm, spec.transform)
  else
    if not bbox or bbox.w <= 0 or bbox.h <= 0 then return nil end
    local B = { a = bbox.w, b = 0, c = 0, d = bbox.h, e = bbox.x, f = bbox.y }
    m = matrix.mul(matrix.mul(ctm, B), spec.transform)
  end
  return gradient.paint(spec, m)
end

local function resolve_paint(doc, value, inh, ctm, bbox)
  if value == nil or value == "none" then return nil end
  if type(value) == "table" then return color.parse(value) end
  if type(value) ~= "string" then return nil end

  local ref = value:match("url%(%s*['\"]?#([^'\")%s]+)")
  if ref then
    local g = doc.ids[ref]
    if g and (g.tag == "linearGradient" or g.tag == "radialGradient") then
      return gradient_paint(doc, g, ctm, bbox)
    end
    local fallback = value:match("%)%s*(.-)%s*$")
    if fallback and fallback ~= "" then return color.parse(fallback) end
    return nil
  end
  if value == "currentColor" then return color.parse(inh.color) end
  return color.parse(value)
end

-- Shape geometry as absolute path commands, in user space.
local function geometry(doc, node)
  local a, t = node.attrs, node.tag
  local vbw, vbh = doc.vbw, doc.vbh
  local function f(v) return string.format("%.17g", v) end

  if t == "path" then
    return path.parse(a.d or "")
  elseif t == "line" then
    local x1, y1 = util.length(a.x1, vbw, 0), util.length(a.y1, vbh, 0)
    local x2, y2 = util.length(a.x2, vbw, 0), util.length(a.y2, vbh, 0)
    return path.parse("M" .. f(x1) .. " " .. f(y1) .. " L" .. f(x2) .. " " .. f(y2))
  elseif t == "rect" then
    local x, y = util.length(a.x, vbw, 0), util.length(a.y, vbh, 0)
    local w, h = util.length(a.width, vbw, 0), util.length(a.height, vbh, 0)
    if w <= 0 or h <= 0 then return nil end
    local rx = util.length(a.rx, vbw, nil)
    local ry = util.length(a.ry, vbh, nil)
    if rx == nil and ry == nil then
      rx, ry = 0, 0
    elseif rx == nil then
      rx = ry
    elseif ry == nil then
      ry = rx
    end
    rx = math.min(math.max(rx, 0), w / 2)
    ry = math.min(math.max(ry, 0), h / 2)
    if rx <= 0 or ry <= 0 then
      return path.parse("M" .. f(x) .. " " .. f(y) .. " H" .. f(x + w) .. " V" .. f(y + h)
        .. " H" .. f(x) .. " Z")
    end
    local d = table.concat({
      "M", f(x + rx), f(y), "H", f(x + w - rx),
      "A", f(rx), f(ry), "0 0 1", f(x + w), f(y + ry),
      "V", f(y + h - ry),
      "A", f(rx), f(ry), "0 0 1", f(x + w - rx), f(y + h),
      "H", f(x + rx),
      "A", f(rx), f(ry), "0 0 1", f(x), f(y + h - ry),
      "V", f(y + ry),
      "A", f(rx), f(ry), "0 0 1", f(x + rx), f(y), "Z",
    }, " ")
    return path.parse(d)
  elseif t == "circle" or t == "ellipse" then
    local cx, cy = util.length(a.cx, vbw, 0), util.length(a.cy, vbh, 0)
    local rx, ry
    if t == "circle" then
      rx = util.length(a.r, math.sqrt((vbw * vbw + vbh * vbh) / 2), 0)
      ry = rx
    else
      rx = util.length(a.rx, vbw, 0)
      ry = util.length(a.ry, vbh, 0)
    end
    if rx <= 0 or ry <= 0 then return nil end
    local d = "M" .. f(cx - rx) .. " " .. f(cy)
      .. " A" .. f(rx) .. " " .. f(ry) .. " 0 1 0 " .. f(cx + rx) .. " " .. f(cy)
      .. " A" .. f(rx) .. " " .. f(ry) .. " 0 1 0 " .. f(cx - rx) .. " " .. f(cy) .. " Z"
    return path.parse(d)
  elseif t == "polyline" or t == "polygon" then
    local n = util.numbers(a.points or "")
    if #n < 4 then return nil end
    local parts = { "M" .. f(n[1]) .. " " .. f(n[2]) }
    for k = 3, #n - 1, 2 do
      parts[#parts + 1] = "L" .. f(n[k]) .. " " .. f(n[k + 1])
    end
    if t == "polygon" then parts[#parts + 1] = "Z" end
    return path.parse(table.concat(parts, " "))
  end
  return nil
end

local function draw_shape(doc, node, m, inh, buf)
  local cmds = geometry(doc, node)
  if not cmds then return end

  local polys = flatten.polylines(cmds, doc.tolerance / scale_of(m))
  local bbox = flatten.bbox(polys)
  if not bbox then return end

  -- Fill
  local fill_alpha = util.opacity(inh["fill-opacity"])
  local fp = with_alpha(resolve_paint(doc, inh.fill, inh, m, bbox), fill_alpha)
  if fp then
    local dev = {}
    for i, pl in ipairs(polys) do dev[i] = transform_flat(pl.pts, m) end
    raster.fill(buf, dev, inh["fill-rule"] == "evenodd", fp)
  end

  -- Stroke: outline in user space, then transformed like the fill
  local sw = util.num(inh["stroke-width"]) or 1
  if sw > 0 then
    local sp = with_alpha(resolve_paint(doc, inh.stroke, inh, m, bbox),
      util.opacity(inh["stroke-opacity"]))
    if sp then
      local outline = stroke.stroke(polys, sw, {
        join = inh["stroke-linejoin"],
        cap = inh["stroke-linecap"],
        miterlimit = util.num(inh["stroke-miterlimit"]) or 4,
      })
      local dev = {}
      for i, p in ipairs(outline) do dev[i] = transform_flat(p, m) end
      raster.fill(buf, dev, false, sp)
    end
  end
end

local function draw_text(doc, node, m, inh, buf)
  local text = node.text or ""
  if text == "" then return end

  -- Get text position from x/y attributes
  local x = util.num(node.attrs.x) or 0
  local y = util.num(node.attrs.y) or 0
  local font_size = util.num(inh["font-size"]) or font.height

  -- Get text color from fill (stroked outlines use fill color)
  local fill_alpha = util.opacity(inh["fill-opacity"])
  local paint = with_alpha(resolve_paint(doc, inh.fill, inh, m, nil), fill_alpha)
  if not paint then return end

  -- Calculate scale from font size
  local font_scale = font_size / font.height
  local stroke_width = 0.6 * font_scale  -- Scale stroke width with font size

  -- Render each character
  local px = x
  for i = 1, #text do
    local char_code = string.byte(text, i)
    local g = font.get(char_code)
    if g then
      -- Parse glyph path
      local cmds = path.parse(g.path)
      if cmds then
        local polys = flatten.polylines(cmds, doc.tolerance / scale_of(m))

        -- Build transformation: scale + translate to position
        local char_m = matrix.identity()
        char_m = matrix.mul(char_m, matrix.scale(font_scale, font_scale))
        char_m = matrix.mul(char_m, matrix.translate(px, y))
        char_m = matrix.mul(m, char_m)

        -- Render glyph as stroked outline (not filled)
        local outline = stroke.stroke(polys, stroke_width, {
          join = "round",
          cap = "round",
          miterlimit = 4,
        })
        local dev = {}
        for j, p in ipairs(outline) do dev[j] = transform_flat(p, char_m) end
        raster.fill(buf, dev, false, paint)
      end
      px = px + g.width * font_scale
    end
  end
end

local draw

local function content(doc, node, m, inh, buf, depth)
  local t = node.tag
  if t == "g" or t == "a" or t == "switch" then
    for _, c in ipairs(node.children) do draw(doc, c, m, inh, buf, depth + 1) end
  elseif t == "svg" then
    -- nested viewport: only its x/y offset is applied (no clipping)
    local mm = matrix.mul(m, matrix.translate(util.length(node.attrs.x, doc.vbw, 0),
      util.length(node.attrs.y, doc.vbh, 0)))
    for _, c in ipairs(node.children) do draw(doc, c, mm, inh, buf, depth + 1) end
  elseif t == "use" then
    local ref = node.attrs.href or node.attrs["xlink:href"]
    local id = ref and ref:match("^#(.+)$")
    local target = id and doc.ids[id]
    if target then
      local mm = matrix.mul(m, matrix.translate(util.length(node.attrs.x, doc.vbw, 0),
        util.length(node.attrs.y, doc.vbh, 0)))
      draw(doc, target, mm, inh, buf, depth + 1)
    end
  elseif t == "text" or t == "tspan" then
    draw_text(doc, node, m, inh, buf)
  elseif SHAPES[t] then
    draw_shape(doc, node, m, inh, buf)
  end
end

-- Draws node. parentM is the CTM of the parent; parentInh its inherited properties.
function draw(doc, node, parentM, parentInh, buf, depth)
  if depth > 32 or SKIP[node.tag] then return end
  local m = matrix.mul(parentM, local_matrix(node))
  local op = util.opacity(own(node, "opacity"))
  if op <= 0 then return end
  local inh = inherit(parentInh, node)
  if op < 1 then
    -- group opacity: render the subtree alone, then composite it
    local layer = raster.newbuffer(buf.w, buf.h)
    content(doc, node, m, inh, layer, depth)
    raster.composite(buf, layer, op)
  else
    content(doc, node, m, inh, buf, depth)
  end
end

-- Renders the whole document into buf (which must be cleared first).
function M.draw_root(doc, buf)
  local base = {}
  for k, v in pairs(DEFAULTS) do base[k] = v end
  local inh = inherit(base, doc.root)
  for _, c in ipairs(doc.root.children) do
    draw(doc, c, doc.root_matrix, inh, buf, 0)
  end
end

return M
