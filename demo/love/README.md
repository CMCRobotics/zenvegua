# zenvegua LÖVE Demos

Three separate demos showcasing different features of zenvegua text rendering and bindings.

## Quick Start

Each demo runs independently. Pick one and run it:

```bash
cd gauge  &&  love .
cd text   &&  love .
cd font   &&  love .
```

Or from the parent directory:

```bash
love gauge
love text
love font
```

## Demos

### [gauge/](gauge/) — Rotating Gauge

Classic gauge with rotating needle and dynamic percentage display.

- Demonstrates `transform` and `text` bindings
- Pulsing gradient (shows `offset` binding)
- Best for: Understanding transform composition and text positioning

**Run:** `love gauge`

### [text/](text/) — Dynamic Text Showcase

Multiple text elements updating independently each frame.

- Value display with sine-wave calculations
- Frame counter showing high-frequency updates
- Status indicator with pulsing color
- Best for: Seeing multiple bindings work together

**Run:** `love text`

### [font/](font/) — Font Display

Shows all ASCII characters from the zenvegua font at multiple sizes.

- Character grid showing readable rendering at different scales
- Common text samples ("Hello, World!" and pangrams)
- Best for: Inspecting font quality and character appearance

**Run:** `love font`

## Setup

Each demo folder contains:
- `main.lua` — LÖVE entry point
- `conf.lua` — LÖVE configuration (window size, etc.)
- `*.svg` — SVG document with graphics and text
- `zenvegua/` — Symlink to the library (or copy on Windows)

The parent directory contains a symlink to `../../zenvegua`. On **Windows**, if the symlink doesn't work, copy the library into each folder:

```bash
copy ..\..\..zenvegua gauge\zenvegua /E
copy ..\..\..zenvegua text\zenvegua /E
copy ..\..\..zenvegua font\zenvegua /E
```

Or enable symlinks in Git: `git config core.symlinks true` (requires Developer Mode on Windows 10+).

## Requirements

- LÖVE 11 or 12 from https://love2d.org
- Each demo folder has everything else it needs

## What These Show

- **Bindings API** — How to use `doc:bind()` for animation and interactivity
- **Text rendering** — Stroked vector glyphs at any size
- **Partial refresh** — Only changed regions are re-rendered each frame
- **State management** — Passing state to bindings via `doc:update(state)`
