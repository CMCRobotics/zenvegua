-- Offline check of the KOReader backend: renders an SVG, runs the real
-- zenvegua/backend/koreader.lua over it (with the mock BlitBuffer), and writes the
-- 16-level dithered result as a grayscale PGM you can open in any image viewer.
--
-- Usage (from the repository root):
--   lua5.1 tests/dump_koreader.lua [input.svg] [output.pgm]
-- Defaults: tests/svg/gradients_linear.svg -> tests/out/koreader_gradients_linear.pgm
-- Convert for viewing:  convert tests/out/koreader_gradients_linear.pgm -scale 300% view.png
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
package.path = here .. "../?.lua;" .. here .. "../?/init.lua;" .. here .. "?.lua;" .. package.path

require("mock_koreader").install()
local zv = require("zenvegua")
local ko = require("zenvegua.backend.koreader")

local input = arg[1] or (here .. "svg/gradients_linear.svg")
local name = input:match("([^/]+)%.svg$") or "out"
local output = arg[2] or (here .. "out/koreader_" .. name .. ".pgm")

local f = assert(io.open(input, "rb"))
local src = f:read("*a")
f:close()

local doc = zv.load(src, { tolerance = 0.1 })
local buf, changed = doc:render()
local view = ko.new(doc)
view:update(buf, changed)

local bb = view.bb
local rows = {}
for y = 0, bb.h - 1 do
  local row = {}
  for x = 0, bb.w - 1 do
    -- every pixel is written on a full update; a missing one would be a bug
    local v = bb.pixels[y * bb.w + x]
    assert(v ~= nil, string.format("pixel (%d,%d) was never written", x, y))
    row[#row + 1] = string.char(v)
  end
  rows[#rows + 1] = table.concat(row)
end

local out = assert(io.open(output, "wb"))
out:write(string.format("P5\n%d %d\n255\n", bb.w, bb.h), table.concat(rows))
out:close()

-- Report the distinct levels so you can confirm all 16 are used.
local seen, count = {}, 0
for _, v in pairs(bb.pixels) do
  if not seen[v] then seen[v] = true; count = count + 1 end
end
print(string.format("wrote %s (%dx%d, %d distinct gray values)", output, bb.w, bb.h, count))
