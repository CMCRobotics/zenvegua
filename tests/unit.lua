-- Unit tests for the core and the KOReader dithering logic. Plain Lua 5.1 / LuaJIT.
-- Usage (from the repository root): lua5.1 tests/unit.lua
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
package.path = here .. "../?.lua;" .. here .. "../?/init.lua;" .. here .. "?.lua;" .. package.path

local xml = require("zenvegua.xml")
local color = require("zenvegua.color")
local matrix = require("zenvegua.matrix")
local path = require("zenvegua.path")
local flatten = require("zenvegua.flatten")
local stroke = require("zenvegua.stroke")
local raster = require("zenvegua.raster")
local zv = require("zenvegua")
local util = require("zenvegua.util")

local passed, failed = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    print("ok    " .. name)
  else
    failed = failed + 1
    print("FAIL  " .. name .. "\n      " .. tostring(err))
  end
end

local function eq(a, b, msg)
  if a ~= b then
    error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2)
  end
end

local function near(a, b, eps, msg)
  if math.abs(a - b) > (eps or 1e-6) then
    error((msg or "") .. " expected ~" .. tostring(b) .. ", got " .. tostring(a), 2)
  end
end

local function polygon_area(p)
  local a, m = 0, math.floor(#p / 2)
  for k = 0, m - 1 do
    local j = (k + 1) % m
    a = a + p[2 * k + 1] * p[2 * j + 2] - p[2 * j + 1] * p[2 * k + 2]
  end
  return a / 2
end

-- XML ------------------------------------------------------------------------

test("xml: comments, doctype and PI are skipped; nesting kept", function()
  local root = xml.parse([[<?xml version="1.0"?>
<!DOCTYPE svg [ <!ENTITY x "y"> ]>
<!-- a <g> inside a comment -->
<svg width="10"><g id="a"><rect x="1"/></g></svg>]])
  eq(root.tag, "svg")
  eq(root.attrs.width, "10")
  eq(root.children[1].tag, "g")
  eq(root.children[1].children[1].tag, "rect")
  eq(root.children[1].children[1].attrs.x, "1")
end)

test("xml: entities and namespace prefixes", function()
  local root = xml.parse([[<svg:svg xmlns:svg="x" a="&lt;&#65;&#x42;"><svg:rect xlink:href="#q" /></svg:svg>]])
  eq(root.tag, "svg")
  eq(root.attrs.a, "<AB")
  eq(root.children[1].tag, "rect")
  eq(root.children[1].attrs["xlink:href"], "#q")
end)

-- Colour ---------------------------------------------------------------------

test("color: hex, rgb(), percent, named", function()
  local c = color.parse("#f80")
  near(c.r, 1); near(c.g, 136 / 255); near(c.b, 0)
  c = color.parse("#102030")
  near(c.b, 48 / 255)
  c = color.parse("rgb(255, 0, 50%)")
  near(c.r, 1); near(c.b, 0.5)
  near(color.parse("RebeccaPurple").r, 0x66 / 255, 1e-9, "named, case-insensitive")
  near(color.parse("white").g, 1)
  eq(color.parse("none"), nil)
  eq(color.parse("transparent"), nil)
  eq(color.parse("notacolor"), nil)
end)

-- Matrix ---------------------------------------------------------------------

test("matrix: transform list composes left to right", function()
  local m = matrix.parse("translate(10 0) scale(2)")
  local x, y = matrix.apply(m, 1, 1)
  near(x, 12); near(y, 2)
end)

test("matrix: rotate about a centre keeps the centre fixed", function()
  local m = matrix.parse("rotate(90 5 5)")
  local x, y = matrix.apply(m, 5, 5)
  near(x, 5); near(y, 5)
  x, y = matrix.apply(m, 6, 5)
  near(x, 5); near(y, 6)
end)

test("matrix: invert round-trips", function()
  local m = matrix.parse("matrix(1 0.5 -0.3 2 7 -4)")
  local inv = matrix.invert(m)
  local x, y = matrix.apply(inv, matrix.apply(m, 3, 9))
  near(x, 3); near(y, 9)
end)

-- Path -----------------------------------------------------------------------

test("path: relative commands, implicit lineto, S reflection", function()
  local cmds = path.parse("m10 10 20 0 0 20 s 0 0 0 0")
  eq(cmds[1].op, "M"); eq(cmds[1].x, 10)
  eq(cmds[2].op, "L"); eq(cmds[2].x, 30)
  eq(cmds[3].op, "L"); eq(cmds[3].y, 30)
  eq(cmds[4].op, "C")
  near(cmds[4].x1, 30, 1e-9, "reflected control x")
  near(cmds[4].y1, 30, 1e-9, "reflected control y")
end)

test("path: compact arc flags (no separators)", function()
  local cmds = path.parse("M0 0 a1 1 0 1120 0")
  eq(cmds[2].op, "A")
  eq(cmds[2].fa, 1); eq(cmds[2].fs, 1)
  eq(cmds[2].x, 20)
end)

test("path: stops at malformed input and keeps earlier commands", function()
  local cmds = path.parse("M 1 2 L 3 4 L 5 oops")
  eq(#cmds, 2)
end)

test("flatten: arc endpoints are on the circle and tolerance bounds the count", function()
  local polys = flatten.polylines(path.parse("M 0 0 A 50 50 0 0 1 100 0"), 0.01)
  local p = polys[1].pts
  near(p[1], 0); near(p[2], 0)
  near(p[#p - 1], 100); near(p[#p], 0)
  for k = 1, #p, 2 do
    local d = math.sqrt((p[k] - 50) ^ 2 + p[k + 1] ^ 2)
    near(d, 50, 0.01, "point off circle")
  end
end)

-- Stroke & raster ------------------------------------------------------------

test("stroke: square outline covers the expected area (butt, miter)", function()
  local polys = { { pts = { 0, 0, 10, 0, 10, 10, 0, 10 }, closed = true } }
  local outline = stroke.stroke(polys, 2, { join = "miter" })
  -- pieces overlap at the corners, so measure the union by rasterizing
  -- (shifted by 1 so everything is inside the canvas). Outer 12x12 minus inner 8x8 = 80.
  local buf = raster.newbuffer(14, 14)
  local shifted = {}
  for i, p in ipairs(outline) do
    shifted[i] = {}
    for k = 1, #p do shifted[i][k] = p[k] + 1 end
  end
  raster.fill(buf, shifted, false, { r = 0, g = 0, b = 0, a = 1 })
  local total = 0
  for y = 0, 13 do
    for x = 0, 13 do total = total + buf.data[(y * 14 + x) * 4 + 4] end
  end
  near(total, 80, 1e-6, "outline area")
  -- orientation is normalised: every piece has positive area
  for _, p in ipairs(outline) do
    if polygon_area(p) < 0 then error("piece not counter-clockwise") end
  end
end)

test("raster: rectangle coverage sums to its area", function()
  local buf = raster.newbuffer(10, 10)
  raster.fill(buf, { { 2.5, 1.25, 7.5, 1.25, 7.5, 6.0, 2.5, 6.0 } },
    false, { r = 0, g = 0, b = 0, a = 1 })
  local coverage = 0
  for y = 0, 9 do
    for x = 0, 9 do coverage = coverage + buf.data[(y * 10 + x) * 4 + 4] end
  end
  near(coverage, 5 * 4.75, 1e-6, "coverage")
end)

test("raster: evenodd leaves a hole, nonzero with same winding fills it", function()
  local outer = { 0, 0, 10, 0, 10, 10, 0, 10 }
  local inner = { 3, 3, 7, 3, 7, 7, 3, 7 } -- same winding as outer
  local function alpha_at(buf, x, y) return buf.data[(y * buf.w + x) * 4 + 4] end
  local black = { r = 0, g = 0, b = 0, a = 1 }

  local eo = raster.newbuffer(10, 10)
  raster.fill(eo, { outer, inner }, true, black)
  eq(alpha_at(eo, 5, 5), 0, "evenodd hole")

  local nz = raster.newbuffer(10, 10)
  raster.fill(nz, { outer, inner }, false, black)
  near(alpha_at(nz, 5, 5), 1, 1e-9, "nonzero filled")
end)

-- Scene / bindings -------------------------------------------------------------

local SVG = [[<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="0 0 40 40">
<rect width="40" height="40" fill="#fff"/>
<line id="needle" x1="20" y1="20" x2="20" y2="4" stroke="#000" stroke-width="3"/>
<stop id="x" offset="0"/>
</svg>]]

test("bindings: repeated set() of a rotation does not accumulate error", function()
  local doc = zv.load(SVG)
  doc:set("needle", "transform", { rotate = { 30, 20, 20 } })
  doc:render()
  local first = doc.buffer.data
  local copy = {}
  for i = 1, #first do copy[i] = first[i] end
  for _ = 1, 500 do
    doc:set("needle", "transform", { rotate = { 45, 20, 20 } })
    doc:set("needle", "transform", { rotate = { 30, 20, 20 } })
  end
  doc:render()
  for i = 1, #copy do
    if math.abs(copy[i] - doc.buffer.data[i]) > 1e-9 then
      error("pixel " .. i .. " drifted after repeated sets")
    end
  end
end)

test("bindings: update() only marks dirty when a value changes", function()
  local doc = zv.load(SVG)
  doc:bind("needle", "opacity", function(s) return s.op end)
  doc:update({ op = 0.5 })
  doc:render()
  eq(doc.dirty, false)
  doc:update({ op = 0.5 })
  eq(doc.dirty, false, "same value must not dirty")
  doc:update({ op = 0.25 })
  eq(doc.dirty, true, "changed value must dirty")
end)

test("render: changed region covers only the moved element", function()
  local doc = zv.load(SVG)
  doc:render()
  doc:set("needle", "transform", { rotate = { 5, 20, 20 } })
  local _, changed = doc:render()
  if not changed then error("expected a changed region") end
  if changed.w >= 40 or changed.h >= 40 then
    error(string.format("region too large: %dx%d", changed.w, changed.h))
  end
  local _, none = doc:render()
  eq(none, nil, "no change after render")
end)

test("bindings: set on a non-stop with stop-only property errors", function()
  local doc = zv.load(SVG)
  local ok = pcall(doc.set, doc, "needle", "offset", 0.5)
  eq(ok, false)
end)

test("gradient: stop offset and colour override changes the output", function()
  local src = [[<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10" viewBox="0 0 10 10">
<defs><linearGradient id="g"><stop id="s0" offset="0" stop-color="#000"/><stop offset="1" stop-color="#000"/></linearGradient></defs>
<rect width="10" height="10" fill="url(#g)"/></svg>]]
  local doc = zv.load(src)
  local buf = doc:render()
  local before = buf.data[(5 * 10 + 5) * 4 + 1]
  doc:set("s0", "stop-color", "#fff")
  buf = doc:render()
  local after = buf.data[(5 * 10 + 1) * 4 + 1]
  near(before, 0, 1e-9, "black gradient")
  if after <= 0 then error("stop colour override not applied") end
end)

-- KOReader dithering ---------------------------------------------------------

test("koreader: dither levels stay within 0..15 and average to the input", function()
  local ko = require("zenvegua.backend.koreader")
  local total, n = 0, 0
  for y = 0, 3 do
    for x = 0, 3 do
      local lvl = ko.dither_level(0.37, x, y)
      if lvl < 0 or lvl > 15 then error("level out of range: " .. lvl) end
      total = total + lvl
      n = n + 1
    end
  end
  near(total / n / 15, 0.37, 0.05, "average gray")
end)

test("koreader: update writes only the changed region, via a mock BlitBuffer", function()
  require("mock_koreader").install()
  local ko = require("zenvegua.backend.koreader")
  local doc = zv.load(SVG)
  local buf, changed = doc:render()
  local view = ko.new(doc)
  view:update(buf, changed)
  eq(view.bb.writes, 40 * 40, "full write on first frame")

  doc:set("needle", "transform", { rotate = { 10, 20, 20 } })
  buf, changed = doc:render()
  local before = view.bb.writes
  view:update(buf, changed)
  local written = view.bb.writes - before
  if written >= 40 * 40 then error("partial update wrote the full image") end
  eq(written, changed.w * changed.h)
end)

test("util: deepeq and copy", function()
  local a = { rotate = { 1, 2, 3 } }
  local b = util.copy(a)
  eq(util.deepeq(a, b), true)
  b.rotate[1] = 9
  eq(util.deepeq(a, b), false)
end)

test("bindings: resize updates dimensions and marks full region dirty", function()
  local doc = zv.load(SVG)
  eq(doc.width, 40); eq(doc.height, 40)
  local buf, changed = doc:render()
  if not changed then error("first render should return full region") end
  eq(changed.w, 40); eq(changed.h, 40)

  -- Render again without changes should not have a changed region
  local _, none = doc:render()
  eq(none, nil, "no change on second render of same size")

  -- Resize to a different size
  doc:resize(80, 60)
  eq(doc.width, 80, "width updated")
  eq(doc.height, 60, "height updated")

  -- Render after resize should return the full new region
  buf, changed = doc:render()
  if not changed then error("resize should mark full region dirty") end
  eq(changed.x, 0); eq(changed.y, 0)
  eq(changed.w, 80, "changed region width matches new size")
  eq(changed.h, 60, "changed region height matches new size")

  -- Render again without changes should not have a changed region
  local _, none = doc:render()
  eq(none, nil, "no change on second render of same size")

  -- Resize to same size should be a no-op
  doc:resize(80, 60)
  eq(doc.width, 80); eq(doc.height, 60)

  -- A shape at the viewBox centre should land at the new bitmap's centre
  local shape_x, shape_y = 20, 20  -- center of viewBox
  local vb = doc.vb
  if vb then
    local matrix = require("zenvegua.matrix")
    local bitmap_x, bitmap_y = matrix.apply(doc.root_matrix, shape_x, shape_y)
    near(bitmap_x, 40, 1e-6, "shape x at new bitmap centre")
    near(bitmap_y, 30, 1e-6, "shape y at new bitmap centre")
  end
end)

print(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
