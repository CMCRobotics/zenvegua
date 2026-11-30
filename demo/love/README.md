# zenvegua LÖVE demo

Animates a gauge: a rotating needle (a binding on `transform`) and a pulsing gradient
stop (a binding on `offset`). Each frame, `doc:update(state)` pushes only changed values,
and `doc:render()` re-rasterizes only when something changed.

Run it from this folder, with `zenvegua/` copied or symlinked next to `main.lua`:

    cp -r ../../zenvegua .   &&   love .
