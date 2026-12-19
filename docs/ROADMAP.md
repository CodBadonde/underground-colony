# Roadmap

Ten stages. Each ends with a build Conor tests on his phone before the next stage starts
(see "Stage gates" in `CLAUDE.md`). Stages 1–6 together are the **first vertical slice**: the
smallest complete colony loop described in master design §2. Stages 7–9 grow it into the full
game. Each stage is a GitHub Milestone; each stage has a file in `docs/stages/` once it starts.

Mapping to the master design document's own roadmap (§16) is shown as "doc M#". The two
departures are recorded as D-010.

| Stage | Name | Builds | Done when (test gate) | Design inputs needed first |
| --- | --- | --- | --- | --- |
| 0 | Foundation | Godot project, folder layout, conventions, headless tests in GitHub Actions, Android test export, import pipeline for one supplied terrain set, autotile test room, tile-size test. | Project opens cleanly for both accounts; tests run on every push; an autotiled test room runs on Conor's S25 Ultra with ~10 tiles visible vertically when zoomed out (D-003). | D-006 Godot version, art sheet + first tile set. (Landscape, Android only: D-007, D-008.) |
| 1 | Core simulation (doc M1) | Tick and game-time model; Shift clock with 1×/2×/4×; central ledger with rates, capacity and reservations; one Delver with skills, XP and aptitudes from data; needs with interrupt and resume; task assignment; touch pan/zoom in a hand-built room; versioned save of all of it. | A small colony loop runs stably; rates and shortages read clearly; state survives save, close and reload. | O-001 to O-005, O-008 to O-010, O-032 (skeleton only). |
| 2 | Mining, construction and research (doc M2) | Digging terrain and deposits; building placement incl. on deposits/veins; a few Stage 1 buildings (oxygen generator, water extractor, generator, grill, grow bed, sleeping quarters, toilet, research desk, smelting furnace); operating states; one research branch; recipes. | The player can mine, build, research and produce a processed resource. | O-011 starting scenario; building and recipe entries for those buildings; O-017. |
| 3 | Seeded world and chunk streaming (doc M3) | Macro-first generation of strata, caves, deposits and entrances; controlled starter area; chunk load/unload radii with hysteresis; save only changes from generated baseline; fog and reveal. | Same seed + generator version always rebuilds the same world; the map streams without loading all detail. | World-generation spec (O-019 to O-023). |
| 4 | Mobile camera, performance and overview map (doc M4) | Zoom limits, LOD, culling, atlases; regional view and abstract overview map; on-device profiling to set chunk size, tick rate and active radius. | The S25 Ultra handles a representative colony and the overview map smoothly. | O-024 overview map wireframe. |
| 5 | Shift loop and recruitment (part of doc M6) | Rest period and sleep; deferred needs at Shift start; Shift Summary; mandatory starting choice of 1 of 3; recruitment every fifth Shift; autosave at Shift boundaries. | Several full Shifts play start to finish with summaries and one recruitment offer. | O-006, O-007, O-018, O-033. |
| 6 | Expeditions and offline catch-up (doc M5) | Solo expeditions with deterministic seeded outcomes shaped by Exploration; bounded offline catch-up; return summary. | Closing and reopening the app gives consistent, fair, understandable outcomes. **First vertical slice complete.** | Expedition/offline spec (O-025 to O-031, O-034). |
| 7 | Content expansion (doc M7) | Building database, research tree and recipe database as data; all twelve archetypes; Stage 2–5 buildings; hazards; balance simulations. | Content adds variety without destabilising the core loop. | Building DB, research tree, recipe DB; O-012 to O-015, O-041, O-044. |
| 8 | Story and elevator (part of doc M7) | Opening sequence, notes, elevator messages and deliveries, trade requests, clue placement, override endgame. | The story can be played from awakening to the surface reveal. | Elevator/event logic doc; O-016, O-035 to O-040. |
| 9 | Polish and release (doc M8) | Tutorial, accessibility, UI and art pass, crash recovery, device testing, store builds. | A new player can learn the loop; performance and save reliability meet targets. | O-042, O-043, O-045. |

## Rules

- Do not build ahead of the current stage. Ideas for later stages become issues in that stage's milestone.
- Quantities and rates in the design document are placeholders until balanced (stage 7).
- Follow-on design documents (building database, research tree, recipe database, world-generation
  spec, expedition/offline spec, save spec, UI wireframes) go in `docs/design/specs/` and are
  tracked as `type: design-input` issues in the stage that needs them.
