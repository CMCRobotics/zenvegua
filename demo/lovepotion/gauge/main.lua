-- LÖVE Potion (3DS) gauge demo: rotating needle and pulsing gradient on the bottom screen.
-- Draws through zenvegua's mesh backend, so shapes are triangles on the GPU rather than
-- pixels rasterized on the CPU. The zenvegua folder sits next to this file (symlink).
local zv = require("zenvegua")
local meshbk = require("zenvegua.backend.lovepotion-mesh")
local matrix = require("zenvegua.matrix")

-- Bottom screen size on the 3DS.
local SCREEN_W, SCREEN_H = 320, 240

local doc, view, font
local state = { t = 0, angle = 0, pulse = 0.5 }
local ox, oy = 0, 0

-- Diagnostics, written to the save folder so they can be read over FTP.
local diag = { lines = {}, frames = 0, prepTime = 0, drawTime = 0 }
local function dlog(s) diag.lines[#diag.lines + 1] = s end
local function dflush()
  love.filesystem.write("diag.txt", table.concat(diag.lines, "\n") .. "\n")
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

  -- The document is drawn at its own pixel size (240 px); centre it on the bottom screen.
  ox = (SCREEN_W - doc.width) / 2
  oy = (SCREEN_H - doc.height) / 2

  local text_node = doc.ids["value_text"]
  local font_size = 12
  if text_node and text_node.attrs["font-size"] then
    font_size = tonumber(text_node.attrs["font-size"]) or 12
  end
  -- The viewBox is 200 units wide and the document is doc.width pixels.
  font = love.graphics.newFont(math.floor(font_size * doc.width / doc.vbw))

  view = meshbk.new(doc, { bg = { 1, 1, 1 } })
  dlog("doc width=" .. tostring(doc.width) .. " vbw=" .. tostring(doc.vbw))
  dflush()
end

function love.update(dt)
  state.t = state.t + dt
  state.angle = -120 + 240 * (0.5 + 0.5 * math.sin(state.t * 0.9))
  state.pulse = 0.4 + 0.2 * math.sin(state.t * 2.2)

  doc:update(state)
  local t0 = love.timer.getTime()
  view:prepare()
  diag.prepTime = diag.prepTime + (love.timer.getTime() - t0)
  diag.frames = diag.frames + 1
  if diag.frames % 60 == 0 then
    dlog(string.format("frames=%d prepare avg=%.1f ms", diag.frames, diag.prepTime / diag.frames * 1000))
    dflush()
  end
end

-- LÖVE Potion calls love.draw once per screen: "left", "right" (top, 3D eyes), "bottom".
function love.draw(screen)
  if screen ~= "bottom" then return end

  love.graphics.push()
  love.graphics.translate(ox, oy)
  view:draw()
  love.graphics.pop()

  -- Native text, as in the LÖVE demo.
  local text_node = doc.ids["value_text"]
  if text_node and text_node.text then
    local pct = math.floor((state.angle + 120) / 240 * 100)
    local text = pct .. "%"

    local svg_x = tonumber(text_node.attrs.x) or 100
    local svg_y = tonumber(text_node.attrs.y) or 130
    local x, y = matrix.apply(doc.root_matrix, svg_x, svg_y)
    x = x + ox - font:getWidth(text) / 2
    y = y + oy - font:getBaseline()

    love.graphics.setColor(0.2, 0.2, 0.2)
    love.graphics.setFont(font)
    love.graphics.print(text, x, y)
    love.graphics.setColor(1, 1, 1)
  end
end
