-- zenvegua: a small pure-Lua SVG renderer (Lua 5.1 subset).
--
--   local zv = require("zenvegua")
--   local doc = zv.load(svg_string, { tolerance = 0.25 })
--   doc:bind("needle", "transform", function(s) return { rotate = { s.angle, 100, 100 } } end)
--   doc:update(state)
--   local buf, changed = doc:render()   -- buf.data holds premultiplied RGBA floats
--
-- The core never touches love.*, KOReader or io/os; see zenvegua/backend/.
local xml = require("zenvegua.xml")
local scene = require("zenvegua.scene")
local bindings = require("zenvegua.bindings")

local Doc = {}
Doc.__index = Doc
for k, v in pairs(bindings) do Doc[k] = v end

local zv = {}
zv.VERSION = "0.1.0"

function zv.load(src, opts)
  local root = xml.parse(src)
  if not root or root.tag ~= "svg" then
    error("zenvegua: document has no <svg> root element", 2)
  end
  return setmetatable(scene.build(root, opts or {}), Doc)
end

return zv
