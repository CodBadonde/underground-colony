# Stage 1 — core simulation: proposed answers to the open questions

**Status:** Confirmed by Conor 2026-12-19 and recorded as G-047 to G-056, **with these changes**:
- O-001: rates are **per game minute**, not per second (G-047).
- O-009: oxygen storage tanks (and upgrades) are needed to raise capacity (G-052).
- O-010: battery banks, plus a manual on/off switch per machine with a clear OFF marker (G-053).
- O-032: later move to **3 save slots** with new/load/delete (G-054).
- Reach changed to 3 × 3 (G-056); open detail O-051.
The decision register is the authority; this file keeps the reasoning.

Sources: master design §4, §5, App. B §6 and App. C (task assignment, needs), App. D (ledger),
plus what the playtest builds (D-013) already do.

---

## O-001 Tick length and rate convention

**Proposal**
- The simulation steps in fixed **0.1 game-second** ticks (what the playtest already does).
  At 2× or 4× it runs more ticks per real second; it never takes bigger steps.
- ~~One rate unit everywhere: per game second.~~ **Conor: per game minute** (e.g. oxygen
  generator +90/min), in data files and the HUD. "Tick" stays an internal detail so the tick length can change
  after stage 4 profiling without rebalancing anything.
- Update frequencies (design App. B §6): movement every tick; ledger production/consumption
  every 1 game second; needs every 5 game seconds; HUD trends every 5 real seconds (Conor's
  playtest request); UI text only when values change.

**Why:** per-second numbers are easy to read on the phone and survive a later tick change.

## O-002 Does the game pause while menus are open?

**Proposal**
- **Quick menus don't pause:** the build menu, inventory panel and tool modes. You stay in the flow.
- **Full-screen screens pause:** Delver details, research and (stage 5) the Shift Summary.
- The pause button always works, and you can still queue digs and builds while paused.

## O-003 Needs: fixed-rate drain or discrete events?

**Proposal: both, split by direction.**
- Need bars **drain at a fixed rate** (per game second, from data).
- Needs are **met by discrete events**: eat one meal (takes 1 meal from the ledger), one toilet
  visit, one wash, one sleep. Each event refills that bar by a set amount.
- Food is only taken from the ledger when a Delver actually eats, so the ledger shows a true
  consumption rate averaged over the last minute.
- Needs are frozen while a Delver sleeps and are checked at Shift start (design §4: deferred,
  not discarded).

## O-004 Need priority order

**Proposal** — each need has two thresholds from data:
- **"Soon"**: finish the current job, then go.
- **"Critical"**: drop the job now (it is kept and resumed afterwards if still valid, App. C1).

Order when more than one need is due: **Health → Toilet → Hunger → Hygiene → Rest**.
Rest is mainly the scheduled rest period (G-029, G-044); outside it a Delver only rests when the
rest bar is critical. If the facility or food is missing, the Delver shows a status icon and the
HUD shows a warning instead of the Delver waiting forever (App. C2).

## O-008 Tasking (minimal version)

**Proposal**
- One colony job queue, as now (dig, build, deconstruct). Each job gets a **priority 1–5**
  (default 3). Delvers take the highest priority job first, then the nearest reachable.
- **Skill preference:** when choosing between equal-priority jobs, a Delver prefers the job type
  that matches their best skill (Mining for digs, Construction for builds).
- **Up to 2 Delvers per job** by default (from data). The playtest let everyone pile onto one job;
  this spreads the work out but keeps G-025 (more workers = faster).
- **Direct assignment (optional):** tap a job, pick a Delver; that Delver does it next.
  Automatic picking stays the default, so there's no micromanagement (App. C1).
- **Interrupt and resume:** a need or rest interrupts a job; afterwards the Delver goes back to
  it if it's still valid.
- **Idle:** with nothing to do, Delvers wander a little near where they are, then stand.

## O-009 Oxygen: stored reserve, colony meter, or both?

**Proposal: both, as the playtest does.**
- Oxygen is a colony resource in the central ledger with a **capacity** (base amount, more from
  oxygen tanks later). The HUD meter shows the reserve, the ▲/▼ net rate and, when it is falling,
  the time until it runs out (design §5).
- No gas simulation per tile (design §5, first release).
- Each Delver uses oxygen at a fixed rate. **Below 25%** the HUD warns. **At 0** Delvers work
  slowly and lose health over time. There is no death in stage 1; failure rules come with
  balancing (design: warnings and recovery before death).

## O-010 Electricity: storable or not?

**Proposal: generation and consumption balance every game second, and batteries store the surplus.**
- Generators add power/s; buildings that need power use power/s.
- Surplus charges **batteries** (stored charge with a capacity). With no batteries the surplus is lost.
- A deficit draws from batteries. When they're empty, powered buildings **brown out**: they stop,
  starting with the lowest priority, and show a "no power" icon.
- Stage 1 builds the ledger maths and tests for this. The actual generator and battery buildings
  come in stage 2 (design: Small Battery is an early unlock).

## O-032 Save skeleton (stage 1 scope only)

**Proposal**
- **One local save slot**, JSON with a `schema_version` and a migration step for each version change.
- **Atomic write:** write to a temporary file, then rename it over the old save, so a crash
  can't corrupt the only save.
- Saves at **every Shift end**, when the app goes to the background or closes (Android), and
  from a manual save button.
- Contents: world seed and generator version, changed tiles only, ladders, buildings, jobs,
  ledger, Delvers (position, needs, skills, XP, current job), Shift clock, UTC timestamp.
- Not yet: multiple slots, cloud sync, offline catch-up (stage 6).

## O-045 Accessibility basics in the HUD

**Proposal**
- Touch targets at least 48 dp. The current 88 px buttons are fine.
- Text at least 22 px at the 1280 × 720 base size, with a dark outline or panel behind it.
- Never rely on colour alone: trends use ▲/▼ plus the number, and warnings use an icon plus text.
  Aptitude gets a written label next to its colour swatch (design §3).
- Later (stage 9): text size setting, colour-blind palette check, reduce-motion option.

---

## What stage 1 then builds (from `docs/stages/stage-01-core-simulation.md`)
1. Game-time model, rate convention, pause and speeds (O-001, O-002).
2. Ledger with rates, capacity, net rate and time-to-empty (D1), including the electricity balance (O-010).
3. Skills, aptitudes, archetypes as data; XP and level maths with tests against the design tables.
4. Delvers with needs, thresholds, priorities, interrupt and resume (O-003, O-004).
5. Job priorities, skill preference, worker cap, direct assignment (O-008).
6. Save/load skeleton (O-032).
7. HUD updates: time-to-empty, warnings, Delver status icons (O-009, O-045).
8. Carried over: #7 coding conventions, playtest fixes #12–#14.
