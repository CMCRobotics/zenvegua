-- Golden-image test runner. Plain Lua, no LÖVE needed.
-- Usage (from the repository root): lua5.1 tests/run.lua   (or luajit tests/run.lua)
--
-- Renders every tests/svg/*.svg onto a white background, writes tests/out/<name>.ppm,
-- and compares it with tests/golden/<name>.ppm (made by tests/make_goldens.sh with
-- rsvg-convert). A test passes when at most BAD_FRACTION of pixels differ by more than
-- CHANNEL_TOL in some channel. Exits with status 1 if any test fails.
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
package.path = here .. "../?.lua;" .. here .. "../?/init.lua;" .. package.path

local zv = require("zenvegua")
local raster = require("zenvegua.raster")

local CHANNEL_TOL = 24      -- out of 255
local BAD_FRACTION = 0.01   -- allowed fraction of pixels above CHANNEL_TOL

local function read_file(p)
  local f = assert(io.open(p, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

-- Parses a binary P6 PPM. Returns width, height, pixel bytes (RGB string).
local function read_ppm(s)
  local w, h, maxv, pos = s:match("^P6%s+(%d+)%s+(%d+)%s+(%d+)%s()")
  assert(w, "not a P6 PPM")
  assert(tonumber(maxv) == 255, "unsupported PPM depth")
  return tonumber(w), tonumber(h), s:sub(pos)
end

local function write_ppm(path, w, h, rgb)
  local f = assert(io.open(path, "wb"))
  f:write(string.format("P6\n%d %d\n255\n", w, h), rgb)
  f:close()
end

local function list_svgs(dir)
  local names = {}
  local p = io.popen('ls "' .. dir .. '"')
  for line in p:lines() do
    local name = line:match("^(.+)%.svg$")
    if name then names[#names + 1] = name end
  end
  p:close()
  table.sort(names)
  return names
end

local svg_dir = here .. "svg"
local golden_dir = here .. "golden"
local out_dir = here .. "out"
os.execute('mkdir -p "' .. out_dir .. '"')

local failures, total = 0, 0
for _, name in ipairs(list_svgs(svg_dir)) do
  total = total + 1
  local doc = zv.load(read_file(svg_dir .. "/" .. name .. ".svg"), { tolerance = 0.1 })
  local buf = doc:render()
  local rgba = raster.to_rgba8(buf, { 1, 1, 1 })

  -- RGBA -> RGB for the PPM
  local rgb = {}
  for i = 1, #rgba, 4 do rgb[#rgb + 1] = rgba:sub(i, i + 2) end
  local rgb_str = table.concat(rgb)
  write_ppm(out_dir .. "/" .. name .. ".ppm", buf.w, buf.h, rgb_str)

  local gw, gh, golden = read_ppm(read_file(golden_dir .. "/" .. name .. ".ppm"))
  local ok, detail
  if gw ~= buf.w or gh ~= buf.h then
    ok = false
    detail = string.format("size %dx%d, golden %dx%d", buf.w, buf.h, gw, gh)
  else
    local bad, sum = 0, 0
    local n = buf.w * buf.h
    for i = 1, #golden, 3 do
      local worst = 0
      for c = 0, 2 do
        local d = math.abs(rgb_str:byte(i + c) - golden:byte(i + c))
        if d > worst then worst = d end
        sum = sum + d
      end
      if worst > CHANNEL_TOL then bad = bad + 1 end
    end
    local frac = bad / n
    ok = frac <= BAD_FRACTION
    detail = string.format("%.3f%% px over tol, mean channel err %.2f",
      frac * 100, sum / (n * 3))
  end

  if not ok then failures = failures + 1 end
  print(string.format("%-4s %-20s %s", ok and "PASS" or "FAIL", name, detail))
end

print(string.format("%d/%d passed", total - failures, total))
os.exit(failures == 0 and 0 or 1)
