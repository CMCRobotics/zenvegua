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

-- Draw at various scales
view:draw(0, 0, 1)
assert(img._last_draw, "draw call not recorded")
assert(img._last_draw.x == 0, "draw x position incorrect")
assert(img._last_draw.y == 0, "draw y position incorrect")
assert(img._last_draw.sx == 1, "draw scale x incorrect")
assert(img._last_draw.sy == 1, "draw scale y incorrect")

view:draw(10, 20, 2)
assert(img._last_draw.x == 10, "draw x position incorrect")
assert(img._last_draw.y == 20, "draw y position incorrect")
assert(img._last_draw.sx == 2, "draw scale x incorrect")
assert(img._last_draw.sy == 2, "draw scale y incorrect")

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
