-- LÖVE demo: rotating gauge with native text rendering via LÖVE
-- Shows how backends can extend zenvegua's graphics with platform capabilities.
-- The zenvegua folder must sit next to this file (copy or symlink it).
local zv = require("zenvegua")
local lovebk = require("zenvegua.backend.love")

local doc, view
local state = { t = 0, angle = 0, pulse = 0.5 }
local font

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

  -- Create LÖVE font for text rendering
  font = love.graphics.newFont(12)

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

  -- Render text using LÖVE's native text capabilities
  -- Text node data is parsed by zenvegua but rendering is backend-specific
  local text_node = doc.ids["value_text"]
  if text_node and text_node.text then
    -- Calculate percentage from needle angle
    local pct = math.floor((state.angle + 120) / 240 * 100)
    local text = pct .. "%"

    -- Position: scale from SVG to screen (accounting for view:draw scale of 2)
    local x, y = tonumber(text_node.attrs.x) or 100, tonumber(text_node.attrs.y) or 130
    x, y = x * 2 - font:getWidth(text) / 2, y * 2  -- center text

    love.graphics.setColor(0.2, 0.2, 0.2)  -- dark gray
    love.graphics.setFont(font)
    love.graphics.print(text, x, y)
    love.graphics.setColor(1, 1, 1)  -- reset
  end
end
