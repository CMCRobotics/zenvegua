-- LÖVE demo: rotating gauge with native text rendering via LÖVE
-- Shows how backends can extend zenvegua's graphics with platform capabilities.
-- The zenvegua folder must sit next to this file (copy or symlink it).
local zv = require("zenvegua")
local lovebk = require("zenvegua.backend.love")
local matrix = require("zenvegua.matrix")

local doc, view
local state = { t = 0, angle = 0, pulse = 0.5 }
local font
local ox, oy, drawScale = 0, 0, 1
local MAX_PIXELS = 600 * 600

local function to_screen(x, y)
  x, y = matrix.apply(doc.root_matrix, x, y)
  return x * drawScale + ox, y * drawScale + oy
end

local function layout()
  local sw, sh
  local getSafeArea = love.window.getSafeArea
  if getSafeArea then
    sw, sh = getSafeArea()
    if not sw or sw == 0 then
      sw, sh = love.graphics.getWidth(), love.graphics.getHeight()
    end
  else
    sw, sh = love.graphics.getWidth(), love.graphics.getHeight()
  end

  -- Fit viewBox into safe area ("meet"): k = min(sw/vbw, sh/vbh)
  local k = math.min(sw / doc.vbw, sh / doc.vbh)
  local dw = math.floor(doc.vbw * k)
  local dh = math.floor(doc.vbh * k)

  -- Render resolution: limited by MAX_PIXELS and DPI scale
  local dpi = love.graphics.getDPIScale and love.graphics.getDPIScale() or 1
  local res = math.min(dpi, math.sqrt(MAX_PIXELS / (dw * dh)))
  local render_w = math.floor(dw * res)
  local render_h = math.floor(dh * res)

  if doc.resize then
    doc:resize(render_w, render_h)
  end

  drawScale = dw / doc.width
  ox = (sw - dw) / 2
  oy = (sh - dh) / 2

  -- Read font size from SVG text node, default 12
  local text_node = doc.ids["value_text"]
  local font_size = 12
  if text_node and text_node.attrs["font-size"] then
    font_size = tonumber(text_node.attrs["font-size"]) or 12
  end
  font = love.graphics.newFont(math.floor(font_size * k))
end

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

  layout()
  view = lovebk.new(doc, { bg = { 1, 1, 1 } })
end

function love.resize(w, h)
  layout()
  local buf, changed = doc:render()
  if changed then view:update(buf) end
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
  view:draw(ox, oy, drawScale)

  -- Render text using LÖVE's native text capabilities
  local text_node = doc.ids["value_text"]
  if text_node and text_node.text then
    -- Calculate percentage from needle angle
    local pct = math.floor((state.angle + 120) / 240 * 100)
    local text = pct .. "%"

    -- Position: transform SVG coordinates through root_matrix, then apply screen offset
    local svg_x = tonumber(text_node.attrs.x) or 100
    local svg_y = tonumber(text_node.attrs.y) or 130
    local x, y = to_screen(svg_x, svg_y)

    -- Center text horizontally (text-anchor="middle"), adjust y for top-of-line baseline
    x = x - font:getWidth(text) / 2
    y = y - font:getBaseline()

    love.graphics.setColor(0.2, 0.2, 0.2)  -- dark gray
    love.graphics.setFont(font)
    love.graphics.print(text, x, y)
    love.graphics.setColor(1, 1, 1)  -- reset
  end
end
