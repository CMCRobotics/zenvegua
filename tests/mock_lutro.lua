-- Minimal stand-ins for the Lutro modules used by zenvegua/backend/lutro.lua,
-- so the backend logic can be unit-tested outside RetroArch.
-- Call install() before requiring the backend.
local M = {}

-- Fake ImageData: stores pixel string
local function new_image_data(w, h, format, data)
  return {
    w = w,
    h = h,
    format = format,
    data = data,
    replacePixels = function(self, new_data)
      self.data = new_data.data
    end,
  }
end

-- Fake Image/Texture: holds the ImageData
local function new_texture(image_data)
  local texture = {
    w = image_data.w,
    h = image_data.h,
    imageData = image_data,
  }
  function texture:replacePixels(data)
    self.imageData:replacePixels(data)
  end
  return texture
end

-- Fake Canvas: off-screen rendering target
local function new_canvas(w, h)
  local canvas = {
    w = w,
    h = h,
    _pixels = {},
  }
  return canvas
end

function M.install()
  local current_canvas = nil

  _G.lutro = {
    image = {
      newImageData = new_image_data,
    },
    graphics = {
      newTexture = new_texture,
      newImage = new_texture,  -- fallback for older API
      newCanvas = new_canvas,
      setCanvas = function(canvas)
        current_canvas = canvas
      end,
      draw = function(image, x, y, r, sx, sy)
        -- Just record the draw call for inspection
        image._last_draw = { x = x, y = y, r = r, sx = sx, sy = sy }
      end,
      setColor = function() end,  -- No-op for color setting
      -- Records each rectangle; the backend draws every pixel block this way.
      rectangle = function(mode, x, y, w, h)
        local rects = _G.lutro.graphics.rects
        rects[#rects + 1] = { mode = mode, x = x, y = y, w = w, h = h }
      end,
      rects = {},
      clear = function() end,  -- No-op for clearing
    },
  }
end

return M
