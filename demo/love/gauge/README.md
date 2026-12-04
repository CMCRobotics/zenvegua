# Gauge Demo

Rotating gauge with dynamic text rendering via LÖVE.

## Features

- **Rotating needle** — Uses transform binding to rotate around the gauge center
- **Pulsing gradient** — The middle gradient stop animates using offset binding
- **Dynamic percentage** — Rendered using LÖVE's native text capabilities

## Run it

From this folder:

```bash
love .
```

Or from the parent directory:

```bash
love gauge
```

## Architecture

This demo shows how **backends extend zenvegua's capabilities**:

1. **zenvegua core** (pure graphics):
   - Parses SVG `<text>` elements
   - Stores text content and attributes in scene nodes
   - Renders all graphics (paths, shapes, gradients)

2. **LÖVE backend** (platform-specific):
   - Reads text node data via `doc.ids["value_text"]`
   - Accesses text content and position from SVG attributes
   - Renders using LÖVE's native `love.graphics.print()` with TTF fonts
   - Better typography, font rendering, and performance

## What it shows

- **Bindings API** — Transform and offset binding for smooth animation
- **Partial refresh** — Only the changed regions (needle) are re-rendered
- **Backend text rendering** — Platform-native text instead of custom glyphs
- **SVG + Platform capabilities** — Combining zenvegua's graphics with LÖVE's text

## Android development with LÖVE 2D engine

Run the gauge on Android using the LÖVE 2D runtime app and Termux for rapid iteration.

### Setup (one-time)

1. **On Android:**
   - Install [LÖVE 2D engine](https://play.google.com/store/apps/details?id=com.rk.love2d) from Play Store
   - Install [Termux](https://termux.dev) from Play Store or F-Droid

2. **In Termux:**
   ```bash
   apt update && apt install openssh
   ```

3. **Exit and re-enter Termux**, then:
   ```bash
   sv-enable sshd
   passwd                    # set a password
   termux-setup-storage      # grant storage permissions
   ```

4. **Find your Android device's IP:**
   ```bash
   ifconfig | grep inet
   ```

### Deploy and test

**On your computer:**
```bash
# Package the game
cd demo/love/gauge
zip -r gauge.love main.lua gauge.svg

# Transfer via SCP (port 8022, not 22)
scp -P 8022 gauge.love <termux-user>@<android-ip>:/data/data/com.rk.love2d/files/games/
```

Then restart the LÖVE 2D app on Android—your game should appear in the list.

### Notes

- SSH runs on **port 8022** in Termux (not standard 22)
- Termux username is usually `u0_a...` (shown in `whoami`)
- Storage access in Termux is at `/storage/shared/Android`
- LÖVE 2D app auto-detects `.love` files in its games folder
- Quick iteration: edit, rebuild `.love`, re-scp, restart app
