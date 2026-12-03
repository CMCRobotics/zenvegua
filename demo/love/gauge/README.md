# Gauge Demo

Rotating gauge with dynamic text display.

## Features

- **Rotating needle** — Uses transform binding to rotate around the gauge center
- **Pulsing gradient** — The middle gradient stop animates using offset binding
- **Dynamic percentage** — Text binding displays the current gauge value as a percentage

## Run it

From this folder:

```bash
love .
```

Or from the parent directory:

```bash
love gauge
```

## What it shows

- Bindings on `transform`, `offset`, and `text` properties
- Partial refresh optimization (only the changed regions are re-rendered)
- Text scaling with `font-size` attribute
