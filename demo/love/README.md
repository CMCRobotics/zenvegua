# zenvegua LÖVE demo

Animates a gauge: a rotating needle (a binding on `transform`) and a pulsing gradient
stop (a binding on `offset`). Each frame, `doc:update(state)` pushes only changed values,
and `doc:render()` re-rasterizes only when something changed.

`zenvegua/` must sit next to `main.lua`. This folder already contains a symlink to the
library at `../../zenvegua`, so on Linux and macOS you can run it directly:

    cd demo/love   &&   love .

**Windows:** Git checks symlinks out as plain text files unless symlink support is enabled,
so `zenvegua` won't resolve. Either enable symlinks (`git config core.symlinks true` and
Developer Mode, or run Git as administrator), or copy the library in place of the symlink:

    copy ..\..\zenvegua zenvegua /E
