# Session log

Newest first. Every session appends one row before it ends, even if it was cut short.

| Date (UTC) | Account | Stage | What happened | Branch / PR | Next step left for the other account |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | A | 0 | Read the master design document; proposed stages and repo structure; created this repository's handoff system. | `main` | Godot project setup (stage 0 issues). Waiting on Conor for the art sheet. |
| 2026-12-19 | A | 0 | Built the first playtest Conor asked for (elevator start room, digging, building, oxygen generator, beds, toilets, oxygen trend). Added CI tests and the Android APK release workflow. | `stage-0/first-playtest` | Collect Conor's playtest feedback as issues; finish #6/#7. |
| 2026-12-19 | A | 0 | Applied Conor's first playtest feedback (G-041 to G-046). | `stage-0/playtest-feedback-1` | Collect round-1 feedback; confirm hop-down with Conor. |
| 2026-12-19 | A | 0→1 | Recorded Conor's stage 0 sign-off (tag push refused from cloud; pending), closed the milestone, moved #7 and #12-#14 to stage 1. | `main` | Write the stage 1 proposal (#9) for Conor. |
| 2026-12-19 | A | 1 | Wrote the stage 1 design-input proposal (#9). | `stage-1/design-inputs` | Wait for Conor's OK, then record decisions and open stage 1 issues. |
| 2026-12-19 | A | 1 | Recorded Conor's stage 1 answers; drafted base loop and art list; reach change logged as an issue. | `stage-1/record-decisions` | Get Conor's answers on `specs/base-loop.md` and O-051. |
| 2026-12-19 | A | 1 | Recorded G-057 to G-060 (body reach 3×4, no thirst, hand crank then coal, plant/harvest jobs); sent Conor the art list. | `stage-1/loop-answers` | Import Conor's art when it arrives; plan loop issues. |
| 2026-12-19 | A | 1 | Added Conor's art batch 2 (coal tiles, spring, pumps, tanks, generators, battery, mushrooms, wash station, food storage, icons) to `game/assets/`. | `stage-1/art-batch-2` | Wait for remaining art; then plan loop issues. |
| 2026-12-19 | A | 1 | Added art batch 3 (grill, hand crank, elevator frames, 9 characters); removed black backgrounds (`tools/remove_black_bg.py`). | `stage-1/art-batch-3` | Remaining art; then build the loop. |
| 2026-12-19 | A | 1 | Added UI panel, controls sheet and Survivor art; recorded G-061 to G-063 (details pop-ups, Delver stats screen, recruit 1 of 3). | `stage-1/info-panels-decisions` | Agree the next build plan with Conor. |
| 2026-12-19 | A | 1 | Added art batch 4: research bench (cut out) and 5 terrain sets. | `stage-1/art-batch-4` | Start step 1 once Conor OKs the 4-step plan. |
| 2026-12-19 | A | 1 | Built the whole base loop into one APK (v0.2.0): simulation, screens, saving. 69 tests. | `stage-1/base-loop` | Conor playtests v0.2.0. |
| 2026-12-20 | A | 2 | Stage 1 signed off; built research, smelting and the new start (v0.3.0); wrote coding conventions (#7). | `stage-2/research-and-furnace` | Conor playtests v0.3.0. |
| 2026-12-20 | A | 2 | Playtest round 3 fixes and requests (v0.4.0). 91 tests. | `stage-2/playtest-feedback-3` | Conor playtests v0.4.0; answer world plan. |
| 2026-12-20 | A | 2 | Playtest round 4 fixes plus all 6 extras (v0.5.0). 107 tests. | `stage-2/playtest-feedback-4` | Conor playtests v0.5.0. |
