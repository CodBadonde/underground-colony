# Stage 0 — Foundation

**Status:** In progress (handoff system done; Godot project not started)
**Milestone:** "Stage 0 — Foundation"

## Goal
A Godot project both accounts can open, test and export, with the first supplied terrain set
imported and autotiled, so tile size and rendering can be judged on Conor's phone.

## Scope
- [x] Repository handoff system (`CLAUDE.md`, STATUS, roadmap, decision register, templates).
- [ ] Godot project skeleton in `game/` (version per D-006), folder layout per `README.md`.
- [ ] Coding conventions and test instructions in `docs/architecture/README.md`.
- [ ] Unit test framework (e.g. GUT) with one passing test, runnable headless.
- [ ] GitHub Actions workflow running the tests headless on every push and pull request.
- [ ] Android export preset and instructions for installing a test build on the S25 Ultra.
- [ ] Import pipeline for one supplied 47-piece terrain set (512 px): folder conventions, import
      settings (mipmaps / downscaled copy), Godot TileSet terrain set-up.
- [ ] Autotiled test room: cells pick edge/corner tiles from their 8 neighbours (D-004).
- [ ] Tile-size test: camera zoom so ~10 tiles are visible vertically when zoomed out (D-003),
      in the orientation chosen in D-007; on-screen FPS and memory readout.

Out of scope: any gameplay system.

## Waiting on
- Conor: art sheet and the first terrain tile set; D-007 orientation; D-008 platforms.

## Test checklist for Conor (filled in when the stage is ready)
- [ ] Install the test build on the S25 Ultra.
- [ ] The test room shows the terrain with clean edges and corners (no seams or wrong tiles).
- [ ] Zoomed out, about 10 tiles fit vertically. Is that the right size? Try zooming in/out.
- [ ] Frame rate and memory shown on screen look stable.

## Results and sign-off
_To be filled in by Conor's test session._
