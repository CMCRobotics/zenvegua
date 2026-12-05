-- Property binding API for animation: set / get / bind / update / render.
-- These functions are mixed into the document object returned by load().
local util = require("zenvegua.util")
local raster = require("zenvegua.raster")
local render = require("zenvegua.render")

local M = {}

local SETTABLE = {
  transform = true, fill = true, stroke = true, opacity = true,
  ["fill-opacity"] = true, ["stroke-opacity"] = true, ["stroke-width"] = true,
  ["stop-color"] = true, ["stop-opacity"] = true, offset = true,
}
local STOP_ONLY = { ["stop-color"] = true, ["stop-opacity"] = true, offset = true }

local function node_of(self, id)
  local node = self.ids[id]
  if not node then error("zenvegua: no element with id '" .. tostring(id) .. "'", 3) end
  return node
end

local function check_prop(node, id, prop)
  if not SETTABLE[prop] then
    error("zenvegua: property '" .. tostring(prop) .. "' is not settable", 3)
  end
  if STOP_ONLY[prop] and node.tag ~= "stop" then
    error("zenvegua: '" .. prop .. "' applies only to <stop> (id '" .. tostring(id) .. "')", 3)
  end
end

-- set(id, prop, value): value nil removes the override. A no-op if nothing changed.
function M.set(self, id, prop, value)
  local node = node_of(self, id)
  check_prop(node, id, prop)
  if util.deepeq(node.overrides[prop], value) then return end
  node.overrides[prop] = util.copy(value)
  self.dirty = true
end

-- get(id, prop): the override if set, otherwise the value from the markup.
function M.get(self, id, prop)
  local node = node_of(self, id)
  local o = node.overrides[prop]
  if o ~= nil then return util.copy(o) end
  if prop == "transform" then return node.attrs.transform end
  if prop == "text" then return node.text end  -- read-only; text rendering is backend-specific
  return node.props[prop]
end

-- bind(id, prop, fn): fn(state) is evaluated by update(state).
function M.bind(self, id, prop, fn)
  local node = node_of(self, id)
  check_prop(node, id, prop)
  self.bindings[#self.bindings + 1] = { id = id, prop = prop, fn = fn }
end

-- update(state): evaluates every binding and calls set() only for values that changed.
function M.update(self, state)
  for _, b in ipairs(self.bindings) do
    local v = b.fn(state)
    if not util.deepeq(v, b.last) then
      b.last = util.copy(v)
      M.set(self, b.id, b.prop, v)
    end
  end
end

-- render(): re-rasterizes only when dirty. Returns buffer and the changed region
-- {x=, y=, w=, h=} in pixels (nil when the image is unchanged), used for partial refresh.
function M.render(self)
  if not self.dirty and self.buffer then return self.buffer, nil end
  local buf = raster.newbuffer(self.width, self.height)
  render.draw_root(self, buf)
  local changed = raster.diff(self.buffer, buf)
  self.buffer = buf
  self.dirty = false
  return buf, changed
end

-- resize(w, h): recomputes the document size and root_matrix for a new render resolution.
-- Clamps to >= 1 px, marks the document dirty, and clears the buffer so the next render()
-- returns the full region. KOReader backend allocates its BlitBuffer from doc.width/height,
-- so its view must be recreated after a resize. The LÖVE backend already copes: replacePixels
-- fails inside pcall and a new texture is created.
-- Memory note: buffers are Lua tables of 4 floats per pixel, about 64 bytes per pixel.
function M.resize(self, w, h)
  local scene = require("zenvegua.scene")
  w = math.max(1, math.floor(w + 0.5))
  h = math.max(1, math.floor(h + 0.5))
  if w == self.width and h == self.height then return end
  self.width = w
  self.height = h
  self.root_matrix = scene.view_matrix(self.vb, w, h, self.par)
  self.buffer = nil
  self.dirty = true
end

return M
