# zenvegua

A small, pure-Lua SVG renderer. The same core runs on:

- **KOReader** (Kindle, LuaJIT)
- **LÖVE 11** (desktop)
- **LövePotion** (3DS / Switch / Wii U homebrew)

Clarity and correctness come before speed. Images are re-rendered only when state
changes, not every frame.

## Constraints

- Pure Lua 5.1 subset: no `goto`, `//`, bitwise operators, `utf8`, FFI, C or shaders.
- The core (`zenvegua/*.lua`) never references `love.*`, KOReader APIs, or `io`/`os`.
  Platform code lives only in `zenvegua/backend/`.
- `tests/lint.lua` checks both rules automatically.

## Supported SVG

- Elements: `svg` (viewBox, width, height, preserveAspectRatio), `g`, `path`, `rect`
  (with rx/ry), `circle`, `ellipse`, `line`, `polyline`, `polygon`, `defs`, `use`,
  `linearGradient`, `radialGradient`, `stop`.
- Path data: all commands, absolute and relative (`M L H V C S Q T A Z`).
- `transform`: matrix, translate, scale, rotate (optional centre), skewX, skewY.
- Styles: `fill`, `stroke`, `stroke-width`, `opacity`, `fill-opacity`, `stroke-opacity`,
  `fill-rule` (nonzero/evenodd), `stroke-linejoin` (miter/bevel/round),
  `stroke-linecap` (butt/square/round), `inherit`, both as attributes and `style=""`.
- Colours: `#rgb`, `#rrggbb`, `rgb()`, `rgba()`, named colours, `currentColor`.
- Gradients: `gradientUnits` (objectBoundingBox default, userSpaceOnUse),
  `gradientTransform`, `spreadMethod` (pad, reflect, repeat), `href`/`xlink:href`
  inheritance for attributes and stops, and a focal point (`fx`, `fy`).

**Out of scope:** text, filters, masks, clipPath, patterns, markers, CSS stylesheets,
SMIL animation, images inside SVG, dash arrays.

## Usage (core)

```lua
local zv = require("zenvegua")
local doc = zv.load(svg_string, { tolerance = 0.25 })   -- tolerance in device pixels
local buf, changed = doc:render()   -- buf: premultiplied RGBA floats; changed: {x,y,w,h} or nil
```

`render()` re-rasterizes only when dirty. It returns the changed region, which backends
use for partial refresh.

## Binding API (all platforms)

| call | meaning |
|---|---|
| `doc:set(id, prop, value)` | Override a property. A no-op when the value is unchanged. `value = nil` clears the override. |
| `doc:get(id, prop)` | The override if set, otherwise the value from the markup. |
| `doc:bind(id, prop, fn)` | Register `fn(state)` to drive `prop`. |
| `doc:update(state)` | Evaluate all bindings and call `set` only for changed values. |
| `doc:render()` | Returns `buf, changed`. Re-rasterizes only if dirty. |

Settable properties:

- `transform`: a table `{ translate={tx,ty}, rotate={deg,cx,cy}, scale={sx,sy} }`, a
  matrix table `{a,b,c,d,e,f}`, or an SVG transform string. A table composes as
  `T * R * S`, applied after the element's own `transform` attribute. Pivots are in the
  parent's coordinate space.
- `fill`, `stroke`: colour string or `{r,g,b,a}` (0..1). `"none"` removes the paint.
- `opacity`, `fill-opacity`, `stroke-opacity`, `stroke-width`: numbers.
- On `<stop>` ids only: `stop-color`, `stop-opacity`, `offset`.

Overrides are applied to the original parsed data each time, so repeated `set` calls
never accumulate error (`tests/unit.lua` checks this).

Example (rotating needle):

```lua
doc:bind("needle", "transform", function(s) return { rotate = { s.angle, 100, 100 } } end)
doc:update({ angle = 30 })
local buf, changed = doc:render()
```

## Backends

### LÖVE 11 / LövePotion

```lua
local lovebk = require("zenvegua.backend.love")
local view = lovebk.new(doc, { bg = { 1, 1, 1 } })  -- bg optional; nil keeps alpha
local buf, changed = doc:render()
if changed then view:update(buf) end                 -- creates ImageData + Image, then reuses via replacePixels
view:draw(0, 0, 1)
```

Uses only `love.image.newImageData(w, h, "rgba8", string)`, `love.graphics.newImage`, and
`Image:replacePixels`. LövePotion's current release is based on LÖVE 12 and embeds plain
Lua 5.1 (not LuaJIT), so it is not a drop-in LÖVE 11 target. See "Verified" below.

See `demo/` for an animated gauge.

### KOReader

```lua
local ko = require("zenvegua.backend.koreader")
local view = ko.new(doc, { mode = "ui" })            -- allocates a BB8 BlitBuffer
local buf, changed = doc:render()
local region = view:update(buf, changed)              -- 16-level ordered (Bayer) dithering
local Widget = view:widget()                          -- paints the BlitBuffer
view:refresh(self.show_parent or self, region)        -- UIManager:setDirty with only this region
```

Dithering maps luma (composited over white) to 16 levels with a 4x4 Bayer matrix, and
writes `Color8(level * 17)`. The refresh mode defaults to `"ui"`. Use `"fast"` for
animation.

## Tests

Run from the repository root:

```sh
lua5.1 tests/lint.lua      # Lua 5.1 subset and platform-neutrality check
lua5.1 tests/unit.lua      # unit tests (also: luajit tests/unit.lua)
lua5.1 tests/run.lua       # golden images (also: luajit tests/run.lua)
```

`tests/run.lua` renders `tests/svg/*.svg` to `tests/out/*.ppm` and compares each with
`tests/golden/*.ppm`. A test passes when at most 1% of pixels differ by more than 24/255 in
any channel. Regenerate the goldens with `tests/make_goldens.sh`, which needs `rsvg-convert`
and ImageMagick's `convert`.

## Verified vs. not verified

- Verified here: lint; 21 unit tests and 7 golden comparisons against rsvg-convert, all
  passing under both Lua 5.1 and LuaJIT; the LÖVE demo loop under a stubbed `love` API.
- Not verified: running the LÖVE demo in a real LÖVE window; LövePotion on hardware;
  KOReader on a device. The KOReader backend is tested with a mock BlitBuffer
  (`tests/mock_koreader.lua`). Specifically unverified: `Color8` narrowing for a 4bpp
  screen, the Kindle framebuffer type, and `blitFromRotate`.
- LövePotion targets LÖVE 12, not 11. I did not find a LÖVE 11 branch, so the backend uses
  only the ImageData/Image subset that exists in both.

## Layout

```
zenvegua/
  init.lua  xml.lua  util.lua  matrix.lua  color.lua  path.lua  flatten.lua
  stroke.lua  raster.lua  gradient.lua  scene.lua  render.lua  bindings.lua
  backend/love.lua  backend/koreader.lua
tests/   run.lua unit.lua lint.lua mock_koreader.lua make_goldens.sh svg/ golden/
demo/    main.lua conf.lua gauge.svg
```
