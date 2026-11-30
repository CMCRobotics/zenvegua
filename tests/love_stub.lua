-- Runs demo/love/main.lua headlessly against a stub LÖVE API, exercising the load,
-- update and draw path and the backend's upload logic. Checks both LÖVE 11 (newImage)
-- and LÖVE 12 (newTexture) texture constructors.
-- Usage (from the repository root): lua5.1 tests/love_stub.lua
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
local root = here .. "../"
local demo = root .. "demo/love/"
package.path = root .. "?.lua;" .. root .. "?/init.lua;" .. package.path

local function run(api_name)
  local uploads, draws = 0, 0
  local function make_texture(d)
    uploads = uploads + 1
    return { data = d }
  end
  love = {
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
    },
  }
  love.graphics[api_name] = make_texture

  dofile(demo .. "main.lua")
  love.load()
  for _ = 1, 30 do love.update(1 / 30) end
  love.draw()
  assert(uploads == 30, api_name .. ": expected 30 uploads, got " .. uploads)
  assert(draws == 1, api_name .. ": expected 1 draw, got " .. draws)
  print(string.format("love stub (%s): ok, %d uploads, %d draw", api_name, uploads, draws))
end

run("newImage")   -- LÖVE 11 path
run("newTexture") -- LÖVE 12 path
