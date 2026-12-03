# Changelog

All notable changes to zenvegua are documented in this file.

## [Unreleased]

### Added
- **Text rendering support** — New `font.lua` module with embedded monospace bitmap font for ASCII characters (32-126)
  - Text elements (`<text>`, `<tspan>`) now supported
  - Glyphs rendered as vector paths for resolution independence
  - Support for `x`, `y`, and `font-size` attributes
  - Text content is fully bindable via `doc:bind(id, "text", fn)`
  - Example: `doc:bind("label", "text", function(s) return "Value: " .. s.value end)`
- **XML parser improvements** — Now captures text content inside `<text>` and `<tspan>` elements
- **Demo updates**
  - Added `text_demo.svg` and `text_demo_main.lua` to showcase dynamic text rendering
  - Updated gauge demo to display percentage value as dynamic text
  - Both LÖVE and KOReader demos now include text binding examples

### Changed
- Removed `text` from "out of scope" features in README

### Technical Details
- Text glyphs are stored as SVG path commands in `font.lua`
- Each glyph has fixed width (monospace) and height of 10 units
- Text is rendered at specified `font-size` by scaling glyphs
- Text bindings work identically to other properties (transform, fill, etc.)
- All existing tests pass; added 2 new text-specific unit tests

## [0.1.0] - 2024-12-02

### Initial Release
- Pure-Lua SVG renderer supporting:
  - Shapes: `rect`, `circle`, `ellipse`, `line`, `polyline`, `polygon`, `path`
  - Transforms: matrix, translate, scale, rotate, skew
  - Gradients: linear and radial with stops and spread methods
  - Property binding API for animation and interactivity
- Backends:
  - LÖVE 11 and 12
  - LövePotion (3DS/Switch/Wii U)
  - KOReader (Kindle, desktop emulator)
- Features:
  - Partial refresh optimization (re-renders only changed regions)
  - Dithering support for e-ink displays (KOReader backend)
  - Tolerance-based arc flattening for antialiasing
  - Non-zero and even-odd fill rules
  - Stroke styling (width, linecap, linejoin, miterlimit)
- Pure Lua 5.1 subset (no FFI, no external dependencies beyond the backend)
- Comprehensive test suite (21 unit tests + golden image comparisons)
