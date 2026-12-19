# Architecture and conventions

_Filled in during stage 0. Keep this file current: it is how the other account learns how the
code fits together._

## Engine and tools
- Godot version: **4.8 stable** (D-006). Download: `https://github.com/godotengine/godot/releases/download/4.8-stable/`.
- Language: GDScript (D-009, proposed).
- Tests: plain GDScript runner, no add-on. From the repository root:
  `godot --headless --path game --import` once, then
  `godot --headless --path game --script res://tests/run_tests.gd` (prints `Tests: N passed, M failed`, exit code 1 on failure).
- CI: `.github/workflows/tests.yml` runs the tests and a 300-frame headless start of the main scene on every push.
  `.github/workflows/android.yml` exports a debug APK on every push to `main` and publishes it as the
  GitHub pre-release **playtest** (Conor downloads `underground-colony.apk` from there).
- Android signing: debug only, with the committed debug keystore `tools/android/debug.keystore`
  (password `android`, alias `androiddebugkey`). Keeping one key lets new builds install over old ones.
  Never use it for a store release.

## Principles (from the master design document)
- **Simulation separate from presentation** (D-012). `game/scripts/sim/` is plain GDScript with no
  scene, node or rendering dependencies. The same code runs live play, offline catch-up and
  headless tests. Unloaded chunks and away Delvers progress without sprites.
- **Different update frequencies per system** (App. B §6): rendering every frame; core tick
  ~0.1–0.25 s (to be profiled); resources every game second; needs every 5 game seconds; trend
  display every 2–3 s; UI on change. Event-driven recalculation where practical.
- **Content as data.** Skills, aptitudes, archetypes, resources, buildings, recipes and research
  live in `game/data/`, not in code.
- **Deterministic world.** Same seed + generator version → same world. Save only changes from
  the generated baseline.
- **Versioned saves** with explicit migrations and atomic writes; UTC timestamps.

## Folder layout
See the repository `README.md`.

## Coding conventions
_To be written in stage 0 (naming, signals vs. event bus, autoload list, file size limits)._

## Code map (first playtest, D-013)
- `game/data/*.json` — all tunable numbers: materials, costs, build/dig times, oxygen rates, shift
  length, start inventory (`game_rules.json`); building footprints, draw sizes and costs (`buildings.json`);
  47-blob mask → sheet cell (`tileset_layout.json`).
- `game/scripts/sim/ledger.gd` — central ledger (G-013). "basic" cost pays from dirt, then stone.
- `game/scripts/sim/sim_world.gd` — grid, world generation (start room with the elevator), walking
  (floors, 1-tile gap jumps, ladders, no falling), job queue (dig, build, deconstruct, cancel/refund,
  dig/build safety, 5×5 reach), buildings producing/consuming, Delver needs (toilet, shift rest, beds).
- `game/scripts/view/` — terrain TileMapLayer, buildings/ladders/job markers, Delvers (code-driven
  bounce/lean/squash, smoke while working, sleeping pose), touch camera (pan, pinch, min zoom = 10 tiles tall).
- `game/scripts/ui/hud.gd` — resources bar, oxygen meter with trend (sampled every 5 s, per game second),
  tool buttons, build menu, inventory, speed buttons, "can't reach" alert.
- `game/scripts/main.gd` — wires it together; fixed 0.1 s simulation sub-steps × speed.

## Art pipeline
Source art stays untouched in `game/assets/` (Godot ignores it via `.gdignore`). Run
`python3 tools/make_runtime_art.py` to rebuild `game/art/` (downscaled runtime copies: tiles at
256 px, characters 384 px tall, buildings fitted to their draw box). Commit both. Tile and object
sizes: see `docs/design/specs/terrain-tilesets.md` and `art-assets.md` (floor inset 51 px at 256 px).
