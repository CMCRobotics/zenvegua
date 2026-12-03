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
local RenderText = require("ui/rendertext")
local Blitbuffer = require("ffi/blitbuffer")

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
  self.screen_w = screen.w
  self.screen_h = screen.h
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

  local buf, changed = self.doc:render()
  self.view = ko.new(self.doc, { mode = "ui" })
  self.view:update(buf, changed)

  -- Centre the gauge on screen, scaled to 70% of screen for better visibility from start
  local scale = math.min(0.7 * screen.w / self.doc.width, 0.75 * screen.h / self.doc.height)
  self.zen_w = math.floor(self.doc.width * scale)
  self.zen_h = math.floor(self.doc.height * scale)
  self.ox = math.floor((screen.w - self.zen_w) / 2)
  self.oy = math.floor((screen.h - self.zen_h) / 2)
end

function Demo:paintTo(bb, x, y)
  local BB = self.view.BB
  bb:paintRect(x, y, self.dimen.w, self.dimen.h, BB.COLOR_WHITE)
  bb:blitFrom(self.view.bb, x + self.ox, y + self.oy, 0, 0, self.zen_w, self.zen_h)

  -- Render text using KOReader's native text rendering
  local text_node = self.doc.ids["value_text"]
  if text_node then
    local pct = math.floor((self.state.angle + 120) / 240 * 100)
    local text = pct .. "%"

    local text_x = tonumber(text_node.attrs.x) or 100
    local text_y = tonumber(text_node.attrs.y) or 130

    -- Position relative to gauge (SVG coordinates, not scaled)
    local px = x + self.ox + text_x - 15
    local py = y + self.oy + text_y

    RenderText:renderUtf8Text(bb, px, py, self.font, text, true, false, Blitbuffer.COLOR_BLACK)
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
    self.view:update(buf, changed)
  end

  -- Always mark full gauge area + text as dirty (text updates every frame)
  UIManager:setDirty(self, self.view.mode, Geom:new{
    x = self.dimen.x + self.ox,
    y = self.dimen.y + self.oy,
    w = self.zen_w,
    h = self.zen_h + 100,  -- +100 for text below gauge
  })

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
