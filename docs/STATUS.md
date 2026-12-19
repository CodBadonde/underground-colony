# Status — the handoff note

**Read this first, update it last.** Overwrite the sections below at the end of every session;
git history keeps the old versions.

_Last updated: 2026-12-19 by Account A_

## Current stage

**Stage 1 — Core simulation** (milestone "Stage 1 — Core simulation"). Stage 0 signed off by
Conor 2026-12-19. Tag `stage-0-complete` not yet created: tag pushes are refused from the cloud environment; create it on commit fcbb1d9 (the sign-off commit) from a machine that can push tags. See `docs/stages/stage-01-core-simulation.md`.

## State of the repository

- Godot 4.8 project in `game/` (landscape, ~10 tiles tall at minimum zoom). See `docs/architecture/README.md` for the code map.
- **Base loop playtest (v0.2.0, PR "Stage 1: base loop playtest")** — Conor's 4-step plan built in one APK:
  1. Fixes #12 (jump up into a dug 2-high step), #13 (gap jump over a ladder), #14 (art never wider
     than its footprint), #16 (reach 3 wide × 4 tall, whole body), all rates shown per game minute.
  2. All 12 archetypes with 9 skills, aptitudes (XP speed) and XP from work; needs health, toilet,
     hunger, washing, sleep in that priority; tap a Delver (or its portrait on the left) for the stats
     screen (skill rows coloured by aptitude with a text label, needs bars).
  3. Machines: hand crank (operator) and coal generator, battery bank, spring + hand pump (operator) +
     water tank, algae and water oxygen generators + oxygen tank, grow beds (plant/harvest), grill
     (operator), food storage, wash station, on/off switch with OFF marker. Tap a building for its
     status, uses/makes per minute, switch and remove. Tap a queued job for priority (1-5) and cancel.
  4. Shift Summary on Conor's panel frame at each rest; every 5th Shift pick 1 of 3 recruits (or none).
     One save slot: autosave after the summary, on leaving the app, and from the menu (☰). New colony from the menu.
  - Quick pop-ups (build menu, building/job/inventory) don't pause; full-screen screens do (G-048).
- 69 headless tests pass. CI: tests on every push; Android debug APK published to the "playtest" pre-release on every push to `main`.

## Work in progress

| Issue | Branch | Account | State |
| --- | --- | --- | --- |
| — | — | — | Nothing in progress |

## Exact next step

1. Wait for Conor's playtest of v0.2.0 on his phone, then turn feedback into issues.
2. Open stage-1 leftovers: #6 tile-size sign-off on the phone, #7 coding conventions (write them into
   `docs/architecture/README.md`), tag `stage-0-complete` on fcbb1d9 from a machine that can push tags.
3. Then the stage 1 test gate (`docs/stages/stage-01-core-simulation.md`).

## Waiting on Conor

- Playtest feedback on v0.2.0 (balance numbers are placeholders: D-013).
- Art still missing: grill off state, off/working states for pumps and the water oxygen generator,
  resource icons for iron ore, silver ore, lime, sand, rare mineral (inventory shows text only).

## Known problems

- All numbers are placeholders (game_rules.json, buildings.json, archetypes.json).
- No oxygen means Delvers lose health and collapse; they only recover once oxygen returns.
- Delvers don't plan their own ladders; jobs out of reach show the can't-reach alert.
- Direct job-to-Delver assignment not built (Delvers pick by priority, distance and skill).
- Sounds are synthesized placeholders. Only one Android key (debug).
- Save format: `user://colony.save` (var_to_str of `SimWorld.to_save()`, version 1), `.bak` kept.

## How to test the current build

- Phone: open the GitHub release "playtest" and install `underground-colony.apk` (allow installs from the browser when asked).
- Desktop: open `game/project.godot` in Godot 4.8 and press Play (mouse acts as touch).
- Tests: see `docs/architecture/README.md`.

## Which account am I?

The account that set up this repository on 2026-12-19 is **Account A** (Conor calls it his
"second account"); the other is **Account B**. If unsure, ask Conor and record the answer in `docs/SESSION_LOG.md`.
