# Haven on Terrain3D (test only, not in the game)

Separate Godot 4.6 test project. The game (Godot 4.3) is not touched.

- `export_haven.gd` ran on a copy of the game's scripts in Godot 4.6 and wrote `haven_height.exr` and `haven_color.png`:
  the 5 km Haven tile (planet `solara_haven`) sampled from the game's own `Surface.sample`, 1025 x 1025 (about 4.9 m a pixel),
  heights -349 to +974 m.
- `haven.gd` / `haven.tscn` build a Terrain3D node (region 1024, vertex spacing 4.88 m), import those images, add an ice sky
  and fog, and save screenshots to `shots/`.
- Terrain3D comes from the owner's fork `houawanych-pixel/hov-terrain3d` (1.2.0-dev), built from source with
  `scons platform=linux target=editor`. To run: copy that fork's `project/addons` and `project/demo` folders here
  (the demo folder gives the ground textures), open in Godot 4.6, run.
