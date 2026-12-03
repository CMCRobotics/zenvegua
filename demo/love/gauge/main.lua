-- LÖVE demo: a rotating gauge needle and a pulsing gradient stop, both driven by
-- bindings. The zenvegua folder must sit next to this file (copy or symlink it).
local zv = require("zenvegua")
local lovebk = require("zenvegua.backend.love")

local doc, view
local state = { t = 0, angle = 0, pulse = 0.5 }

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  doc = zv.load(love.filesystem.read("gauge.svg"), { tolerance = 0.2 })

  -- Needle: rotate about the gauge centre (100, 100), in the gauge's own coordinates.
  doc:bind("needle", "transform", function(s)
    return { rotate = { s.angle, 100, 100 } }
  end)
  -- Pulsing gradient: the middle stop moves in and out.
  doc:bind("glow_mid", "offset", function(s)
    return s.pulse
  end)
  -- Dynamic text: show the gauge value as a percentage
  doc:bind("gauge_value", "text", function(s)
    local pct = math.floor((s.angle + 120) / 240 * 100)
    return pct .. "%"
  end)

  view = lovebk.new(doc, { bg = { 1, 1, 1 } })
end

function love.update(dt)
  state.t = state.t + dt
  state.angle = -120 + 240 * (0.5 + 0.5 * math.sin(state.t * 0.9))
  state.pulse = 0.4 + 0.2 * math.sin(state.t * 2.2)

  doc:update(state)
  local buf, changed = doc:render()
  if changed then view:update(buf) end
end

function love.draw()
  love.graphics.clear(1, 1, 1)
  view:draw(0, 0, 2)
end
