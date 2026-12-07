-- Lutro backend: Direct screen rendering
-- Full 1x1 pixel quality with color caching optimization

local raster = require("zenvegua.raster")

local View = {}
View.__index = View

local M = {}

function M.new(doc, opts)
  opts = opts or {}
  return setmetatable({
    doc = doc,
    bg = opts.bg,
    buffer = nil,
  }, View)
end

function View:update(buf)
  -- Just store the buffer - we'll draw it in love.draw()
  self.buffer = buf
  return buf
end

function View:draw(x, y, scale)
  if not self.buffer then return end

  local g = lutro.graphics
  local buf = self.buffer
  local w, h = buf.w, buf.h
  local data = buf.data
  local last_r, last_g, last_b, last_a = -1, -1, -1, -1

  -- Draw 1x1 pixel blocks (full quality)
  for by = 0, h - 1 do
    for bx = 0, w - 1 do
      -- Sample top-left pixel of block
      local idx = (by * w + bx) * 4 + 1
      if idx < #data then
        local r = math.min(1, math.max(0, data[idx] or 0))
        local gb = math.min(1, math.max(0, data[idx + 1] or 0))
        local b = math.min(1, math.max(0, data[idx + 2] or 0))
        local a = math.min(1, math.max(0, data[idx + 3] or 1))

        if a > 0.01 then
          -- Convert to 0-255 range
          local r255 = math.floor(r * 255)
          local g255 = math.floor(gb * 255)
          local b255 = math.floor(b * 255)
          local a255 = math.floor(a * 255)

          if r255 ~= last_r or g255 ~= last_g or b255 ~= last_b or a255 ~= last_a then
            g.setColor(r255, g255, b255, a255)
            last_r, last_g, last_b, last_a = r255, g255, b255, a255
          end

          -- Draw 1x1 pixel at scaled position
          local draw_x = x + bx * scale
          local draw_y = y + by * scale
          local draw_w = 1 * scale
          local draw_h = 1 * scale
          g.rectangle("fill", draw_x, draw_y, draw_w, draw_h)
        end
      end
    end
  end
end

return M
