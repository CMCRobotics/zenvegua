# zenvegua LÖVE demos

## Gauge demo (`main.lua`)

Animates a gauge with:
- Rotating needle (binding on `transform`)
- Pulsing gradient stop (binding on `offset`)
- **Dynamic text display** (binding on `text`) showing the gauge value as a percentage

Each frame, `doc:update(state)` pushes only changed values, and `doc:render()` 
re-rasterizes only when something changed.

Run it:

    cd demo/love   &&   love . main.lua

Or simply `love .` if `conf.lua` is configured to load it.

## Text demo (`text_demo_main.lua`)

Showcases dynamic text rendering with:
- Value display showing a sine-wave number
- Frame counter
- Status indicator with pulsing color
- Demonstrates multiple text bindings updating each frame

Run it:

    cd demo/love   &&   love . text_demo_main.lua

## Setup

`zenvegua/` must sit next to these files. The folder already contains a symlink to the
library at `../../zenvegua`, so on Linux and macOS you can run either demo directly.

**Windows:** Git checks symlinks out as plain text files unless symlink support is enabled,
so `zenvegua` won't resolve. Either enable symlinks (`git config core.symlinks true` and
Developer Mode, or run Git as administrator), or copy the library in place of the symlink:

    copy ..\..\zenvegua zenvegua /E
