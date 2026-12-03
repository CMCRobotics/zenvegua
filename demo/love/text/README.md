# Text Demo

Showcase of dynamic text rendering with multiple bindings.

## Features

- **Value display** — Shows a smoothly animated sine-wave number with one decimal place
- **Frame counter** — Increments each frame, demonstrating high-frequency binding updates
- **Status indicator** — Text and color that alternate states, showing boolean-like binding results
- **Multiple bindings** — All text updates independently, triggering partial refreshes

## Run it

From this folder:

```bash
love .
```

Or from the parent directory:

```bash
love text
```

## What it shows

- Multiple simultaneous text bindings
- Text content that changes based on floating-point calculations
- Color animations combined with text binding
- Efficient partial refresh (only changed regions are dithered/refreshed)
