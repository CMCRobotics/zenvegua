-- LÖVE Potion (3DS) backend that draws shapes as meshes instead of rasterizing pixels
-- on the CPU. Each frame the scene is walked once (render.lua, with a sink in place of
-- the pixel buffer). Each polygon is triangulated and the triangles are cached by
-- geometry, so static shapes are triangulated only once.
--
-- Solid fills get one mesh that is reused while the colour is unchanged. Gradient fills
-- are rebuilt each frame with the colours sampled at their vertices, because LÖVE
-- Potion's Mesh has no setVertex (only getVertex).
--
--   local meshbk = require("zenvegua.backend.lovepotion-mesh")
--   local view = meshbk.new(doc, { bg = {1, 1, 1} })   -- bg optional, nil = no clear
--   view:prepare()    -- after doc:update(state); walks the scene
--   view:draw()       -- inside love.draw; draws in document pixel coordinates
--
-- Limits: fill-rule evenodd (holes) is not supported; each sub-path is drawn as a
-- separate filled polygon. Group opacity is ignored. Overlapping translucent pieces of
-- a stroke are drawn separately, so overlaps look darker.
local render = require("zenvegua.render")

local M = {}
local View = {}
View.__index = View

function M.new(doc, opts)
  opts = opts or {}
  return setmetatable({
    doc = doc,
    bg = opts.bg,
    tris = {},      -- geometry key -> triangle list (flat coordinate arrays)
    meshes = {},    -- entry key -> { mesh = Mesh }
    order = {},     -- meshes to draw this frame, back to front
  }, View)
end

-- Stable key for a flat polygon, rounded so float noise does not change it.
local function geometry_key(flat)
  local parts = {}
  for i = 1, #flat do parts[i] = string.format("%.2f", flat[i]) end
  return table.concat(parts, ",")
end

local function color_key(p)
  return string.format("%.3f,%.3f,%.3f,%.3f", p.r, p.g, p.b, p.a)
end

-- Drops consecutive duplicate points, including a closing point equal to the first.
-- Flattened arcs end on their start point, which love.math.triangulate rejects.
local function clean_polygon(flat)
  local out = {}
  for i = 1, #flat, 2 do
    local x, y = flat[i], flat[i + 1]
    local m = #out
    if not (m >= 2 and math.abs(out[m - 1] - x) < 1e-9 and math.abs(out[m] - y) < 1e-9) then
      out[#out + 1] = x
      out[#out + 1] = y
    end
  end
  local m = #out
  if m >= 4 and math.abs(out[1] - out[m - 1]) < 1e-9 and math.abs(out[2] - out[m]) < 1e-9 then
    out[m - 1], out[m] = nil, nil
  end
  return out
end

-- Number of rings used to sample gradients (the last ring is the outline). A radial
-- gradient is only evaluated at vertices, so a middle ring lets a stop in the middle
-- of the gradient show up; more rings cost more triangles every frame.
local GRADIENT_RINGS = 2

-- Triangles for a shape that is star-shaped around its vertex average (circles,
-- ellipses, rectangles): concentric rings of vertices, scaled from that centre, so
-- the gradient is sampled between the centre and the outline. Returns nil otherwise.
local function centre_fan(flat, rings)
  local n = math.floor(#flat / 2)
  if n < 3 then return nil end
  local cx, cy = 0, 0
  for i = 1, #flat, 2 do cx, cy = cx + flat[i], cy + flat[i + 1] end
  cx, cy = cx / n, cy / n
  local sign = nil
  for k = 0, n - 1 do
    local j = (k + 1) % n
    local ax, ay = flat[2 * k + 1] - cx, flat[2 * k + 2] - cy
    local bx, by = flat[2 * j + 1] - cx, flat[2 * j + 2] - cy
    local cross = ax * by - ay * bx
    if math.abs(cross) < 1e-12 then return nil end
    local sg = cross > 0 and 1 or -1
    if sign == nil then sign = sg elseif sg ~= sign then return nil end
  end

  -- Vertex k of ring r (r = rings is the outline itself).
  local function point(r, k)
    if r == rings then return flat[2 * k + 1], flat[2 * k + 2] end
    local f = r / rings
    return cx + (flat[2 * k + 1] - cx) * f, cy + (flat[2 * k + 2] - cy) * f
  end

  local tris = {}
  for k = 0, n - 1 do
    local j = (k + 1) % n
    local x1, y1 = point(1, k)
    local x2, y2 = point(1, j)
    tris[#tris + 1] = { cx, cy, x1, y1, x2, y2 }
  end
  for r = 1, rings - 1 do
    for k = 0, n - 1 do
      local j = (k + 1) % n
      local ax, ay = point(r, k)
      local bx, by = point(r, j)
      local cx2, cy2 = point(r + 1, k)
      local dx, dy = point(r + 1, j)
      tris[#tris + 1] = { ax, ay, cx2, cy2, dx, dy }
      tris[#tris + 1] = { ax, ay, dx, dy, bx, by }
    end
  end
  return tris
end

-- Triangles for a flat polygon, cached by geometry. Gradients use the centre fan when the
-- shape allows it; solid fills use ear triangulation. Returns a triangle list or nil.
function View:triangles(gkey, flat, want_fan)
  local key = want_fan and (gkey .. "|fan" .. GRADIENT_RINGS) or gkey
  local tris = self.tris_next[key] or self.tris[key]
  if tris then
    self.tris_next[key] = tris
    return tris
  end
  local res = want_fan and centre_fan(flat, GRADIENT_RINGS)
  if not res then
    local ok, tri = pcall(love.math.triangulate, clean_polygon(flat))
    if not ok or not tri then return nil end
    res = tri
  end
  self.tris_next[key] = res
  return res
end

-- Builds the vertex list for a triangle set, coloured with the paint.
local function build_verts(tris, paint)
  local verts = {}
  local solid = type(paint) == "table"
  for _, tri in ipairs(tris) do
    for k = 1, 6, 2 do
      local x, y = tri[k], tri[k + 1]
      local r, g, b, a
      if solid then
        r, g, b, a = paint.r, paint.g, paint.b, paint.a
      else
        r, g, b, a = paint(x, y)
      end
      verts[#verts + 1] = { x, y, 0, 0, r, g, b, a }
    end
  end
  return verts
end

local function release(entry)
  if entry and entry.mesh and entry.mesh.release then
    pcall(entry.mesh.release, entry.mesh)
  end
end

-- Returns the mesh entry for one polygon and paint, building it when needed.
function View:entry(flat, paint)
  local gkey = geometry_key(flat)
  local solid = type(paint) == "table"
  local key = gkey .. (solid and ("|" .. color_key(paint)) or "|fn")

  -- Already built this frame (the same polygon was emitted twice).
  local entry = self.meshes_next[key]
  if entry then return entry end

  -- Solid colour unchanged since last frame: reuse the mesh.
  if solid and self.meshes[key] then
    entry = self.meshes[key]
    self.meshes_next[key] = entry
    return entry
  end

  local tris = self:triangles(gkey, flat, not solid)
  if not tris then return nil end
  local verts = build_verts(tris, paint)
  local ok, mesh = pcall(love.graphics.newMesh, verts, "triangles", "static")
  if not ok then return nil end

  -- A gradient mesh is replaced every frame: free the previous one now.
  if not solid then release(self.meshes[key]) end
  entry = { mesh = mesh }
  self.meshes_next[key] = entry
  return entry
end

-- Walks the scene and collects this frame's meshes. Call after doc:update(state).
function View:prepare()
  self.tris_next = {}
  self.meshes_next = {}
  self.order = {}
  local buf = {
    sink = function(polys, evenodd, paint)
      for _, flat in ipairs(polys) do
        if #flat >= 6 then
          local entry = self:entry(flat, paint)
          if entry then self.order[#self.order + 1] = entry.mesh end
        end
      end
    end,
  }
  render.draw_root(self.doc, buf)

  -- Free meshes that were not used this frame.
  for key, entry in pairs(self.meshes) do
    if not self.meshes_next[key] then release(entry) end
  end
  self.meshes, self.tris = self.meshes_next, self.tris_next
  self.tris_next, self.meshes_next = nil, nil
end

-- Draws the prepared meshes at the current transform (document pixel coordinates).
function View:draw()
  if self.bg then
    love.graphics.setColor(self.bg[1], self.bg[2], self.bg[3], 1)
    love.graphics.rectangle("fill", 0, 0, self.doc.width, self.doc.height)
  end
  love.graphics.setColor(1, 1, 1, 1)
  for _, mesh in ipairs(self.order) do
    love.graphics.draw(mesh, 0, 0)
  end
end

return M
