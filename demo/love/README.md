# zenvegua LÖVE Demo

A simple gauge demo showcasing zenvegua's bindings and animation capabilities.

## Run it

```bash
cd gauge && love .
```

Or from parent:

```bash
love gauge
```

## What it shows

- **Rotating needle** — Uses `transform` binding to animate rotation around a pivot point
- **Pulsing gradient** — Uses `offset` binding to animate the gradient's middle stop
- **Bindings API** — How to use `doc:bind()` and `doc:update()` for smooth animation
- **Partial refresh** — Only the changed region (needle) is re-rendered each frame
- **Responsive layout** — Fits the SVG viewBox into the window and resizes when the window is resized
- **Dynamic rendering** — Uses `doc:resize()` to adjust render resolution based on the safe area and DPI
- **Native text** — Demonstrates backend-specific text rendering via LÖVE's font API

## Files

- `main.lua` — LÖVE entry point with bindings
- `conf.lua` — LÖVE configuration
- `gauge.svg` — SVG with a gauge graphic and rotating needle
- `zenvegua/` — Symlink to the library (or copy on Windows)

## Setup

The parent directory contains a symlink to `../../zenvegua`. On **Windows**, if the symlink doesn't work:

```bash
copy ..\..\zenvegua gauge\zenvegua /E
```

Or enable symlinks in Git: `git config core.symlinks true` (requires Developer Mode on Windows 10+).

## Requirements

- LÖVE 11 or 12 from https://love2d.org
