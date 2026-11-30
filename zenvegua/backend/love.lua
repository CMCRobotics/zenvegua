-- LÖVE 11 / LövePotion backend. Consumes the RGBA buffer produced by the core.
--
-- Uses love.image.newImageData(w, h, "rgba8", string) and love.graphics.newTexture
-- (LÖVE 12; love.graphics.newImage on LÖVE 11, which 12 renamed and still forwards),
-- plus replacePixels on the texture. LövePotion targets LÖVE 12 and embeds plain Lua 5.1.
--
--   local lovebk = require("zenvegua.backend.love")
--   local view = lovebk.new(doc, { bg = {1, 1, 1} })   -- bg optional, nil = transparent
--   local buf, changed = doc:render()
--   view:update(buf)
--   view:draw(0, 0, 1)
local raster = require("zenvegua.raster")

local View = {}
View.__index = View

local M = {}

function M.new(doc, opts)
  opts = opts or {}
  return setmetatable({
    doc = doc,
    bg = opts.bg,
    image = nil,
    imageData = nil,
  }, View)
end

-- Creates a texture from ImageData: love.graphics.newTexture on LÖVE 12,
-- love.graphics.newImage on LÖVE 11.
local function new_texture(data)
  local make = love.graphics.newTexture or love.graphics.newImage
  return make(data)
end

-- Uploads buf. The texture is reused through replacePixels when possible, otherwise
-- it is recreated.
function View:update(buf)
  local str = raster.to_rgba8(buf, self.bg)
  local data = love.image.newImageData(buf.w, buf.h, "rgba8", str)
  if self.image then
    local ok = pcall(self.image.replacePixels, self.image, data)
    if ok then
      self.imageData = data
      return self.image
    end
  end
  self.image = new_texture(data)
  self.imageData = data
  return self.image
end

function View:draw(x, y, scale)
  if not self.image then return end
  scale = scale or 1
  love.graphics.draw(self.image, x or 0, y or 0, 0, scale, scale)
end

return M
