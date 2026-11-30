-- CSS/SVG colour parsing: #rgb, #rrggbb, rgb(), rgba(), and the named colours.
-- Returns a fresh table {r=, g=, b=, a=} with components in 0..1, or nil when the
-- value means "no paint" ("none", "transparent") or is not a colour.
local M = {}

local NAMED_SRC = [[
aliceblue f0f8ff antiquewhite faebd7 aqua 00ffff aquamarine 7fffd4 azure f0ffff
beige f5f5dc bisque ffe4c4 black 000000 blanchedalmond ffebcd blue 0000ff
blueviolet 8a2be2 brown a52a2a burlywood deb887 cadetblue 5f9ea0 chartreuse 7fff00
chocolate d2691e coral ff7f50 cornflowerblue 6495ed cornsilk fff8dc crimson dc143c
cyan 00ffff darkblue 00008b darkcyan 008b8b darkgoldenrod b8860b darkgray a9a9a9
darkgreen 006400 darkgrey a9a9a9 darkkhaki bdb76b darkmagenta 8b008b
darkolivegreen 556b2f darkorange ff8c00 darkorchid 9932cc darkred 8b0000
darksalmon e9967a darkseagreen 8fbc8f darkslateblue 483d8b darkslategray 2f4f4f
darkslategrey 2f4f4f darkturquoise 00ced1 darkviolet 9400d3 deeppink ff1493
deepskyblue 00bfff dimgray 696969 dimgrey 696969 dodgerblue 1e90ff firebrick b22222
floralwhite fffaf0 forestgreen 228b22 fuchsia ff00ff gainsboro dcdcdc ghostwhite f8f8ff
gold ffd700 goldenrod daa520 gray 808080 grey 808080 green 008000 greenyellow adff2f
honeydew f0fff0 hotpink ff69b4 indianred cd5c5c indigo 4b0082 ivory fffff0 khaki f0e68c
lavender e6e6fa lavenderblush fff0f5 lawngreen 7cfc00 lemonchiffon fffacd lightblue add8e6
lightcoral f08080 lightcyan e0ffff lightgoldenrodyellow fafad2 lightgray d3d3d3
lightgreen 90ee90 lightgrey d3d3d3 lightpink ffb6c1 lightsalmon ffa07a
lightseagreen 20b2aa lightskyblue 87cefa lightslategray 778899 lightslategrey 778899
lightsteelblue b0c4de lightyellow ffffe0 lime 00ff00 limegreen 32cd32 linen faf0e6
magenta ff00ff maroon 800000 mediumaquamarine 66cdaa mediumblue 0000cd
mediumorchid ba55d3 mediumpurple 9370db mediumseagreen 3cb371 mediumslateblue 7b68ee
mediumspringgreen 00fa9a mediumturquoise 48d1cc mediumvioletred c71585
midnightblue 191970 mintcream f5fffa mistyrose ffe4e1 moccasin ffe4b5 navajowhite ffdead
navy 000080 oldlace fdf5e6 olive 808000 olivedrab 6b8e23 orange ffa500 orangered ff4500
orchid da70d6 palegoldenrod eee8aa palegreen 98fb98 paleturquoise afeeee
palevioletred db7093 papayawhip ffefd5 peachpuff ffdab9 peru cd853f pink ffc0cb
plum dda0dd powderblue b0e0e6 purple 800080 rebeccapurple 663399 red ff0000
rosybrown bc8f8f royalblue 4169e1 saddlebrown 8b4513 salmon fa8072 sandybrown f4a460
seagreen 2e8b57 seashell fff5ee sienna a0522d silver c0c0c0 skyblue 87ceeb
slateblue 6a5acd slategray 708090 slategrey 708090 snow fffafa springgreen 00ff7f
steelblue 4682b4 tan d2b48c teal 008080 thistle d8bfd8 tomato ff6347 turquoise 40e0d0
violet ee82ee wheat f5deb3 white ffffff whitesmoke f5f5f5 yellow ffff00 yellowgreen 9acd32
]]

local NAMED = {}
for name, hex in NAMED_SRC:gmatch("(%a+)%s+(%x+)") do
  NAMED[name] = hex
end

local function from_hex(hex)
  return {
    r = tonumber(hex:sub(1, 2), 16) / 255,
    g = tonumber(hex:sub(3, 4), 16) / 255,
    b = tonumber(hex:sub(5, 6), 16) / 255,
    a = 1,
  }
end

local function clamp01(v)
  if v < 0 then return 0 end
  if v > 1 then return 1 end
  return v
end

local function channel(tok)
  if tok:find("%%$") then return clamp01((tonumber(tok:sub(1, -2)) or 0) / 100) end
  return clamp01((tonumber(tok) or 0) / 255)
end

function M.parse(v)
  if type(v) == "table" then
    if v.r then return { r = v.r, g = v.g, b = v.b, a = v.a or 1 } end
    return nil
  end
  if type(v) ~= "string" then return nil end
  local s = v:match("^%s*(.-)%s*$"):lower()
  if s == "none" or s == "transparent" or s == "" then return nil end

  local hex = s:match("^#(%x+)$")
  if hex then
    if #hex == 3 then
      local e = hex:gsub("(.)", "%1%1")
      return from_hex(e)
    elseif #hex == 6 then
      return from_hex(hex)
    elseif #hex == 8 then
      local c = from_hex(hex:sub(1, 6))
      c.a = tonumber(hex:sub(7, 8), 16) / 255
      return c
    end
    return nil
  end

  local fn, args = s:match("^(%a+)%((.-)%)$")
  if fn == "rgb" or fn == "rgba" then
    local parts = {}
    for tok in args:gmatch("[^%s,/]+") do parts[#parts + 1] = tok end
    if #parts < 3 then return nil end
    local c = {
      r = channel(parts[1]), g = channel(parts[2]), b = channel(parts[3]), a = 1,
    }
    if parts[4] then
      c.a = parts[4]:find("%%$") and clamp01((tonumber(parts[4]:sub(1, -2)) or 100) / 100)
        or clamp01(tonumber(parts[4]) or 1)
    end
    return c
  end

  local named = NAMED[s]
  if named then return from_hex(named) end
  return nil
end

return M
