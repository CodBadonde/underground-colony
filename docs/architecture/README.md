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
- `game/data/archetypes.json` — 9 skills, aptitudes (XP multipliers and colours), XP per activity, 12 archetype starting profiles, recruit names.
- `game/scripts/sim/ledger.gd` — central ledger (G-013). "basic" cost pays from dirt, then stone. Capacity = base + storage buildings; made/used per game minute (only tracked production counts as "made").
- `game/scripts/sim/skills.gd` — XP curve (25 + 8L + 0.8L²), work speed by level, starting skills.
- `game/scripts/sim/sim_world.gd` — grid, world generation (start room, elevator, springs, ores),
  walking (jump up/hop down one tile, gap jumps incl. over ladders, ladders, no falling), jobs
  (dig, build, deconstruct, auto operate/plant/harvest, priority 1-5, 3×4 reach), machines
  (inputs/outputs per minute, operators, storage-full and power hysteresis, on/off), crops, needs
  (priority order, urgent interrupts with resume), Shift timing, summary and recruits, `to_save()`/`from_save()`.
- `game/scripts/view/` — terrain TileMapLayer; world_view (springs, ladders, job markers and priority badges,
  building sprites with animation frames, crops, OFF marker, selection); Delvers (code-driven motion,
  smoke and sounds for dig/build/plant/harvest, eating, collapsed, sleeping); touch camera.
- `game/scripts/ui/` — `ui_kit.gd` (control helpers), `hud.gd` (oxygen/power/water bars with per-minute
  rates, resources, Shift clock, warnings, Delver portraits, tools, build menu by category, speed),
  `info_panel.gd` (quick building/job/inventory pop-ups, never pause), `screens.gd` (Delver stats,
  Shift Summary with recruits, menu — on the panel frame, pause the game).
- `game/scripts/main.gd` — wires it together; fixed 0.1 s simulation sub-steps × speed; tap routing;
  saving to `user://colony.save` (temp file then rename, previous kept as `.bak`; autosave after the
  Shift Summary, on app pause/close/focus loss, from the menu; loaded on start).

## Art pipeline
Source art stays untouched in `game/assets/` (Godot ignores it via `.gdignore`). Run
`python3 tools/make_runtime_art.py` to rebuild `game/art/` (downscaled runtime copies: tiles at
256 px, characters 384 px tall, buildings fitted to their draw box). Commit both. Tile and object
sizes: see `docs/design/specs/terrain-tilesets.md` and `art-assets.md` (floor inset 51 px at 256 px).
