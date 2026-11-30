-- SVG path data parser. Produces a list of ABSOLUTE commands:
--   {op="M", x, y}            {op="L", x, y}
--   {op="C", x1,y1, x2,y2, x,y}   {op="Q", x1,y1, x,y}
--   {op="A", rx, ry, phi, fa, fs, x, y}   {op="Z"}
-- Relative commands are resolved here, and S/T reflect the previous control point.
-- On malformed input parsing stops and the commands read so far are returned,
-- as the SVG error-handling rules require.
local util = require("zenvegua.util")

local M = {}

local ARGC = { M = 2, L = 2, H = 1, V = 1, C = 6, S = 4, Q = 4, T = 2, A = 7, Z = 0 }

function M.parse(d)
  local cmds = {}
  local i, cmd = 1, nil
  local cx, cy = 0, 0   -- current point
  local sx, sy = 0, 0   -- start of current subpath
  local kx, ky = 0, 0   -- last control point, for S and T
  local prev = nil      -- previous command letter, uppercased

  local function num()
    i = util.skip_sep(d, i)
    local v, ni = util.scan_number(d, i)
    if v then i = ni end
    return v
  end

  local function flag()
    i = util.skip_sep(d, i)
    local ch = d:sub(i, i)
    if ch == "0" or ch == "1" then
      i = i + 1
      return ch == "1" and 1 or 0
    end
    return nil
  end

  while true do
    i = util.skip_sep(d, i)
    if i > #d then break end
    local ch = d:sub(i, i)
    if ch:match("%a") then
      cmd = ch
      i = i + 1
    elseif not cmd then
      break
    end

    local up = cmd:upper()
    local rel = cmd ~= up
    if not ARGC[up] then break end

    if up == "Z" then
      cmds[#cmds + 1] = { op = "Z" }
      cx, cy = sx, sy
      cmd = nil
      prev = "Z"
    else
      local a, ok = {}, true
      for k = 1, ARGC[up] do
        if up == "A" and (k == 4 or k == 5) then
          a[k] = flag()
        else
          a[k] = num()
        end
        if a[k] == nil then
          ok = false
          break
        end
      end
      if not ok then break end

      local ox, oy = 0, 0
      if rel then ox, oy = cx, cy end
      local nx, ny = cx, cy

      if up == "M" then
        nx, ny = a[1] + ox, a[2] + oy
        cmds[#cmds + 1] = { op = "M", x = nx, y = ny }
        sx, sy = nx, ny
        cmd = rel and "l" or "L" -- further coordinate pairs are implicit lineto
      elseif up == "L" then
        nx, ny = a[1] + ox, a[2] + oy
        cmds[#cmds + 1] = { op = "L", x = nx, y = ny }
      elseif up == "H" then
        nx = a[1] + (rel and cx or 0)
        cmds[#cmds + 1] = { op = "L", x = nx, y = cy }
      elseif up == "V" then
        ny = a[1] + (rel and cy or 0)
        cmds[#cmds + 1] = { op = "L", x = cx, y = ny }
      elseif up == "C" or up == "S" then
        local c1x, c1y
        if up == "C" then
          c1x, c1y = a[1] + ox, a[2] + oy
        elseif prev == "C" or prev == "S" then
          c1x, c1y = 2 * cx - kx, 2 * cy - ky
        else
          c1x, c1y = cx, cy
        end
        local o = up == "C" and 3 or 1
        local c2x, c2y = a[o] + ox, a[o + 1] + oy
        nx, ny = a[o + 2] + ox, a[o + 3] + oy
        cmds[#cmds + 1] = { op = "C", x1 = c1x, y1 = c1y, x2 = c2x, y2 = c2y, x = nx, y = ny }
        kx, ky = c2x, c2y
      elseif up == "Q" or up == "T" then
        local c1x, c1y
        local o = up == "Q" and 3 or 1
        if up == "Q" then
          c1x, c1y = a[1] + ox, a[2] + oy
        elseif prev == "Q" or prev == "T" then
          c1x, c1y = 2 * cx - kx, 2 * cy - ky
        else
          c1x, c1y = cx, cy
        end
        nx, ny = a[o] + ox, a[o + 1] + oy
        cmds[#cmds + 1] = { op = "Q", x1 = c1x, y1 = c1y, x = nx, y = ny }
        kx, ky = c1x, c1y
      elseif up == "A" then
        nx, ny = a[6] + ox, a[7] + oy
        cmds[#cmds + 1] = {
          op = "A", rx = math.abs(a[1]), ry = math.abs(a[2]), phi = a[3],
          fa = a[4], fs = a[5], x = nx, y = ny,
        }
      end

      cx, cy = nx, ny
      prev = up
    end
  end

  return cmds
end

return M
