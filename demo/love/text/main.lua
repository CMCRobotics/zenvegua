-- LÖVE demo: dynamic text rendering with bindings. The zenvegua folder must sit
-- next to this file (copy or symlink it).
local zv = require("zenvegua")
local lovebk = require("zenvegua.backend.love")

local doc, view
local state = { t = 0, frame = 0, angle = 0 }

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  doc = zv.load(love.filesystem.read("text_demo.svg"), { tolerance = 0.2 })  -- file is in this directory

  -- Value label: shows a sine-based number with one decimal place
  doc:bind("value_label", "text", function(s)
    local val = math.floor((50 + 50 * math.sin(s.t * 1.5)) * 10) / 10
    return string.format("Value: %.1f", val)
  end)

  -- Frame counter: simple frame count
  doc:bind("counter", "text", function(s)
    return string.format("Frame: %d", s.frame)
  end)

  -- Status indicator: alternates between "Running" and "Active"
  doc:bind("status_text", "text", function(s)
    local status = (math.floor(s.t * 2) % 2 == 0) and "Running" or "Active"
    return "Status: " .. status
  end)

  -- Status dot color: pulses between green and yellow
  local status_dot = doc.ids["status_dot"]
  if status_dot then
    doc:bind("status_dot", "fill", function(s)
      local pulse = 0.5 + 0.5 * math.sin(s.t * 3)
      return { r = pulse, g = 1, b = 0.3, a = 1 }
    end)
  end

  view = lovebk.new(doc, { bg = { 0.94, 0.97, 1 } })
end

function love.update(dt)
  state.t = state.t + dt
  state.frame = state.frame + 1
  if state.frame > 999999 then state.frame = 0 end

  doc:update(state)
  local buf, changed = doc:render()
  if changed then view:update(buf) end
end

function love.draw()
  love.graphics.clear(0.94, 0.97, 1)
  view:draw(0, 0, 2)
end

function love.keypressed(key)
  if key == "escape" then
    love.event.quit()
  end
end
