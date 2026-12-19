# Architecture and conventions

_Filled in during stage 0. Keep this file current: it is how the other account learns how the
code fits together._

## Engine and tools
- Godot version: _pending D-006 — pin the exact version here._
- Language: GDScript (D-009, proposed).
- Tests: _framework and the exact headless command go here._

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
