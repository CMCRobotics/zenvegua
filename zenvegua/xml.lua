-- Minimal XML parser for SVG input. Builds elements, attributes and nesting.
-- Comments, DOCTYPE (including an internal subset), processing instructions and
-- text content are skipped. Namespace prefixes are stripped from element names
-- but kept on attribute names (so "xlink:href" stays available).
local M = {}

local NAMED = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }

local function utf8_encode(cp)
  if cp < 0x80 then return string.char(cp) end
  if cp < 0x800 then
    return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
  end
  if cp < 0x10000 then
    return string.char(0xE0 + math.floor(cp / 4096),
      0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
  end
  return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64,
    0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

function M.decode(s)
  if not s:find("&", 1, true) then return s end
  return (s:gsub("&(#?)([xX]?)(%w+);", function(hash, x, body)
    if hash == "#" then
      local cp = (x ~= "" and tonumber(body, 16)) or tonumber(body)
      if cp then return utf8_encode(cp) end
    elseif x == "" and NAMED[body] then
      return NAMED[body]
    end
    return nil -- leave unknown entities untouched
  end))
end

local function strip_prefix(name)
  return name:match("^[%w_%-]+:(.+)$") or name
end

local function parse_attrs(str)
  local attrs = {}
  for name, _, value in str:gmatch("([^%s=/]+)%s*=%s*([\"'])(.-)%2") do
    attrs[name] = M.decode(value)
  end
  return attrs
end

-- Index of the '>' closing the tag that opens at i, skipping quoted attribute values.
local function find_tag_end(src, i)
  local quote = nil
  for k = i + 1, #src do
    local c = src:sub(k, k)
    if quote then
      if c == quote then quote = nil end
    elseif c == '"' or c == "'" then
      quote = c
    elseif c == ">" then
      return k
    end
  end
  return #src
end

-- Parses src and returns the root element node:
--   { tag = "svg", attrs = {...}, children = { node, ... }, parent = node }
function M.parse(src)
  local document = { tag = "#document", attrs = {}, children = {} }
  local stack = { document }
  local pos = 1

  while true do
    local lt = src:find("<", pos, true)
    if not lt then
      -- Remaining text after last tag (preserve for text/tspan elements)
      local remaining = src:sub(pos)
      if remaining:match("%S") then
        local top = stack[#stack]
        if top and (top.tag == "text" or top.tag == "tspan") then
          local text = remaining:gsub("^%s+", ""):gsub("%s+$", "")
          if text ~= "" then
            top.text = (top.text or "") .. text
          end
        end
      end
      break
    end
    local top = stack[#stack]

    -- Capture text content in text/tspan elements
    if top and (top.tag == "text" or top.tag == "tspan") and pos < lt then
      local text = src:sub(pos, lt - 1):gsub("^%s+", ""):gsub("%s+$", "")
      if text ~= "" then
        top.text = (top.text or "") .. text
      end
    end

    if src:sub(lt, lt + 3) == "<!--" then
      local e = src:find("-->", lt + 4, true)
      pos = e and e + 3 or #src + 1
    elseif src:sub(lt, lt + 8) == "<![CDATA[" then
      local e = src:find("]]>", lt + 9, true)
      pos = e and e + 3 or #src + 1
    elseif src:sub(lt, lt + 1) == "<?" then
      local e = src:find("?>", lt + 2, true)
      pos = e and e + 2 or #src + 1
    elseif src:sub(lt, lt + 1) == "<!" then
      -- DOCTYPE, possibly with an internal subset in [ ... ]
      local depth, i = 0, lt + 2
      while i <= #src do
        local c = src:sub(i, i)
        if c == "[" then
          depth = depth + 1
        elseif c == "]" then
          depth = depth - 1
        elseif c == ">" and depth <= 0 then
          break
        end
        i = i + 1
      end
      pos = i + 1
    elseif src:sub(lt, lt + 1) == "</" then
      local e = src:find(">", lt, true) or #src
      local name = strip_prefix(M.trim_name(src:sub(lt + 2, e - 1)))
      for k = #stack, 2, -1 do
        if stack[k].tag == name then
          for j = #stack, k, -1 do stack[j] = nil end
          break
        end
      end
      pos = e + 1
    else
      local e = find_tag_end(src, lt)
      local inner = src:sub(lt + 1, e - 1)
      local selfclose = inner:sub(-1) == "/"
      if selfclose then inner = inner:sub(1, -2) end
      local name, rest = inner:match("^%s*([^%s/>]+)(.*)$")
      if name then
        local node = {
          tag = strip_prefix(name),
          attrs = parse_attrs(rest),
          children = {},
          parent = top,
        }
        top.children[#top.children + 1] = node
        if not selfclose then stack[#stack + 1] = node end
      end
      pos = e + 1
    end
  end

  return document.children[1]
end

function M.trim_name(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

return M
