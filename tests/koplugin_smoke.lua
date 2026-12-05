-- Headless smoke test for demo/koreader/zenvegua.koplugin/main.lua.
-- KOReader modules are stubbed, so this checks the plugin's control flow (menu entry,
-- open, animation ticks, paint, tap-to-close) but not KOReader's real behaviour.
-- Run after tests/build_koplugin.sh:  lua5.1 tests/koplugin_smoke.lua
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
local plugin = here .. "../demo/koreader/zenvegua.koplugin/"
package.path = here .. "../?.lua;" .. here .. "../?/init.lua;" .. here .. "?.lua;" .. package.path

require("mock_koreader").install()

-- Base widget class with KOReader-style :extend / :new / init.
local function base()
  local W = {}
  function W:extend(proto)
    proto = proto or {}
    proto.__index = proto
    setmetatable(proto, { __index = self })
    return proto
  end
  function W:new(o)
    o = o or {}
    setmetatable(o, { __index = self })
    if o.init then o:init() end
    return o
  end
  return W
end
package.preload["ui/widget/container/widgetcontainer"] = base
package.preload["ui/widget/container/inputcontainer"] = base
package.preload["ui/gesturerange"] = function()
  return { new = function(_, o) return o end }
end
package.preload["device"] = function()
  return { screen = { getSize = function() return { w = 758, h = 1024 } end } }
end

-- Override UIManager to record what the plugin asks for and add scheduleIn
local log = { shown = {}, dirty = {}, scheduled = {}, closed = {} }
local orig_uimanager = package.preload["ui/uimanager"]
package.preload["ui/uimanager"] = function()
  local UIManager = orig_uimanager()
  UIManager.show = function(_, w) log.shown[#log.shown + 1] = w end
  UIManager.close = function(_, w) log.closed[#log.closed + 1] = w end
  UIManager.setDirty = function(_, w, mode, region)
    log.dirty[#log.dirty + 1] = { w = w, mode = mode, region = region }
  end
  UIManager.scheduleIn = function(_, _delay, fn) log.scheduled[#log.scheduled + 1] = fn end
  return UIManager
end

-- Add COLOR_WHITE and COLOR_BLACK to BlitBuffer
local orig_bb = package.preload["ffi/blitbuffer"]
package.preload["ffi/blitbuffer"] = function()
  local BB = orig_bb()
  BB.COLOR_WHITE = BB.Color8(255)
  BB.COLOR_BLACK = BB.Color8(0)
  return BB
end

-- Font and RenderText stubs for text rendering
package.preload["ui/font"] = function()
  return { getFace = function(_, _fam, _size) return { size = 16 } end }
end

package.preload["ui/rendertext"] = function()
  return {
    renderUtf8Text = function() end,
    getTextWidth = function() return 20 end,
  }
end

local Zen = dofile(plugin .. "main.lua")
local checks = 0
local function check(cond, msg)
  checks = checks + 1
  if not cond then error("check failed: " .. msg, 2) end
end

-- 1. Menu entry registers and opens the demo.
local menu_items = {}
local zen = Zen:new({ ui = { menu = { registerToMainMenu = function(_, w) check(w ~= nil, "registered a widget") end } } })
zen:addToMainMenu(menu_items)
check(menu_items.zenvegua_demo ~= nil, "menu entry added")
menu_items.zenvegua_demo.callback()
check(#log.shown == 1, "demo shown")
local demo = log.shown[1]

-- 2. Opening schedules nothing until onShow, then the first tick runs.
demo:onShow()
check(#log.scheduled == 1, "first frame schedules the next")

-- 3. Run the animation to the end; each frame should dirty only a region.
local frames = 0
while #log.scheduled > 0 and frames < 200 do
  local fn = table.remove(log.scheduled, 1)
  fn()
  frames = frames + 1
end
check(frames >= 59, "animation ran about 60 frames, got " .. frames)
check(#log.dirty > 0, "some frames refreshed the screen")
for _, d in ipairs(log.dirty) do
  check(d.mode == "ui", "refresh mode is ui")
  check(d.region.w < 758 and d.region.h < 1024, "refresh region is smaller than the screen")
end

-- 4. Paint onto a fake screen buffer without errors.
local BB = require("ffi/blitbuffer")
local screen_bb = BB.new(758, 1024, BB.TYPE_BB8)
screen_bb.blitFrom = function() end
screen_bb.paintRect = function() end
demo:paintTo(screen_bb, 0, 0)

-- 5. Hold gesture closes the widget and stops the animation.
demo:onHoldClose()
check(#log.closed == 1 and log.closed[1] == demo, "closed on hold")
demo:tick()
check(#log.scheduled == 0, "no more frames after close")

print(string.format("koplugin smoke: %d checks passed (%d frames, %d refreshes)", checks, frames, #log.dirty))
