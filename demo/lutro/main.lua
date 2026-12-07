-- Zenvegua Lutro Demo

package.path = package.path .. ";./?.lua;./?/init.lua"

local zv = require("zenvegua")
local lutrobk = require("zenvegua.backend.lutro")

local doc, view
local state = { t = 0, angle = 0, pulse = 0.5 }
local ox, oy, drawScale = 0, 0, 1
local MAX_PIXELS = 320 * 240

local function read_svg()
  local svg_paths = { "gauge.svg", "demo/lutro/gauge.svg" }
  for _, path in ipairs(svg_paths) do
    local svg_file = io.open(path, "rb")
    if svg_file then
      local svg_data = svg_file:read("*a")
      svg_file:close()
      return svg_data
    end
  end
  error("Could not find gauge.svg")
end

local function layout(screen_w, screen_h)
  local sw, sh = screen_w or 320, screen_h or 240
  local k = math.min(sw / doc.vbw, sh / doc.vbh)
  local dw = math.floor(doc.vbw * k)
  local dh = math.floor(doc.vbh * k)

  local res = math.min(1, math.sqrt(MAX_PIXELS / (dw * dh)))
  local render_w = math.floor(dw * res)
  local render_h = math.floor(dh * res)

  if doc.resize then
    doc:resize(render_w, render_h)
  end

  drawScale = dw / doc.width
  ox = (sw - dw) / 2
  oy = (sh - dh) / 2
end

function love.load()
  local svg_data = read_svg()
  doc = zv.load(svg_data, { tolerance = 0.2 })

  doc:bind("needle", "transform", function(s)
    return { rotate = { s.angle, 100, 100 } }
  end)
  doc:bind("glow_mid", "offset", function(s)
    return s.pulse
  end)

  layout(320, 240)
  view = lutrobk.new(doc, { bg = { 1, 1, 1 } })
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
  -- Clear to white
  love.graphics.setColor(255, 255, 255, 255)
  love.graphics.rectangle("fill", 0, 0, 320, 240)

  -- Draw the SVG gauge
  if view then
    view:draw(ox, oy, drawScale)
  end
end
