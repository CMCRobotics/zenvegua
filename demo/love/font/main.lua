-- Font display demo: shows all rendered characters from the zenvegua font
local zv = require("zenvegua")
local lovebk = require("zenvegua.backend.love")

local doc, view

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  doc = zv.load(love.filesystem.read("font_demo.svg"), { tolerance = 0.2 })
  view = lovebk.new(doc, { bg = { 0.96, 0.96, 0.96 } })
end

function love.update(dt)
  local buf, changed = doc:render()
  if changed then view:update(buf) end
end

function love.draw()
  love.graphics.clear(0.96, 0.96, 0.96)
  view:draw(0, 0, 1)
end

function love.keypressed(key)
  if key == "escape" then
    love.event.quit()
  end
end
