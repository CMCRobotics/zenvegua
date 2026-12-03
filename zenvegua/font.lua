-- Minimal monospace bitmap font for text rendering. Each glyph is defined as
-- stroke paths that form letter shapes. Width is fixed (monospace), height is 10.
--
-- Each glyph entry: { width=N, path="path string" } where path is in user space
-- relative to the glyph origin (0,0 = top-left).
--
-- Used by text renderer to measure and draw glyphs.
local M = {}

M.height = 10
M.line_height = 12  -- adds vertical spacing

local function char(w, cmds)
  return { width = w, path = "M" .. cmds }
end

M.glyphs = {
  [32] = char(4, ""),  -- space
  [33] = char(2, "0,1 L0,8"),  -- !
  [34] = char(4, "1,1 L1,3 M3,1 L3,3"),  -- "
  [35] = char(6, "1,3 L1,8 M5,3 L5,8 M0,5 L6,5 M0,6 L6,6"),  -- #
  [36] = char(5, "2,0 L2,9 M1,2 L4,2 L4,5 L1,5 L1,8 L4,8 L4,10 L1,10"),  -- $
  [37] = char(6, "1,1 L4,8 M1,2 L1,3 L2,2 L2,3 L1,2 M4,6 L4,7 L5,6 L5,7 L4,6"),  -- %
  [38] = char(6, "5,2 L2,5 L5,8 L1,8 L1,2 L4,2"),  -- &
  [39] = char(2, "1,1 L1,3"),  -- '
  [40] = char(3, "2,0 L1,5 L2,10"),  -- (
  [41] = char(3, "1,0 L2,5 L1,10"),  -- )
  [42] = char(5, "2,2 L2,7 M0,4 L4,6 M4,4 L0,6"),  -- *
  [43] = char(5, "2,3 L2,7 M0,5 L4,5"),  -- +
  [44] = char(2, "1,8 L0,10"),  -- ,
  [45] = char(5, "0,5 L4,5"),  -- -
  [46] = char(2, "1,8 L1,9"),  -- .
  [47] = char(5, "4,1 L0,9"),  -- /
  [48] = char(5, "1,1 L4,1 L4,9 L1,9 L1,1"),  -- 0
  [49] = char(3, "1,2 L2,1 L2,9"),  -- 1
  [50] = char(5, "1,1 L4,1 L4,5 L1,5 L1,9 L4,9"),  -- 2
  [51] = char(5, "1,1 L4,1 L4,5 L2,5 L4,5 L4,9 L1,9"),  -- 3
  [52] = char(5, "4,1 L1,5 L4,5 L4,9"),  -- 4
  [53] = char(5, "4,1 L1,1 L1,5 L4,5 L4,9 L1,9"),  -- 5
  [54] = char(5, "4,1 L1,1 L1,9 L4,9 L4,5 L1,5"),  -- 6
  [55] = char(5, "1,1 L4,1 L1,9"),  -- 7
  [56] = char(5, "1,1 L4,1 L4,5 L1,5 L1,9 L4,9 L4,5"),  -- 8
  [57] = char(5, "1,1 L4,1 L4,9 L1,5 L1,9"),  -- 9
  [58] = char(2, "1,3 L1,4 M1,7 L1,8"),  -- :
  [59] = char(2, "1,3 L1,4 M1,7 L0,9"),  -- ;
  [60] = char(5, "4,2 L1,5 L4,8"),  -- <
  [61] = char(5, "0,4 L4,4 M0,6 L4,6"),  -- =
  [62] = char(5, "1,2 L4,5 L1,8"),  -- >
  [63] = char(5, "1,1 L4,1 L4,4 L2,4 M2,7 L2,8"),  -- ?
  [64] = char(8, "5,2 L2,2 L1,4 L1,8 L5,8 L5,5 L3,5"),  -- @
  [65] = char(6, "0,9 L3,0 L6,9 M1,5 L5,5"),  -- A
  [66] = char(6, "0,0 L5,0 L5,5 L0,5 L5,5 L5,10 L0,10"),  -- B
  [67] = char(6, "5,0 L1,0 L1,10 L5,10"),  -- C
  [68] = char(6, "0,0 L4,0 L6,2 L6,8 L4,10 L0,10"),  -- D
  [69] = char(5, "5,0 L0,0 L0,5 L4,5 L0,5 L0,10 L5,10"),  -- E
  [70] = char(5, "5,0 L0,0 L0,5 L4,5 L0,5 L0,10"),  -- F
  [71] = char(6, "5,0 L1,0 L1,10 L5,10 L5,5 L3,5"),  -- G
  [72] = char(6, "0,0 L0,10 M6,0 L6,10 M0,5 L6,5"),  -- H
  [73] = char(2, "1,0 L1,10"),  -- I
  [74] = char(5, "4,0 L4,8 L1,10 L0,9"),  -- J
  [75] = char(6, "0,0 L0,10 M5,0 L0,5 L5,10"),  -- K
  [76] = char(5, "0,0 L0,10 L4,10"),  -- L
  [77] = char(7, "0,10 L0,0 L4,5 L7,0 L7,10"),  -- M
  [78] = char(6, "0,10 L0,0 L6,10 L6,0"),  -- N
  [79] = char(6, "1,0 L5,0 L6,2 L6,8 L5,10 L1,10 L0,8 L0,2"),  -- O
  [80] = char(6, "0,10 L0,0 L5,0 L5,5 L0,5"),  -- P
  [81] = char(6, "1,0 L5,0 L6,2 L6,8 L5,10 L1,10 L0,8 L0,2 L5,10"),  -- Q
  [82] = char(6, "0,10 L0,0 L5,0 L5,5 L0,5 L5,10"),  -- R
  [83] = char(5, "4,0 L1,0 L1,5 L4,5 L4,10 L1,10"),  -- S
  [84] = char(5, "0,0 L4,0 M2,0 L2,10"),  -- T
  [85] = char(6, "0,0 L0,8 L1,10 L5,10 L6,8 L6,0"),  -- U
  [86] = char(6, "0,0 L3,10 L6,0"),  -- V
  [87] = char(8, "0,0 L1,10 L3,5 L5,10 L6,0"),  -- W
  [88] = char(6, "0,0 L6,10 M6,0 L0,10"),  -- X
  [89] = char(6, "0,0 L3,5 L6,0 M3,5 L3,10"),  -- Y
  [90] = char(5, "0,0 L4,0 L0,10 L4,10"),  -- Z
  [91] = char(3, "2,0 L1,0 L1,10 L2,10"),  -- [
  [92] = char(5, "0,1 L4,9"),  -- \
  [93] = char(3, "1,0 L2,0 L2,10 L1,10"),  -- ]
  [94] = char(5, "0,4 L2,2 L4,4"),  -- ^
  [95] = char(5, "0,10 L4,10"),  -- _
  [96] = char(3, "0,2 L2,0"),  -- `
  [97] = char(5, "4,2 L4,8 L1,8 L1,5 L4,5"),  -- a
  [98] = char(5, "0,0 L0,8 L4,8 L4,2 L1,2 L1,8"),  -- b
  [99] = char(5, "4,2 L1,2 L1,8 L4,8"),  -- c
  [100] = char(5, "5,0 L5,8 L1,8 L1,2 L4,2 L4,8"),  -- d
  [101] = char(5, "1,2 L4,2 L4,5 L1,5 L1,8 L4,8"),  -- e
  [102] = char(4, "3,0 L1,0 L1,8 M0,2 L2,2"),  -- f
  [103] = char(5, "5,2 L4,8 L1,8 L1,2 L4,2 L4,10 L1,10"),  -- g
  [104] = char(5, "0,0 L0,8 M4,8 L4,2 L0,2"),  -- h
  [105] = char(2, "1,2 L1,8"),  -- i
  [106] = char(3, "2,2 L2,9 L1,10"),  -- j
  [107] = char(5, "0,0 L0,8 M4,2 L0,5 L4,8"),  -- k
  [108] = char(2, "1,0 L1,8"),  -- l
  [109] = char(7, "0,8 L0,2 L2,2 L2,8 L4,8 L4,2 L4,8"),  -- m
  [110] = char(5, "0,8 L0,2 L4,2 L4,8"),  -- n
  [111] = char(5, "1,2 L4,2 L4,8 L1,8 L1,2"),  -- o
  [112] = char(5, "0,2 L0,10 L4,2 L4,8 L1,8"),  -- p
  [113] = char(5, "5,2 L5,10 L1,8 L4,8 L1,2"),  -- q
  [114] = char(4, "0,8 L0,2 L3,2 L3,5"),  -- r
  [115] = char(4, "3,2 L1,2 L1,5 L3,5 L3,8 L1,8"),  -- s
  [116] = char(4, "2,0 L2,8 L3,8 M0,2 L3,2"),  -- t
  [117] = char(5, "0,2 L0,8 L4,8 L4,2"),  -- u
  [118] = char(5, "0,2 L2,8 L4,2"),  -- v
  [119] = char(7, "0,2 L1,8 L2,4 L3,8 L4,2"),  -- w
  [120] = char(5, "0,2 L4,8 M4,2 L0,8"),  -- x
  [121] = char(5, "0,2 L2,8 L4,2 L2,8 L1,10"),  -- y
  [122] = char(4, "0,2 L3,2 L0,8 L3,8"),  -- z
  [123] = char(3, "2,0 L1,0 L1,5 L0,5 L1,5 L1,10 L2,10"),  -- {
  [124] = char(2, "1,0 L1,10"),  -- |
  [125] = char(3, "1,0 L2,0 L2,5 L3,5 L2,5 L2,10 L1,10"),  -- }
  [126] = char(5, "0,4 L2,3 L4,4 L2,5"),  -- ~
}

function M.measure(str)
  if not str then return 0, M.height end
  local w = 0
  for i = 1, #str do
    local g = M.glyphs[string.byte(str, i)]
    if g then w = w + g.width end
  end
  return w, M.height
end

function M.get(char_code)
  return M.glyphs[char_code]
end

return M
