-- zenvegua demo plugin for KOReader.
-- Adds "zenvegua: gauge demo" to the main menu (More tools). It animates an SVG gauge
-- rendered by zenvegua and dithered to 16 gray levels with partial region refresh.
-- Text is rendered using KOReader's native text capabilities.
-- Long press to close.
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local GestureRange = require("ui/gesturerange")
local Geom = require("ui/geometry")
local Device = require("device")
local Font = require("ui/font")

-- Make the bundled zenvegua/ folder requirable from this plugin's directory.
local plugin_dir = debug.getinfo(1, "S").source:match("^@(.*/)") or "./"
package.path = plugin_dir .. "?.lua;" .. plugin_dir .. "?/init.lua;" .. package.path
local zv = require("zenvegua")
local ko = require("zenvegua.backend.koreader")

local FRAMES = 60
local FRAME_DELAY = 0.5 -- seconds

local Demo = InputContainer:extend{ name = "zenvegua_demo" }

function Demo:init()
  local screen = Device.screen:getSize()
  self.dimen = Geom:new{ x = 0, y = 0, w = screen.w, h = screen.h }
  self.ges_events = {
    HoldClose = { GestureRange:new{ ges = "hold", range = self.dimen } },
  }

  local f = assert(io.open(plugin_dir .. "gauge.svg", "rb"))
  local src = f:read("*a")
  f:close()

  self.doc = zv.load(src, { tolerance = 0.25 })
  self.doc:bind("needle", "transform", function(s)
    return { rotate = { s.angle, 100, 100 } }
  end)
  self.state = { angle = -120 }
  self.font = Font:getFace("infont", 16)  -- Create font for text rendering (size 16)
  self.frame = 0
  self.prev_region = nil

  local buf, changed = self.doc:render()
  self.view = ko.new(self.doc, { mode = "ui" })
  self.view:update(buf, changed)

  -- Centre the gauge on screen.
  self.zen_w, self.zen_h = self.doc.width, self.doc.height
  self.ox = math.floor((screen.w - self.zen_w) / 2)
  self.oy = math.floor((screen.h - self.zen_h) / 2)
end

function Demo:paintTo(bb, x, y)
  local BB = self.view.BB
  bb:paintRect(x, y, self.dimen.w, self.dimen.h, BB.COLOR_WHITE)
  bb:blitFrom(self.view.bb, x + self.ox, y + self.oy, 0, 0, self.zen_w, self.zen_h)

  -- Render text using KOReader's native text capabilities
  local text_node = self.doc.ids["value_text"]
  if text_node then
    -- Calculate percentage from needle angle
    local pct = math.floor((self.state.angle + 120) / 240 * 100)
    local text = pct .. "%"

    -- Position: from SVG (200x200 viewBox) scaled to rendered gauge size
    local text_x = tonumber(text_node.attrs.x) or 100
    local text_y = tonumber(text_node.attrs.y) or 130

    -- Scale SVG coordinates to rendered gauge size
    local scale_x = self.zen_w / 200
    local scale_y = self.zen_h / 200

    -- Convert to screen coordinates (add offsets and center horizontally)
    local width = self.font:getWidth(text)
    local px = x + self.ox + (text_x * scale_x) - width / 2
    local py = y + self.oy + (text_y * scale_y)

    -- Render text to BlitBuffer
    bb:renderUtf8Text(px, py, self.font, text, BB.COLOR_BLACK)
  end
end

-- One animation step: update bindings, re-render only if something changed,
-- dither only the changed region, and ask KOReader to refresh just that region.
function Demo:tick()
  if self.closed then return end
  self.frame = self.frame + 1
  self.state.angle = -120 + 240 * ((self.frame % 20) / 19)
  self.doc:update(self.state)

  local buf, changed = self.doc:render()
  if changed then
    local r = self.view:update(buf, changed)
    -- Union with previous region to erase old dial position
    local region = r
    if self.prev_region then
      local x1 = math.min(r.x, self.prev_region.x)
      local y1 = math.min(r.y, self.prev_region.y)
      local x2 = math.max(r.x + r.w, self.prev_region.x + self.prev_region.w)
      local y2 = math.max(r.y + r.h, self.prev_region.y + self.prev_region.h)
      region = { x = x1, y = y1, w = x2 - x1, h = y2 - y1 }
    end
    -- Expand region to include text area (for percentage display)
    region.h = math.max(region.h, 150)
    self.prev_region = region
    UIManager:setDirty(self, self.view.mode, Geom:new{
      x = self.dimen.x + self.ox + region.x,
      y = self.dimen.y + self.oy + region.y,
      w = region.w,
      h = region.h,
    })
  end

  if self.frame < FRAMES then
    UIManager:scheduleIn(FRAME_DELAY, function() self:tick() end)
  end
end

function Demo:onShow()
  self:tick()
end

function Demo:onHoldClose()
  self.closed = true
  UIManager:close(self)
  return true
end

local Zen = WidgetContainer:extend{ name = "zenvegua" }

function Zen:init()
  self.ui.menu:registerToMainMenu(self)
end

function Zen:addToMainMenu(menu_items)
  menu_items.zenvegua_demo = {
    text = "zenvegua: gauge demo",
    sorting_hint = "more_tools",
    callback = function()
      UIManager:show(Demo:new{})
    end,
  }
end

return Zen
