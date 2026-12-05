-- Runs demo/love/gauge/main.lua headlessly against a stub LÖVE API, exercising the load,
-- update and draw path and the backend's upload logic. Checks both LÖVE 11 (newImage)
-- and LÖVE 12 (newTexture) texture constructors. Tests both landscape and portrait layouts.
-- Usage (from the repository root): lua5.1 tests/love_stub.lua
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
local root = here .. "../"
local demo = root .. "demo/love/gauge/"
package.path = root .. "?.lua;" .. root .. "?/init.lua;" .. package.path

local function run(api_name, test_name, width, height, safe_width, safe_height)
  local uploads, draws = 0, 0
  local function make_texture(d)
    uploads = uploads + 1
    return { data = d }
  end
  _G.love = {
    filesystem = {
      read = function(p)
        local f = assert(io.open(demo .. p, "rb"))
        local s = f:read("*a")
        f:close()
        return s
      end,
    },
    image = {
      newImageData = function(w, h, fmt, data)
        assert(fmt == "rgba8", "format must be rgba8")
        assert(#data == w * h * 4, "byte count mismatch")
        return { w = w, h = h }
      end,
    },
    graphics = {
      setDefaultFilter = function() end,
      clear = function() end,
      draw = function() draws = draws + 1 end,
      getWidth = function() return width end,
      getHeight = function() return height end,
      getDPIScale = function() return 1 end,
      newFont = function() return { getWidth = function() return 10 end, getBaseline = function() return 0 end } end,
      setFont = function() end,
      setColor = function() end,
      print = function() end,
    },
    window = {
      getSafeArea = safe_width and function() return safe_width, safe_height end or nil,
    },
  }
  _G.love.graphics[api_name] = make_texture

  dofile(demo .. "main.lua")
  _G.love.load()
  for _ = 1, 30 do _G.love.update(1 / 30) end
  _G.love.draw()
  assert(uploads == 30, api_name .. " " .. test_name .. ": expected 30 uploads, got " .. uploads)
  assert(draws == 1, api_name .. " " .. test_name .. ": expected 1 draw, got " .. draws)
  print(string.format("love stub (%s, %s): ok, %d uploads, %d draw", api_name, test_name, uploads, draws))
end

run("newImage", "square", 480, 480, 480, 480)  -- LÖVE 11, square
run("newTexture", "square", 480, 480, 480, 480)  -- LÖVE 12, square
run("newImage", "portrait", 400, 850, 400, 850)  -- LÖVE 11, portrait safe area
run("newTexture", "portrait", 400, 850, 400, 850)  -- LÖVE 12, portrait safe area
