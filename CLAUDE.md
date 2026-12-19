# CLAUDE.md — rules for every Claude session on this repository

Underground Colony is developed by **two separate Claude accounts** (Account A and Account B),
often at different times, for the owner Conor. **This repository is the only shared memory.**
Nothing in your own conversation history, project memory or local files is visible to the other
account. If it is not committed and pushed here, it did not happen.

## 1. Start of every session (do this before any other work)

1. `git fetch --all --prune` and `git checkout main && git pull --ff-only`.
2. Read, in order:
   - `docs/STATUS.md` — where development stands and the exact next step.
   - `docs/ROADMAP.md` — the stages and their test gates.
   - The current stage file in `docs/stages/`.
   - `docs/decisions/README.md` — decided rules and open questions. Do not silently resolve an
     open decision; ask Conor or record a proposal.
3. Check open work on GitHub:
   - Open pull requests: `gh api "repos/{owner}/underground-colony/pulls?state=open"`.
   - Issues labelled `status: in-progress`:
     `gh api "repos/{owner}/underground-colony/issues?labels=status:%20in-progress&state=open"`.
4. If a Godot project exists under `game/`, run the tests (see `docs/architecture/README.md`)
   so you know the baseline before you change anything.

## 2. Claiming work

- Work only on issues in the **current stage milestone** unless Conor says otherwise.
- Claim an issue by adding the label `status: in-progress` and commenting
  `Claimed by Account A` (or B) with the branch name.
- Never pick up an issue the other account has claimed unless `docs/STATUS.md` or an issue
  comment explicitly hands it over.
- If you discover new work, open an issue for it rather than widening the current one.

## 3. While working

- One branch per issue: `stage-N/short-description` (e.g. `stage-1/central-ledger`).
- Commit small, coherent steps and **push at every working checkpoint**. Cloud containers are
  wiped; unpushed work is lost.
- Commit messages: imperative summary line, then body. Add the trailer `Account: A` or `Account: B`.
- Decisions made while working go in `docs/decisions/` in the same pull request (see
  `docs/decisions/README.md` for the format). Never change a Decided rule without Conor.
- `main` must always open in Godot and pass tests.

## 4. Finishing a piece of work

1. Tests pass locally and in GitHub Actions (once CI exists).
2. Update `docs/STATUS.md` (what changed, what is next, known problems, how to test).
3. Add a line to `docs/CHANGELOG.md`.
4. Append a row to `docs/SESSION_LOG.md`.
5. Open a pull request using the template; link the issue (`Closes #N`).
6. Merge policy (decision D-005): squash-merge your own PR once checks pass. Conor approves at
   **stage gates**, not per pull request.
7. Remove `status: in-progress` and close the issue (the PR does this with `Closes #N`).

## 5. Stopping mid-task

Push the branch anyway (WIP commits are fine on a branch). Then, in both `docs/STATUS.md`
(on the branch and summarised on the issue) write:
- what is done, what is half-done, the exact next step, and any trap you found.
Leave `status: in-progress` on the issue and say in a comment that it is paused and free to take.

## 6. Stage gates

When every issue in a stage milestone is closed:
1. Fill in the test checklist in the stage file and post it to Conor.
2. Conor tests on his phone (Samsung Galaxy S25 Ultra) and records the result in the stage file.
3. After Conor signs off, tag `stage-N-complete` on `main`, close the milestone, and set
   `docs/STATUS.md` to the next stage.

## 7. Ground rules from Conor

- The design reference is `docs/design/master-design-v1.0.pdf` (text copy alongside).
  Follow its labels: CONFIRMED and EXISTING WORKING DESIGN are rules; RECOMMENDATION is
  guidance; OPEN DECISION must not be silently decided.
- Build incrementally. Do not build ahead of the current stage.
- Conor supplies the artwork (47-piece terrain tile sets at 512 × 512 per tile, and more).
  Build around it; never recreate or replace it.
- No paid services (no paid Git LFS) without Conor's approval.
- Ask Conor before anything irreversible or outside this repository.
