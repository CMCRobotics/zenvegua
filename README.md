# zenvegua

A small, pure-Lua SVG renderer. The same core runs on:

- **KOReader** (Kindle, LuaJIT)
- **LÖVE 11** (desktop)
- **LövePotion** (3DS / Switch / Wii U homebrew)
- **Lutro** (RetroArch, Android, embedded systems)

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
SMIL animation, images inside SVG, dash arrays. Text rendering is delegated to platform
backends (LÖVE, KOReader, etc.) which provide native text capabilities.

## Usage (core)

```lua
local zv = require("zenvegua")
local doc = zv.load(svg_string, { tolerance = 0.25 })   -- tolerance in device pixels
local buf, changed = doc:render()   -- buf: premultiplied RGBA floats; changed: {x,y,w,h} or nil
```

`render()` re-rasterizes only when dirty. It returns the changed region, which backends
use for partial refresh.

The SVG's render size can be specified in `load()`:

```lua
local doc = zv.load(svg_string, { tolerance = 0.25, width = 240, height = 320 })
```

By default, the width and height come from the SVG's `width` and `height` attributes, or
from the `viewBox` if those are absent. When a custom size is passed, it overrides both.

The document can be resized later with `doc:resize(w, h)`, which recomputes the layout and
marks the full image dirty for the next render:

## Binding API (all platforms)

| call | meaning |
|---|---|
| `doc:set(id, prop, value)` | Override a property. A no-op when the value is unchanged. `value = nil` clears the override. |
| `doc:get(id, prop)` | The override if set, otherwise the value from the markup. |
| `doc:bind(id, prop, fn)` | Register `fn(state)` to drive `prop`. |
| `doc:update(state)` | Evaluate all bindings and call `set` only for changed values. |
| `doc:render()` | Returns `buf, changed`. Re-rasterizes only if dirty. |
| `doc:resize(w, h)` | Resize to a new render resolution. Clamps to >= 1 px, marks dirty, clears the buffer. KOReader backend allocates its BlitBuffer from `doc.width/height`, so its view must be recreated after a resize. The LÖVE backend already copes: `replacePixels` fails and a new texture is created. Memory note: buffers are ~64 bytes per pixel. |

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

### LÖVE 12 / LövePotion (primary), LÖVE 11 (secondary)

```lua
local lovebk = require("zenvegua.backend.love")
local view = lovebk.new(doc, { bg = { 1, 1, 1 } })  -- bg optional; nil keeps alpha
local buf, changed = doc:render()
if changed then view:update(buf) end                 -- creates ImageData + Image, then reuses via replacePixels
view:draw(0, 0, 1)
```

Uses `love.image.newImageData(w, h, "rgba8", string)`, then `love.graphics.newTexture`
(LÖVE 12) or `love.graphics.newImage` (LÖVE 11, which 12 renamed and still forwards), and
`replacePixels` on the result. LövePotion's homepage lists LÖVE 12.0 as the supported version, and
LövePotion embeds plain Lua 5.1 (not LuaJIT). The demo was written against the LÖVE 11 API
and should also run on 12; see "Verified" below for what has and hasn't been checked.

**Screen fitting approach** (for responsive layouts):

To fit an SVG into any screen size and aspect ratio:

1. Get the safe area (or fallback to window size) with `love.window.getSafeArea()`.
2. Fit the viewBox into it ("meet"): scale `k = min(sw/vbw, sh/vbh)`, then centre.
3. Compute render resolution: `res = min(dpi_scale, sqrt(MAX_PIXELS / (dw*dh)))`, with
   `MAX_PIXELS` capping the buffer (e.g. 600×600). Call `doc:resize(dw*res, dh*res)` to
   render at that resolution.
4. Store screen offset and draw scale so text and graphics share the same coordinate mapping.
5. Use `love.resize` callback to recompute the layout when the window is resized.

See `demo/love/gauge/` for a complete example. The demo folder holds a symlink to `zenvegua/`,
which Windows checkouts don't resolve; on Windows, copy the library into `demo/love/`
instead (see that folder's README).

### LÖVE Potion (3DS)

The 3DS gauge demo is in `demo/lovepotion/gauge/`, with setup and install steps in its
README. In short:

```sh
bin/lovepotion-setup                      # LÖVE Potion 3DS runtime + Azahar
demo/lovepotion/gauge/build.sh            # build/gauge.3dsx
# copy to the SD card at sdmc:/3ds/gauge/gauge.3dsx, then run it from the Homebrew Launcher
```

The backend is `zenvegua/backend/lovepotion-mesh.lua`. It draws shapes as meshes, since the
3DS can't rasterize the scene fast enough. Its usage is at the top of that file.

### Lutro (libretro)

Lutro is a libretro-based Lua game framework that implements a subset of the LÖVE 2D API.
It runs as a core in RetroArch, extending Zenvegua to Android, embedded systems, and game
consoles.

```lua
local lutrobk = require("zenvegua.backend.lutro")
local view = lutrobk.new(doc, { bg = { 1, 1, 1 } })  -- bg optional; nil keeps alpha
local buf, changed = doc:render()
if changed then view:update(buf) end
view:draw(0, 0, 1)
```

The Lutro backend uses `lutro.image.newImageData()` and `lutro.graphics.draw()`, mirroring
the LÖVE backend pattern. It converts the RGBA float buffer to 8-bit format and handles
texture updates efficiently via `replacePixels()` when available.

**Running in RetroArch:**
1. Place a Lutro core (libretro-lutro) in RetroArch's cores directory
2. Load a ROM or create a launcher script that calls the Zenvegua backend
3. Use `doc:bind()` and `doc:update()` to drive interactive graphics

Lutro supports plain Lua 5.1, so it benefits from the same constraints as the core.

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

## KOReader development setup

The KOReader part has three pieces: the emulator (to run on your desktop), the plugin
(`demo/koreader/zenvegua.koplugin/`), and the device (a Kindle running KOReader).

### 1. Install the build prerequisites (Debian/Ubuntu)

These are taken from KOReader's `doc/Building.md`:

```sh
sudo apt install --no-install-recommends autoconf automake build-essential \
    ca-certificates cmake gcc-multilib gettext git libtool libtool-bin meson \
    nasm ninja-build patch pkg-config unzip wget
```

To build SDL3 from source, which KOReader does when there is no system package, also
install the X11 and Wayland headers:

```sh
sudo apt install --no-install-recommends libegl-dev libwayland-dev libxkbcommon-dev \
    libx11-dev libxcursor-dev libxext-dev libxi-dev libxrandr-dev libxss-dev libxtst-dev
```

If `meson` is too old or missing (the Ubuntu package has been a problem), install it in a
user virtualenv. This needs no root:

```sh
python3 -m venv ~/.local/share/meson-venv
~/.local/share/meson-venv/bin/pip install meson
mkdir -p ~/.local/bin && ln -sf ~/.local/share/meson-venv/bin/meson ~/.local/bin/meson
export PATH="$HOME/.local/bin:$PATH"      # add this to your shell profile
```

### 2. Clone and build the emulator

```sh
git clone https://github.com/koreader/koreader.git
cd koreader
./kodev fetch-thirdparty    # optional, downloads third-party sources up front
./kodev build
```

The first build takes a long time. If it stops with `Could not find Meson` or
`No CMAKE_ASM_NASM_COMPILER`, one of the prerequisites in step 1 is missing. The clone is
large, so keep it out of this project's version control.

### 3. Build and install the plugin

From the repository root:

```sh
tests/build_koplugin.sh                                     # copies zenvegua/ and gauge.svg into the plugin
cp -r demo/koreader/zenvegua.koplugin <koreader>/plugins/ # <koreader> is the clone from step 2
```

`build_koplugin.sh` copies the current library into the plugin folder, so run it again after
changing anything in `zenvegua/`.

### 4. Run the emulator

```sh
cd <koreader>
./kodev run
```

Open the top menu, go to **More tools**, and tap **zenvegua: gauge demo**. Tap the screen to
close. The needle sweeps for about 30 seconds.

On a machine without a display, run it under a virtual one:

```sh
xvfb-run -a -s "-screen 0 1280x1024x24" ./kodev run
```

Plugin load errors appear in the emulator's log. Look for `zenvegua`, and for
`PluginLoader` warnings.

### 5. Deploy to a Kindle

1. Install a released KOReader build on the Kindle, following KOReader's device
   instructions. You don't need to build KOReader for the device.
2. Run `tests/build_koplugin.sh`.
3. Connect the Kindle over USB and copy `demo/koreader/zenvegua.koplugin/` to
   `/mnt/us/koreader/plugins/` on the device. Eject it safely.
4. Restart KOReader and open the demo from **More tools**.

If the plugin fails on the device, check `koreader/crash.log` on the Kindle.

### Offline checks (no KOReader needed)

```sh
lua5.1 tests/koplugin_smoke.lua          # plugin control flow with stubbed KOReader modules
lua5.1 tests/dump_koreader.lua           # real backend output as a grayscale PGM
convert tests/out/koreader_gradients_linear.pgm -scale 300% view.png
```

## Tests

Run from the repository root:

```sh
lua5.1 tests/lint.lua          # Lua 5.1 subset and platform-neutrality check
lua5.1 tests/unit.lua          # unit tests (also: luajit tests/unit.lua)
lua5.1 tests/run.lua           # golden images (also: luajit tests/run.lua)
lua5.1 tests/koplugin_smoke.lua  # KOReader plugin control flow, stubbed
lua5.1 tests/lutro_smoke.lua   # Lutro backend control flow, stubbed
```

`tests/run.lua` renders `tests/svg/*.svg` to `tests/out/*.ppm` and compares each with
`tests/golden/*.ppm`. A test passes when at most 1% of pixels differ by more than 24/255 in
any channel. Regenerate the goldens with `tests/make_goldens.sh`, which needs `rsvg-convert`
and ImageMagick's `convert`.

## Verified vs. not verified

- **Verified** (automated): lint; unit tests including resize; golden image comparisons
  against rsvg-convert; LÖVE demo loop with both square (480×480) and portrait (400×850)
  safe areas, under a stubbed `love` API; KOReader plugin control flow under stubs
  (`tests/koplugin_smoke.lua`). All pass under both Lua 5.1 and LuaJIT.
- **Not verified**: the LÖVE demo in a real LÖVE window (desktop or Android); the demo in the
  KOReader emulator with actual display (menus not driven);
  KOReader on a Kindle. The KOReader backend is tested with a mock BlitBuffer
  (`tests/mock_koreader.lua`), not real KOReader modules. Specifically unverified: `Color8`
  narrowing for a 4bpp screen, the Kindle framebuffer type, and e-ink refresh quality in
  mode `"ui"` vs `"fast"`.
- **Target versions**: LövePotion's homepage lists LÖVE 12.0, and its source implements
  the `love.image`/`ImageData` API the backend uses. The LÖVE 11 API is what the demo was
  written against. LÖVE 12 compatibility has not been run on a device or emulator.

## Layout

```
zenvegua/
  init.lua  xml.lua  util.lua  matrix.lua  color.lua  path.lua  flatten.lua
  stroke.lua  raster.lua  gradient.lua  scene.lua  render.lua  bindings.lua
  backend/love.lua  backend/lovepotion-mesh.lua  backend/koreader.lua  backend/lutro.lua
tests/   run.lua unit.lua lint.lua mock_koreader.lua mock_lutro.lua koplugin_smoke.lua lutro_smoke.lua
         dump_koreader.lua make_goldens.sh build_koplugin.sh svg/ golden/
demo/
  love/      main.lua conf.lua gauge.svg README.md    LÖVE demo
  lovepotion/gauge/  main.lua conf.lua build.sh README.md    LÖVE Potion (3DS) demo
  koreader/  zenvegua.koplugin/                       KOReader plugin (library copy made by build_koplugin.sh)
koreader/                                     KOReader clone for the emulator (not part of the library)
```
