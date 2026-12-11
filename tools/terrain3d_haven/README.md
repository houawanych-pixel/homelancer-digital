# Terrain3D test: Haven (separate from the game)

Owner's job (Dec 10): test Terrain3D on the existing planet in the south of the home system, as a separate test,
without touching the main game's terrain. Branch `terrain3d-test`.

- **Planet:** Haven (`solara_haven`), the ice world at [3.0, 7.6] in Solara. One tile (5,000 m), ice biome, heights -349..973 m.
- **Terrain3D:** release 1.0.2 (MIT, TokisanGames), the prebuilt one with a web build. Needs Godot 4.4+; this test runs on
  **Godot 4.6**. The `hov-Terrain3D` fork's main branch needs Godot 4.6 too and has no prebuilt files (it would have to be
  compiled for each platform, and the web build needs Emscripten).
- **The game is Godot 4.3**, so Terrain3D can't go into the game without moving the game to Godot 4.4+ first.
- This folder sits under `tools/` (ignored by the game's Godot), so it adds nothing to the game build.

## What it does
1. `tools/dump_planet.gd` (run inside the game project) writes Haven's real heights and colours: `src/haven_height.exr`, `src/haven_color.png`, `src/haven.json`.
2. `--bake`: imports them into Terrain3D (1024 x 1024, 4.9 m between points) and saves `data/terrain3d_00_00.res` (3.3 MB).
3. Default run: flies three routes at 260 m/s (low 120 m, very low 35 m, high 1,500 m), records FPS, saves screenshots (`HL_SHOT_DIR`).
   - Near ground full detail, far ground coarser (7 LOD rings), haze hides the edge.
   - Snow on flats, rock on slopes (auto shader, no painting); collision only near the player.

## Results (Dec 11, cloud machine, software rendering, no GPU)
- Runs in Godot 4.6 desktop **and in a phone-sized web page** (web support is "experimental" in Terrain3D; it worked here).
- Load: about 3.6 s to first frame.
- FPS: 7.5 on every route. That number is the cloud machine's CPU drawing, not a phone; it can't be compared to a phone. Needs a real phone run.
- Size: Haven's terrain data 3.3 MB per 5 km tile (a 3 x 3 planet would be ~30 MB). Terrain3D web library 2 MB.
  The web engine with add-on support is 41 MB (vs the plain web engine the game uses now).

## Run
```
G=Godot_v4.6-stable_linux.x86_64
$G --headless --path . -- --bake                       # rebuild data/ from src/
HL_SHOT_DIR=/tmp/shots xvfb-run -a $G --rendering-driver opengl3 --path . -- --quit-after-test
$G --headless --path . --export-release "Web" build/web/index.html   # needs the 4.6 web templates
```

## Earlier pass (Dec 11, 01:43, same branch)
`export_haven.gd`, `haven.gd`, `haven.tscn`, `haven_*.png/exr` and `shots/haven_overview.png` are the first look, built against
the fork (1.2.0-dev, compiled for Linux only). The pass above adds the flight test, FPS, the baked data and the web build,
using the prebuilt 1.0.2 release so it also runs in a browser.
