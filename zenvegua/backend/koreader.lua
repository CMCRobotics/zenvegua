-- KOReader backend. Converts the RGBA buffer to 16 gray levels with ordered (Bayer)
-- dithering and writes them into a BlitBuffer (TYPE_BB8, values 0x00..0xFF in steps
-- of 0x11). Only the changed region is re-dithered and the caller refreshes just that
-- region with UIManager:setDirty.
--
-- KOReader modules (ffi/blitbuffer, ui/*) are required lazily, so this file loads
-- anywhere and the pure dithering functions can be tested off-device.
-- Unverified on hardware: Color8 narrowing for a 4bpp screen, and the Kindle screen
-- buffer type. This backend allocates its own BB8 buffer and blits it.
local raster = require("zenvegua.raster")

local M = {}

-- 4x4 Bayer matrix, values 0..15.
local BAYER = {
  { 0, 8, 2, 10 },
  { 12, 4, 14, 6 },
  { 3, 11, 1, 9 },
  { 15, 7, 13, 5 },
}

-- Gray level 0..15 for a gray value in 0..1 at pixel (x, y), zero-based.
function M.dither_level(gray, x, y)
  local v = gray * 15
  local base = math.floor(v)
  local frac = v - base
  local thr = (BAYER[y % 4 + 1][x % 4 + 1] + 0.5) / 16
  if frac > thr and base < 15 then base = base + 1 end
  return base
end

-- Luma of pixel (x, y) composited over white, in 0..1.
function M.gray_at(buf, x, y)
  local i = (y * buf.w + x) * 4 + 1
  local d = buf.data
  local ia = 1 - d[i + 3]
  local r, g, b = d[i] + ia, d[i + 1] + ia, d[i + 2] + ia
  local v = 0.299 * r + 0.587 * g + 0.114 * b
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local KO = {}
KO.__index = KO

-- Creates the backend state. Requires KOReader's BlitBuffer at this point.
function M.new(doc, opts)
  opts = opts or {}
  local BB = require("ffi/blitbuffer")
  local self = setmetatable({
    BB = BB,
    w = doc.width,
    h = doc.height,
    mode = opts.mode or "ui",
  }, KO)
  self.bb = BB.new(self.w, self.h, BB.TYPE_BB8)
  return self
end

-- Dithers buf into the BlitBuffer. changed = {x,y,w,h} from doc:render(); nil means
-- the full image. Returns the region that was written.
function KO:update(buf, changed)
  local r = changed or { x = 0, y = 0, w = self.w, h = self.h }
  local bb, BB = self.bb, self.BB
  for y = r.y, r.y + r.h - 1 do
    for x = r.x, r.x + r.w - 1 do
      local level = M.dither_level(M.gray_at(buf, x, y), x, y)
      bb:setPixel(x, y, BB.Color8(level * 17))
    end
  end
  return { x = r.x, y = r.y, w = r.w, h = r.h }
end

-- Builds the widget that paints the BlitBuffer. Requires KOReader's widget
-- framework (ui/widget/widget, ui/uimanager, ui/geometry).
function KO:widget()
  local Widget = require("ui/widget/widget")
  local Geom = require("ui/geometry")
  local zen = self
  local ZenWidget = Widget:extend{}
  function ZenWidget:getSize()
    return Geom:new{ w = zen.w, h = zen.h }
  end
  function ZenWidget:paintTo(bb, x, y)
    bb:blitFrom(zen.bb, x, y, 0, 0, zen.w, zen.h)
  end
  return ZenWidget
end

-- Asks KOReader to repaint only the changed region. widget is the window-level
-- widget (for example self.show_parent) that owns the paint.
function KO:refresh(window, region)
  local UIManager = require("ui/uimanager")
  local Geom = require("ui/geometry")
  UIManager:setDirty(window, self.mode, Geom:new{
    x = region.x, y = region.y, w = region.w, h = region.h,
  })
end

return M
