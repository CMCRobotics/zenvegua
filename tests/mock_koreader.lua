-- Minimal stand-ins for the KOReader modules used by zenvegua/backend/koreader.lua,
-- so the dithering and region logic can be unit-tested outside KOReader.
-- Call install() before requiring the backend.
local M = {}

-- Fake BlitBuffer: records every setPixel so tests can inspect what was written.
local function new_bb(w, h, _type)
  local bb = { w = w, h = h, pixels = {}, writes = 0 }
  function bb:setPixel(x, y, color)
    self.pixels[y * self.w + x] = color.v
    self.writes = self.writes + 1
  end
  function bb:blitFrom() end
  return bb
end

function M.install()
  package.preload["ffi/blitbuffer"] = function()
    return {
      TYPE_BB8 = 1,
      new = new_bb,
      Color8 = function(v) return { v = v } end,
    }
  end
  package.preload["ui/geometry"] = function()
    local Geom = {}
    function Geom:new(o) return setmetatable(o or {}, { __index = Geom }) end
    return Geom
  end
  package.preload["ui/uimanager"] = function()
    return { dirty = {}, setDirty = function(self, widget, mode, region)
      self.dirty[#self.dirty + 1] = { widget = widget, mode = mode, region = region }
    end }
  end
  package.preload["ui/widget/widget"] = function()
    local Widget = {}
    function Widget:extend(proto)
      proto = proto or {}
      proto.__index = proto
      setmetatable(proto, { __index = self })
      return proto
    end
    return Widget
  end
end

return M
