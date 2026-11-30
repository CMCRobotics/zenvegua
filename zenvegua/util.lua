-- Small helpers shared by the core modules. Pure Lua 5.1.
local M = {}

function M.trim(s)
  local t = s:gsub("^%s+", "")
  t = t:gsub("%s+$", "")
  return t
end

-- Plain number, accepting an optional "px" suffix. Returns nil when not numeric.
function M.num(s)
  if type(s) == "number" then return s end
  if type(s) ~= "string" then return nil end
  local t = M.trim(s):gsub("px$", "")
  return tonumber(t)
end

-- Length in user units. "50%" resolves against ref (use ref = 1 for fractions).
function M.length(s, ref, default)
  if s == nil then return default end
  if type(s) == "string" and s:match("%%$") then
    local v = tonumber(s:sub(1, -2))
    if not v then return default end
    return v / 100 * (ref or 1)
  end
  return M.num(s) or default
end

-- Opacity-like value clamped to 0..1. Accepts numbers, "0.5" and "50%".
function M.opacity(v)
  if v == nil then return 1 end
  local n
  if type(v) == "string" and v:match("%%$") then
    n = (tonumber(v:sub(1, -2)) or 100) / 100
  else
    n = M.num(v) or 1
  end
  if n < 0 then return 0 end
  if n > 1 then return 1 end
  return n
end

-- Reads one number starting at index i of s. Returns value, next index (or nil).
function M.scan_number(s, i)
  local m = s:match("^[+-]?%d+%.?%d*", i) or s:match("^[+-]?%.%d+", i)
  if not m then return nil end
  local e = s:match("^[eE][+-]?%d+", i + #m)
  if e then m = m .. e end
  return tonumber(m), i + #m
end

-- Skips whitespace and commas. Returns the index of the next token.
function M.skip_sep(s, i)
  if i > #s then return i end
  local _, e = s:find("^[%s,]*", i)
  return e + 1
end

-- All numbers in a string, e.g. for viewBox and points.
function M.numbers(s)
  local out, i = {}, 1
  while true do
    i = M.skip_sep(s, i)
    if i > #s then break end
    local v, ni = M.scan_number(s, i)
    if not v then break end
    out[#out + 1] = v
    i = ni
  end
  return out
end

function M.deepeq(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for k, v in pairs(a) do
    if not M.deepeq(v, b[k]) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

function M.copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = M.copy(x) end
  return t
end

return M
