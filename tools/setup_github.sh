#!/usr/bin/env bash
# Creates the standard labels and one milestone per stage. Safe to re-run (existing ones are skipped).
# Usage: tools/setup_github.sh OWNER/REPO
set -u
repo="${1:?usage: setup_github.sh OWNER/REPO}"

label() { gh api "repos/$repo/labels" -f name="$1" -f color="$2" -f description="$3" >/dev/null 2>&1 \
  && echo "label: $1" || echo "label exists or failed: $1"; }
for n in 0 1 2 3 4 5 6 7 8 9; do label "stage-$n" "c5def5" "Work for stage $n"; done
label "type: feature"       "1d76db" "New functionality"
label "type: bug"           "d73a4a" "Something broken"
label "type: design-input"  "5319e7" "Spec or data a stage needs first"
label "type: decision"      "fbca04" "A question to answer; see docs/decisions"
label "type: chore"         "cfd3d7" "Tooling, docs, housekeeping"
label "status: in-progress" "0e8a16" "Claimed by an account; see issue comments"
label "status: blocked"     "b60205" "Cannot proceed; reason in comments"
label "status: needs-conor" "e99695" "Waiting on Conor"

milestone() { gh api "repos/$repo/milestones" -f title="$1" -f description="$2" >/dev/null 2>&1 \
  && echo "milestone: $1" || echo "milestone exists or failed: $1"; }
milestone "Stage 0 — Foundation" "Godot project, tests, CI, Android export, terrain import and tile-size test."
milestone "Stage 1 — Core simulation" "Time, Shift clock, ledger, one Delver, needs, tasks, save skeleton."
milestone "Stage 2 — Mining, construction and research" "Digging, building placement, Stage 1 buildings, one research branch, recipes."
milestone "Stage 3 — Seeded world and chunk streaming" "Deterministic generation, chunks, baseline deltas, fog."
milestone "Stage 4 — Mobile camera, performance and overview map" "LOD, culling, overview map, on-device profiling."
milestone "Stage 5 — Shift loop and recruitment" "Rest, Shift Summary, starting choice, recruitment, autosave."
milestone "Stage 6 — Expeditions and offline catch-up" "Solo expeditions, offline catch-up, return summary. Vertical slice."
milestone "Stage 7 — Content expansion" "Building, research and recipe databases; archetypes; balance."
milestone "Stage 8 — Story and elevator" "Narrative, elevator events, trade, endgame."
milestone "Stage 9 — Polish and release" "Tutorial, accessibility, QA, store builds."
