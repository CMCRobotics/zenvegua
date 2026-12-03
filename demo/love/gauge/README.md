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
