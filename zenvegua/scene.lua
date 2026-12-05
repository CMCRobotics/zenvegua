-- Builds the retained scene from the XML tree: one node per element, with
-- properties merged from attributes and style="", indexed by id.
--
-- Each node keeps its original parsed data (read-only) plus an `overrides` table
-- filled in by set(). Rendering always derives geometry from the originals, so
-- repeated set() calls never accumulate error.
local util = require("zenvegua.util")
local matrix = require("zenvegua.matrix")

local M = {}

local function parse_style(str, props)
  for decl in str:gmatch("[^;]+") do
    local k, v = decl:match("^%s*([%w%-]+)%s*:%s*(.-)%s*$")
    if k then props[k] = v end
  end
end

local function wrap(x, doc, parent)
  local attrs = x.attrs
  local props = {}
  for k, v in pairs(attrs) do props[k] = v end
  if attrs.style then parse_style(attrs.style, props) end

  local node = {
    tag = x.tag,
    attrs = attrs,
    props = props,
    overrides = {},
    children = {},
    parent = parent,
    id = attrs.id,
    orig_transform = matrix.parse(attrs.transform),
    text = x.text,  -- preserve text content for text/tspan elements (read-only in core)
  }
  if node.id then doc.ids[node.id] = node end
  for _, c in ipairs(x.children) do
    node.children[#node.children + 1] = wrap(c, doc, node)
  end
  return node
end

-- Matrix mapping the viewBox onto the viewport (preserveAspectRatio).
function M.view_matrix(vb, W, H, par)
  if not vb then return matrix.identity() end
  local vx, vy, vw, vh = vb[1], vb[2], vb[3], vb[4]
  par = par or "xMidYMid meet"
  local none = par:find("none", 1, true) ~= nil
  local slice = par:find("slice", 1, true) ~= nil
  local ax = par:find("xMin", 1, true) and 0 or (par:find("xMax", 1, true) and 1 or 0.5)
  local ay = par:find("YMin", 1, true) and 0 or (par:find("YMax", 1, true) and 1 or 0.5)

  local sx, sy
  if none then
    sx, sy = W / vw, H / vh
  else
    local s = slice and math.max(W / vw, H / vh) or math.min(W / vw, H / vh)
    sx, sy = s, s
  end
  local tx = -vx * sx + ax * (W - vw * sx)
  local ty = -vy * sy + ay * (H - vh * sy)
  return { a = sx, b = 0, c = 0, d = sy, e = tx, f = ty }
end

function M.build(xroot, opts)
  opts = opts or {}
  local doc = {
    ids = {},
    tolerance = opts.tolerance or 0.25,
    bindings = {},
    dirty = true,
    buffer = nil,
  }
  doc.root = wrap(xroot, doc, nil)

  local a = xroot.attrs
  local vb = nil
  if a.viewBox then
    local n = util.numbers(a.viewBox)
    if #n == 4 and n[3] > 0 and n[4] > 0 then vb = n end
  end

  -- Store viewBox and preserveAspectRatio for later resizing
  doc.vb = vb
  doc.par = a.preserveAspectRatio

  local W = opts.width or util.num(a.width)
  local H = opts.height or util.num(a.height)
  if vb then
    W = W or vb[3]
    H = H or vb[4]
    doc.vbw, doc.vbh = vb[3], vb[4]
  else
    W = W or 300
    H = H or 150
    doc.vbw, doc.vbh = W, H
  end
  doc.width = math.max(1, math.floor(W + 0.5))
  doc.height = math.max(1, math.floor(H + 0.5))
  doc.root_matrix = M.view_matrix(vb, W, H, a.preserveAspectRatio)
  return doc
end

return M
