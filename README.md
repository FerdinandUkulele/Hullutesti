# Big Bayou Boat (Godot remake)

Ferry cargo through a misty bayou on an old paddle steamer: find crates, barrels,
driftwood and the fort's lost gold, load them onto the boat (by hand or with the dock
winch), and sell them at the harbor market.

This is a **Godot 4.5** remake of the 2019 Unity demo *Big Bayou Boat*. The original
project folder was lost, so the map, models, textures and sounds were recovered from
the shipped Windows build, and the gameplay was rebuilt from the decompiled scripts.

## Running it

1. Install [Godot 4.5](https://godotengine.org/download) (the standard build, not .NET).
2. Open Godot, choose **Import**, and pick this folder's `project.godot`.
3. The first time it opens, Godot imports the models and sounds. That takes a minute.
4. Press **F5** (Run Project).

## Controls

Keyboard + mouse and any Xbox-style controller both work. You can switch between them
at any time, and the on-screen prompts follow whichever you last touched.

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | W A S D | Left stick |
| Look | Mouse | Right stick |
| Jump | Space | A |
| Sprint | Shift | L3 (click left stick) |
| Use / board boat / operate winch / open chest | E | Y |
| Leave boat or winch | Q (or E) | B (or Y) |
| Pick up / drop | F or left mouse | X |
| Throw | G or right mouse | RB |
| **Boat:** throttle / reverse | W / S | RT / LT (or left stick) |
| **Boat:** steer | A / D | Left stick |
| **Boat:** chase / wheelhouse camera | C | View |
| **Winch:** swing arm | A / D | Left stick |
| **Winch:** raise / lower hook | W / S | RT / LT (or left stick) |
| **Winch:** grab / release with hook | F or left mouse | X |
| Pause | Esc | Menu (Start) |
| Show / hide controls | F1 | — |

All bindings live in [`scripts/autoload/controls.gd`](scripts/autoload/controls.gd),
so they're easy to change.

## How it plays

* You start on the northeast shore next to the riverboat.
* Cargo is scattered around the bayou. The harbor market (southwest, marked with a beam
  of light) pays: crate $100, supply box $60, barrel $150, driftwood $40, fort gold $1000.
* Anything left inside the market zone for a moment is sold, including cargo still on
  the boat's deck, so you can simply park in it.
* Light cargo floats. Heavy cargo is easier to load with the dock winch in the middle of
  the bayou.
* The treasure chest is in the hilltop fort. Opening it wakes the spirits and drops a
  bag of gold you have to carry back down.

## What changed from the 2019 demo

* **Controls:** the demo needed a custom twin-stick controller (one stick per paddle
  wheel). The remake uses WASD + mouse or a standard gamepad with throttle and rudder.
* **Delivery loop finished:** the demo's `ScoreManager` showed "Money 0" but never paid
  out. The harbor market now buys cargo.
* **Physics:** the boat floats on real buoyancy points instead of a scripted bob, and
  cargo floats or sinks depending on what it is made of.
* **New:** chase camera, gold bag from the treasure chest, prompts that adapt to the
  input device, pause menu, auto-pause when the window loses focus.

## Project layout

```
project.godot
scenes/              main_menu.tscn, game.tscn (both build their contents in code)
scripts/
  autoload/          controls.gd (input map), game_state.gd (money, cargo values)
  world/             world_builder.gd: terrain, scenery, trees, water, lights, sounds
  player/            first-person player, carrying
  vehicles/          boat, dock winch, orbit camera
  cargo/             cargo physics, treasure chest, harbor market
  ui/                HUD, pause menu, main menu
shaders/water.gdshader
assets/              recovered models (.glb), terrain, audio (.ogg), menu art
data/level.json      object positions, lights, sounds etc. from the original scene
tools/export_level.py  the converter that produced assets/ and data/ from the Unity build
docs/original-unity-scripts/  the 2019 team's own C# scripts and instruction screens
```

## Regenerating the assets from the Unity build

`tools/export_level.py` reads the original `Big Bayou Boat_Data` folder with
[UnityPy](https://github.com/K0lb3/UnityPy) and writes glTF models, terrain heightmaps
and `level.json`:

```bash
pip install UnityPy numpy pillow
python tools/export_level.py "path/to/Big Bayou Boat_Data" out/
```

Then copy `out/level/level.glb`, `out/props/*.glb`, `out/trees/*.glb`,
`out/terrain/terrain.glb`, `out/terrain/*.bin` and `out/level.json` into `assets/` and
`data/`. Audio was converted to Ogg Vorbis with ffmpeg.

## Exporting

`export_presets.cfg` already includes the non-resource files the game reads at runtime
(`data/*.json`, `assets/terrain/*.bin`). Install the export templates from
**Editor → Manage Export Templates** and use **Project → Export**.

## Asset notes

See [ASSETS.md](ASSETS.md). Some recovered assets may come from third-party packs, so
check them before publishing the game anywhere.
