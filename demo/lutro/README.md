# Lutro Demo: Rotating Gauge

A simple animated SVG gauge rendered by Zenvegua and displayed via the Lutro backend.
Demonstrates how to run Zenvegua graphics on RetroArch using the Lutro libretro core.

## Features

- **SVG gauge** with rotating needle and pulsing gradient
- **Responsive animation** via state bindings
- **Lutro backend** handles cross-platform display on RetroArch

## Setup

### Install RetroArch and Lutro Core

On Debian/Ubuntu:

```bash
sudo apt update
sudo apt install -y retroarch libretro-lutro
```

Verify the core is installed:

```bash
# Typical installation paths:
# /usr/lib/x86_64-linux-gnu/libretro/lutro_libretro.so  (Debian/Ubuntu)
# /usr/lib/libretro/lutro_libretro.so                     (Some distributions)
# ~/.config/retroarch/cores/lutro_libretro.so             (User-installed)
```

### Run the Demo

From the zenvegua repository root:

```bash
retroarch -L /usr/lib/x86_64-linux-gnu/libretro/lutro_libretro.so demo/lutro/main.lua
```

**Note:** Adjust the core path to match your installation location.

### Convenience Wrapper Script

To simplify launching, create a wrapper script in the zenvegua root:

```bash
#!/bin/bash
CORE=$(find /usr/lib*/libretro -name "lutro_libretro.so" 2>/dev/null | head -1) || \
      CORE="$HOME/.config/retroarch/cores/lutro_libretro.so"
[ -f "$CORE" ] && retroarch -L "$CORE" "$@" || echo "Lutro core not found"
```

Then run:

```bash
chmod +x lutro
./lutro demo/lutro/main.lua
```

## Headless Testing

For CI/automated environments, run with virtual framebuffer:

```bash
sudo apt install -y xvfb
xvfb-run -a retroarch -L /usr/lib/x86_64-linux-gnu/libretro/lutro_libretro.so demo/lutro/main.lua
```

## How It Works

1. **main.lua** loads the gauge SVG and sets up Zenvegua document
2. State bindings drive the needle rotation and gradient pulse
3. Each frame:
   - `love.update(dt)` advances time and updates state
   - `doc:update(state)` evaluates bindings
   - `doc:render()` rasterizes changed regions to RGBA buffer
   - Lutro backend uploads buffer to texture and displays it
4. RetroArch handles window management, timing, and input

## Files

- `main.lua` - Lutro game loop and SVG rendering
- `gauge.svg` - Animated SVG with needle and gradient
- `zenvegua/` - Symlink to the Zenvegua library

## Platform Support

Lutro runs on any platform with RetroArch and the libretro-lutro core:

- **Linux** (desktop, embedded)
- **Android** (via RetroArch app)
- **Windows** (via RetroArch)
- **macOS** (via RetroArch)
- **Game consoles** (where RetroArch is available)

See [https://libretro.com/](https://libretro.com/) for platform-specific setup.

## Customization

To adapt this demo for your own SVG:

1. Replace `gauge.svg` with your SVG file
2. Update `main.lua` to bind elements by ID and drive properties:
   ```lua
   doc:bind("my_element_id", "fill", function(state)
     return state.color
   end)
   ```
3. Run with Lutro as above

See the main Zenvegua README for binding API details.
