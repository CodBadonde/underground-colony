# Stage 0 — Foundation

**Status:** Complete — signed off by Conor 2026-12-19 (tag `stage-0-complete` pending, see STATUS)
**Milestone:** "Stage 0 — Foundation"

## Goal
A Godot project both accounts can open, test and export, with the first supplied terrain set
imported and autotiled, so tile size and rendering can be judged on Conor's phone.

## Scope
- [x] Repository handoff system (`CLAUDE.md`, STATUS, roadmap, decision register, templates).
- [x] Godot project skeleton in `game/` (version per D-006), folder layout per `README.md`.
- [ ] Coding conventions and test instructions in `docs/architecture/README.md`.
- [x] Unit test framework (e.g. GUT) with one passing test, runnable headless.
- [x] GitHub Actions workflow running the tests headless on every push and pull request.
- [x] Android export preset and instructions for installing a test build on the S25 Ultra.
- [x] Import pipeline for one supplied 47-piece terrain set (512 px): folder conventions, import
      settings (mipmaps / downscaled copy), Godot TileSet terrain set-up.
- [x] Autotiled test room: cells pick edge/corner tiles from their 8 neighbours (D-004).
- [x] Tile-size test: camera zoom so ~10 tiles are visible vertically when zoomed out (D-003),
      in landscape (D-007); on-screen FPS and memory readout.

Out of scope: any gameplay system. (Conor asked for an early playtest slice anyway: D-013.)

Not done in stage 0, moved to stage 1: coding conventions (#7); on-screen FPS/memory readout
(stage 4 does on-device profiling); playtest fixes #12-#14.

## Waiting on
- Nothing.

## Test checklist for Conor (filled in when the stage is ready)
- [x] Install the test build on the S25 Ultra (APK from the GitHub "playtest" release).
- [x] The test room shows the terrain with clean edges and corners (no seams or wrong tiles).
- [x] Zoomed out, about 10 tiles fit vertically. Conor: "looks quite good. I'm quite happy."
- [ ] Frame rate and memory shown on screen — not built; moved to stage 4 profiling.

## Results and sign-off
Conor played two playtest builds on his S25 Ultra on 2026-12-19 (PRs #10, #11) and gave
feedback (G-041 to G-046; open bugs #12-#14, to be fixed in later updates at his request).
Sign-off, 2026-12-19: "Yeah, I think stage 0 is probably done now." 
