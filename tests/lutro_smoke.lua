#!/usr/bin/env lua5.1
-- Lutro backend smoke test: verify basic control flow with stubbed Lutro modules.
-- Usage: lua5.1 tests/lutro_smoke.lua

local here = (arg and arg[0] or ""):match("(.*/)") or "./"
package.path = here .. "../?.lua;" .. here .. "../?/init.lua;" .. here .. "?.lua;" .. package.path

local mock = require("mock_lutro")
mock.install()

local zv = require("zenvegua")
local lutrobk = require("zenvegua.backend.lutro")

-- Create a simple SVG
local svg = [[
  <svg width="100" height="100" viewBox="0 0 100 100">
    <circle id="circle" cx="50" cy="50" r="40" fill="red" stroke="blue" stroke-width="2" />
  </svg>
]]

-- Load, render, and display
local doc = zv.load(svg, { tolerance = 0.25, width = 100, height = 100 })
local view = lutrobk.new(doc, { bg = { 1, 1, 1 } })

-- Initial render
local buf, changed = doc:render()
assert(buf, "render returned nil buffer")
assert(buf.w == 100, "buffer width mismatch")
assert(buf.h == 100, "buffer height mismatch")
assert(#buf.data == 100 * 100 * 4, "buffer data size mismatch")
assert(changed, "initial render should mark region dirty")

-- Update view with buffer
local img = view:update(buf)
assert(img, "update should return image")
assert(img.w == 100, "image width mismatch")
assert(img.h == 100, "image height mismatch")

-- Draw at various scales. The backend draws one filled rectangle per pixel block.
local rects = _G.lutro.graphics.rects
local function draw_rects(x, y, scale)
  for i = #rects, 1, -1 do rects[i] = nil end
  view:draw(x, y, scale)
  return rects
end

local r1 = draw_rects(0, 0, 1)
assert(#r1 > 0, "draw call not recorded")
assert(r1[1].mode == "fill", "rectangles should be filled")
assert(r1[1].w == 1 and r1[1].h == 1, "1x1 block expected at scale 1")
assert(r1[1].x >= 0 and r1[1].y >= 0, "rectangle position incorrect")

local r2 = draw_rects(10, 20, 2)
assert(#r2 > 0, "scaled draw call not recorded")
assert(r2[1].w == 2 and r2[1].h == 2, "block size should scale with the draw scale")
assert(r2[1].x >= 10 and r2[1].y >= 20, "draw offset not applied")

-- Test bindings and state update
doc:bind("circle", "fill", function(state)
  return state.color
end)

doc:update({ color = "green" })
local buf2, changed2 = doc:render()
assert(changed2, "binding change should mark dirty")

-- Update view with new buffer
local img2 = view:update(buf2)
assert(img2, "second update should return image")

-- Test resize
doc:resize(50, 50)
assert(doc.width == 50, "resize width failed")
assert(doc.height == 50, "resize height failed")

local buf3, changed3 = doc:render()
assert(buf3.w == 50, "resized buffer width mismatch")
assert(buf3.h == 50, "resized buffer height mismatch")

print("✓ Lutro backend smoke test passed")
