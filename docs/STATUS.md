# Status — the handoff note

**Read this first, update it last.** Overwrite the sections below at the end of every session;
git history keeps the old versions.

_Last updated: 2026-12-19 by Account A_

## Current stage

**Stage 1 — Core simulation** (milestone "Stage 1 — Core simulation"). Stage 0 signed off by
Conor 2026-12-19. Tag `stage-0-complete` not yet created: tag pushes are refused from the cloud environment; create it on commit fcbb1d9 (the sign-off commit) from a machine that can push tags. See `docs/stages/stage-01-core-simulation.md`.

## State of the repository

- Godot 4.8 project in `game/` (landscape, ~10 tiles tall at minimum zoom). See `docs/architecture/README.md` for the code map.
- First playtest: start room with the elevator, Miner and Builder, mud/copper/algae terrain using
  Conor's tile sets, digging (tap to queue, tap again to cancel), building ladders, floors, beds,
  toilets and an oxygen generator (needs algae; raises oxygen), shift rest with sleep in beds or on
  the floor, toilet visits, can't-reach alert, oxygen meter with ▲/▼ trend refreshed every 5 s.
- Playtest feedback round 1 applied (G-041 to G-046): 2-tile headroom, jump up/hop down one tile,
  facing the work, rest after toilet, build over natural ground, planned-map can't-reach alert,
  placeholder dig/build sounds.
- 44 headless tests pass. CI workflows: tests on every push; Android debug APK published to the
  GitHub pre-release "playtest" on every push to `main`.

## Work in progress

| Issue | Branch | Account | State |
| --- | --- | --- | --- |
| — | — | — | Nothing in progress |

## Exact next step

1. Conor confirmed the stage 1 answers (G-047 to G-056; rates per game minute; reach 3 × 3).
   **He asked to pause building** while the base game loop is designed and he makes art:
   see `docs/design/specs/base-loop.md` (answers recorded as G-057 to G-060). **Art batches 2 and 3 received** (see `specs/art-assets.md`): base-loop machines, grill,
   hand crank, elevator door frames, all 12 archetype characters, UI panel frame and controls sheet,
   research bench, terrain sets for iron, silver, fossil (lime), sand and a rare mineral, backgrounds removed. Still missing:
   grill off, off/working states for the pumps and water-oxygen generator. Next step when it arrives: import it, then plan stage 1/2 issues around the loop.
2. Then stage 1 issues, plus #7 conventions and playtest fixes #12-#14 (moved from stage 0).
   Open question: Conor to confirm hop-down (G-041).
2. Open stage 0 items not covered: #6 tile-size test sign-off on the phone, #7 coding conventions
   (write them into `docs/architecture/README.md`).
3. Then stage 1 (#9 design inputs) properly, replacing D-013 placeholder numbers.

## Waiting on Conor

- Playtest feedback from his phone (sizes, feel, speed, oxygen numbers).

## Known problems

- Open from Conor's round-2 playtest (fix in a later update, his call): #12 no jump up into a dug 2-high step,
  #13 no gap jump over a ladder, #14 oxygen generator/toilet art overhangs its floor.
- Numbers are placeholders (oxygen use 0.25/s per Delver, generator +1.5/s using 0.1 algae/s).
- Tiles out of 5×5 reach (even after planned work) show the can't-reach alert; Delvers don't plan their own ladders.
- Both Delvers usually work the same job together (allowed by G-025, but may look odd).
- Sounds are synthesized placeholders.
- No saving yet: closing the app restarts the world.
- Only one Android key (debug). Fine for playtests.

## How to test the current build

- Phone: open the GitHub release "playtest" and install `underground-colony.apk` (allow installs from the browser when asked).
- Desktop: open `game/project.godot` in Godot 4.8 and press Play (mouse acts as touch).
- Tests: see `docs/architecture/README.md`.

## Which account am I?

The account that set up this repository on 2026-12-19 is **Account A** (Conor calls it his
"second account"); the other is **Account B**. If unsure, ask Conor and record the answer in `docs/SESSION_LOG.md`.
