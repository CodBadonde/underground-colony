# Decision register

The single list of what has been decided and what is still open. Both Claude accounts read
this at the start of every session.

## Rules

- **Status values:** `Decided` (a rule; change only with Conor), `Provisional` (in use until
  Conor confirms or changes it), `Proposed` (a recommendation awaiting Conor), `Open` (not
  decided; do not silently resolve), `Superseded` (replaced; keep the row, point to the new ID).
- Decisions with real reasoning get their own file, `D-NNN-short-title.md`, using
  [`TEMPLATE.md`](TEMPLATE.md). Simple ones live only in this table.
- When an open question is resolved, change its row to `Decided`, add who decided and when,
  and move it into the project or design table if it becomes a standing rule.
- Every change to this file goes through a commit whose message says who decided it.
- "Blocks" = the earliest stage that needs the answer (see `docs/ROADMAP.md`).

## Project and technical decisions

| ID | Decision | Status | Decided by / date | Notes |
| --- | --- | --- | --- | --- |
| D-001 | This GitHub repository is the single source of truth for code, assets, docs, progress, decisions and tasks. Two Claude accounts hand off through it; no reliance on chat history or Claude memory. | Decided | Conor, 2026-12-19 | See `CLAUDE.md`. |
| D-002 | No paid Git LFS for now. Art is committed as normal git files, only the sets and sheets in use. Revisit if repository size approaches GitHub's limits. | Decided | Conor, 2026-12-19 | Keep source PNGs; avoid committing generated/exported copies. |
| D-003 | First tile-size test target: when zoomed out, about **10 tiles visible vertically** on Conor's Samsung Galaxy S25 Ultra (3120 × 1440 screen). Final on-screen tile size is chosen only after that test. | Superseded by G-068 (20 tiles high, Conor 2026-12-20) | Conor, 2026-12-19; approved after viewing a 144 px mock-up on the S25 Ultra | Landscape (D-007): 10 tiles high ≈ 144 px/tile on screen. Supplied tiles are 512 px, so import downscaled copies or mipmaps. |
| D-004 | Terrain uses the supplied 47-piece tile sets (512 × 512 per tile), one set per material. Each cell picks its edge/corner tile from its 8 neighbours (blob / Godot "match corners and sides" autotiling). | Decided | Conor, 2026-12-19 | Never recreate supplied art. Art sheet to follow from Conor. |
| D-005 | Merge policy: Claude squash-merges its own pull requests once checks pass; Conor approves at stage gates, not per pull request. Every merge must leave the change visible to the other account: code on `main`, plus `docs/STATUS.md`, `docs/CHANGELOG.md` and `docs/SESSION_LOG.md` updated in the same pull request. | Decided | Conor, 2026-12-19 | Issue #8. |
| D-006 | Godot version: **4.8 stable** (latest stable on 2026-12-19, checked on the GitHub releases page), pinned in `docs/architecture/README.md` and the CI workflows. | Decided | Rule approved with the plan; version checked by Account A, 2026-12-19 | Upgrading needs a new decision row. |
| D-007 | Screen orientation during play: **landscape**. | Decided | Conor, 2026-12-19 | With D-003 this gives ~144 px per tile on screen (1440 px ÷ 10) at minimum zoom. |
| D-008 | Target platform: **Android only** for now (Conor tests on a Samsung Galaxy S25 Ultra). iOS may be revisited later. | Decided | Conor, 2026-12-19 | |
| D-009 | Scripting language: GDScript (C# mobile export has lagged in Godot 4). | Proposed | — | Confirm against current Godot release at stage 0. |
| D-010 | Development order: stages 0–9 as in `docs/ROADMAP.md`, including a versioned save skeleton from stage 1 and the Shift Summary before offline catch-up. | Proposed | Plan shared 2026-12-19 | Departs from design doc §16 order in those two points. |
| D-011 | The master design document (PDF + text copy) is kept in `docs/design/`. | Decided | Conor, 2026-12-19 | All information shared via GitHub docs. |
| D-012 | Simulation code (`game/scripts/sim/`) has no scene or rendering dependencies, so it runs live, in offline catch-up and in headless tests. | Proposed | — | Design doc §8, §11 require simulation separate from visuals. |
| D-013 | First playtest build bundles stage 0 with a small slice of stages 1–2 (ledger, digging, building, oxygen generator, beds, toilets, shift rest) so Conor can try the core loop early. Values in `game/data/` are placeholders. | Decided | Conor, 2026-12-19 | Stage files still apply; later stages replace these placeholders properly. |

## Design rules already decided (from the master design document)

Source labels: CONFIRMED or EXISTING WORKING DESIGN in the master document (§ numbers),
Appendix A part N, Appendix B.

| ID | Rule | Source |
| --- | --- | --- |
| G-001 | Nine skills: Mining, Construction, Farming, Research, Machinery, Cooking, Medicine, Animal Care, Exploration. No extra skill per machine category. | §3, App. A B2, N |
| G-002 | Aptitudes (permanent, XP only): Exceptional 1.50×, Talented 1.25×, Average 1.00×, Untalented 0.75×, Poor 0.50×. Colours deep green, light green, yellow, orange, red, always with a text label/icon. Store stable IDs, not colour names. | §3, App. A B3, L |
| G-003 | Skill levels start 1–10, max 50, no decay. Total XP is the source of truth; level is derived. | §3, App. A B1, B4, L |
| G-004 | XP to advance from level L: `25 + 8L + 0.8L²`, fractional XP kept internally. XP only on successful completion. | §3, App. A B4, B5 |
| G-005 | Work speed `1 + 0.03(L − 1)` (100% at 1, 247% at 50). Aptitude does not affect speed. | §3, App. A B6 |
| G-006 | Twelve archetypes (Miner, Builder, Farmer, Scientist, Mechanic, Cook, Medic, Survivor, Explorer, Rancher, Electrician, Botanist) are starting profiles only; every Delver can do every job. Starting matrix in App. A B7. | §3, App. A B7 |
| G-007 | One central colony ledger: `A(next) = clamp(A + P − C, 0, K)`. No personal inventories, hauling, stockpiles, pipes or transport in the first release. | §1, §5, App. A D1, L1 |
| G-008 | Production limited by inputs; producers pause when storage is full; construction and recipes reserve inputs to prevent double-spending. | §5, App. A D2, L |
| G-009 | Research unlocks blueprints/recipes; Construction builds; an operating skill runs. Research never auto-builds. RP generated by researchers at facilities. | §6, App. A G |
| G-010 | Needs: hunger, rest, hygiene, toilet, health. Critical needs interrupt work; the previous task resumes automatically if still valid. Morale optional, not in first version. | §4, App. A C |
| G-011 | Tasks are finite jobs or ongoing work orders, assigned by the player and queueable. | App. A C1 |
| G-012 | A Shift is 4 real minutes at 1× (2 at 2×, 1 at 4×), rest included. | §4, App. B 1 |
| G-013 | Shift end: work stops → Delvers sleep in nearest available bed → speed returns to 1× → full-screen Shift Summary. | §4, App. B 2–3 |
| G-014 | Needs crossing thresholds during sleep are deferred (not discarded) and handled at next Shift start before work (e.g. toilet then food). | §4, App. B 2 |
| G-015 | Before Shift 1: choose 1 of 3 generated Delvers (mandatory). | §3, App. B 5 |
| G-016 | Recruitment every fifth completed Shift (first after Shift 5, at start of Shift 6): 3 candidates, choose 1 or decline; offer expires with that summary. Recruit arrives outside the elevator at the next Shift start with full needs. | §3, App. B 4 |
| G-017 | The world is finite and procedurally generated from a world seed. | §7 CONFIRMED |
| G-018 | Show a detailed local view plus a simplified overview map; never require zooming out over the whole detailed world. | §8 CONFIRMED |
| G-019 | The game continues in some manner while closed; expeditions continue and resolve offline, shaped by type, elapsed time and Exploration level. | §10 CONFIRMED DIRECTION |
| G-020 | Some extractors/generators must be built on discovered deposits, water veins or geothermal sites. | §1, App. A A1, D1 |
| G-021 | Narrative: a remotely controlled elevator delivers Delvers, notes, supplies and requests; the catastrophe is eventually revealed as a lie. Endgame: build an elevator override and send a Delver to the surface. | §13, App. A J, N |
| G-022 | Everything runs on one tile grid; supplied 512 px tiles scale to the grid size. | Conor 2026-12-19; `specs/movement-digging-building.md` |
| G-023 | Delvers walk on floors only, can jump a one-tile gap, and climb ladders that they build. | Conor 2026-12-19 |
| G-024 | ~~Reach: a 5 × 5 area centred on the Delver (2 tiles left/right/up/down).~~ Replaced by G-056. | Conor 2026-12-19 |
| G-025 | Dig mode toggle; tap tiles to queue them; idle Delvers dig the closest reachable queued tile; several Delvers on one tile dig faster. | Conor 2026-12-19 |
| G-026 | Buildings go on the grid in dug-out space; footprint tiles free; one floor tile (ground or built floor) under every footprint column. | Conor 2026-12-19 |
| G-027 | Building art is supplied large and scaled to its tile footprint. | Conor 2026-12-19 |
| G-028 | Delvers are single-image sprites (east, west, away = working, towards = idle); motion via code bounce/lean/squash; one shared smoke-cloud effect shows any work. | Conor 2026-12-19 |
| G-030 | Delvers never fall or drop off ledges; they cross only one-tile gaps or via ladders. No fall damage. | Conor 2026-12-19 |
| G-031 | An unreachable job shows one simple, eye-catching notification that leads to the place; no wider alert system. | Conor 2026-12-19 |
| G-032 | Tiles are intended to be larger on screen than Oxygen Not Included's, so worlds have fewer tiles. | Conor 2026-12-19 |
| G-033 | Dig safety: never dig the tile you stand on; a tile with anyone on it waits until clear; paths avoid tiles being dug; fallback = instant move to nearest standable tile, no fall, no damage. | Conor 2026-12-19 (chose the simplest, smoothest option) |
| G-034 | Build safety: never complete a solid tile on an occupied tile; construction waits until clear; fallback instant move, no damage. | Conor 2026-12-19 |
| G-035 | Ladders and basic floors cost only basic dug materials (stone/dirt); digging common tiles yields them to the central ledger. | Conor 2026-12-19 |
| G-036 | A Delver who cannot reach a free bed at Shift end sleeps where they stand (away sprite rotated onto its side, in code) and takes a penalty (O-047). | Conor 2026-12-19 (resolves O-006) |
| G-037 | Terrain autotiling treats **every solid material as connected** (option B): edges and rounded corners appear only against empty space; borders between materials are straight. All sheets share the same edge texture so they blend. | Conor 2026-12-19 |
| G-038 | World generation places materials in clustered bodies with a minimum size, not scattered single tiles; rarer materials appear as 1–2 tiles near the start and in larger amounts further away. Back wall is flat dark for now. | Conor 2026-12-19 (input to the world-generation spec, O-020) |
| G-039 | One interior (fully surrounded) tile per material for now; interior variants only if repetition becomes a problem later. | Conor 2026-12-19 |
| G-040 | Toilet shows vacant (door open) / occupied (door shut) images; the Delver using it is hidden. Oxygen generator turns algae into oxygen stored in the central ledger. | Conor 2026-12-19 |
| G-041 | Delvers need **two tiles of headroom** (they are drawn 1.5 tiles tall), so tunnels are at least 2 high. They can **jump up one tile** (needs room above the head) and, as its reverse, **hop down one tile** so a jump-up is never a one-way trap. Still no falling further (G-030). | Conor 2026-12-19 playtest (hop down confirmed by Conor 2026-12-19; also hop across a 1-tile gap with or without a ladder, #13) |
| G-042 | Ladders, floors and buildings can be placed over natural ground (like ONI): the ground in the space is queued for digging first, then built. The space must be free of built floor, ladders, buildings and other builds; buildings still need ground under every column. | Conor 2026-12-19 playtest |
| G-043 | Facing while working: digging or building a ladder/floor faces the work (east/west; away only when it is straight above); working at a machine/building faces away. Refines G-028. | Conor 2026-12-19 playtest |
| G-044 | Rest is a state, not only a start trigger: a Delver who is busy when rest starts (e.g. on the toilet) goes to rest as soon as they are free, however late in the rest period. | Conor 2026-12-19 playtest |
| G-045 | Unreachable-job alert is judged against the planned map (queued digs count as dug, queued ladders as built) from every Delver, refreshed each game second, so jobs waiting on other queued work are not flagged. Refines G-031. | Conor 2026-12-19 playtest |
| G-046 | Work makes sound: pick clinks while digging, knocks while building. Current sounds are synthesized placeholders (`tools/make_sfx.py`) until real audio is supplied. | Conor 2026-12-19 playtest |
| G-047 | Rates are written **per game minute** in data files and the HUD (e.g. oxygen +90/min). The simulation still steps in 0.1 s ticks internally; ledger updates every game second, needs every 5 game seconds. | Conor 2026-12-19 (resolves O-001) |
| G-048 | Quick menus (build, inventory, tool modes) do not pause; full-screen screens (Delver details, research, Shift Summary) do. Pause button always works; jobs can be queued while paused. | Conor 2026-12-19 (resolves O-002) |
| G-049 | Need bars drain at a fixed rate and are refilled by discrete events (one meal, one toilet visit, one wash, one sleep). Food leaves the ledger only when a Delver eats. Needs are frozen during sleep and checked at Shift start. | Conor 2026-12-19 (resolves O-003) |
| G-050 | Need priority: **Health → Toilet → Hunger → Hygiene → Rest**. Each need has a "soon" threshold (finish the job first) and an "urgent" one (drop the job, resume it after). Missing food or facility shows a status icon and HUD warning. | Conor 2026-12-19 (resolves O-004) |
| G-051 | Jobs: priority 1–5 (default 3), highest first then nearest; Delvers prefer jobs matching their best skill; at most 2 Delvers per job (data); optional direct assignment of a job to a Delver; needs interrupt and the job resumes. | Conor 2026-12-19 (resolves O-008) |
| G-052 | Oxygen is a ledger resource with capacity and a HUD meter showing ▲/▼ rate and time until empty; warning below 25%; at 0 Delvers work slowly and lose health (no death yet). Oxygen storage tanks (buildable, upgradable) raise capacity. | Conor 2026-12-19 (resolves O-009) |
| G-053 | Power: generation and use balance continuously; surplus charges batteries / battery banks (capacity); when empty, lowest-priority machines switch off first. The player can also switch any machine off by hand, shown with a clear OFF marker (e.g. red cross or switch). | Conor 2026-12-19 (resolves O-010) |
| G-054 | Saves: one local slot for now, saved at every Shift end, when leaving the app and from a save button; versioned JSON with atomic write. Later: **3 slots** with new game, load and delete. | Conor 2026-12-19 (resolves O-032 for now) |
| G-055 | Accessibility basics: big touch buttons (≥ 48 dp), readable text with outline/panel, warnings always icon + colour, never colour alone. | Conor 2026-12-19 (resolves O-045 basics) |
| G-056 | **Reach is 3 × 3**: Delvers dig and build only on tiles next to them (1 tile away, including diagonals). Replaces G-024's 5 × 5. Up/down reach may be revisited later. How it applies to a 2-tile-tall Delver: see O-051. | Conor 2026-12-19 |
| G-057 | Reach counts from both body tiles (feet and head), so it is **3 wide × 4 tall**: one tile left/right, one below the feet, one above the head. | Conor 2026-12-19 (resolves O-051) |
| G-058 | **No thirst need.** Water is a colony resource for machines, growing, washing and recipes. | Conor 2026-12-19 |
| G-059 | Power: a **hand-crank generator** worked by a Delver (like ONI's running wheel) as the first, early-game source, then a **coal generator**; coal is a base terrain material (Conor has coal tile sets). | Conor 2026-12-19 |
| G-060 | Grow beds: planting and harvesting are jobs; no constant tending. | Conor 2026-12-19 |
| G-061 | Tapping anything of interest (building, machine, Delver, resource) opens a details pop-up. Machines show inputs and outputs per minute (G-047) and their state. | Conor 2026-12-19 |
| G-062 | Tapping a Delver opens their stats screen: every skill on its own row with level, coloured by aptitude (green = learns fast, red = learns slowly, with a written label too, G-055), plus vital stats (needs, health). | Conor 2026-12-19 |
| G-063 | Every 5th Shift the colony is offered 3 Delvers; the player picks one (or none) and sees each one's skills, aptitudes and stats before choosing. | Conor 2026-12-19 (matches design §3 recruitment) |
| G-064 | Terrain materials from Conor's sets: iron ore, sand, silver ore, fossil rock (yields lime, fills the design's limestone role), and a pink-flecked rare deep mineral (identity open). Plus mud, copper, algae, coal. | Conor 2026-12-19 |
| G-065 | New colony start: one Delver (the player picks 1 of 3 at the start), minor materials (30 dirt, 30 stone), some oxygen (500), rations for a few Shifts (8), 20 water. Numbers are placeholders. | Conor 2026-12-20 (resolves O-011) |
| G-066 | Research: a research bench (operated, Research skill) earns points for the one research the player chooses. The research screen becomes available once a bench is built (HUD button, bench pop-up, warning when nothing is chosen). Locked buildings stay visible in the build menu, greyed, naming the research they need. First branch: Storage tanks → Water splitting; Smelting. | Conor 2026-12-20 |
| G-068 | Playtest round 3: zoomed fully out shows **20 tiles high** (was 10, D-003 test target); building shows a green/red silhouette and is placed with a ✓ button (✕ cancels); ladders can be queued down into ground (dug first; Delvers may dig below a ladder they stand on); one Delver can be assigned to a machine or grow bed, and each Delver has Dig / Build / Machines / Farm switches (assignment beats switches); a Delver using a machine stands in front of it; mushrooms grow small → medium → large with a progress bar; Conor's dug-out texture tiles the background; terrain edges between materials blend (mud base + each material's rounded edges); animation frames are aligned so machines don't bob. | Conor 2026-12-20 |
| G-069 | Playtest round 4 + "Do everything" (v0.5.0): every working Delver shows the smoke cloud, machines included; a Delver working a machine always stands in front of it (never on a ladder); fog covers unexplored ground and clears within 4 tiles of a Delver; Conor's second dug-out texture is the background; richer world: 4 depth biomes (mossy shallows, coal seams, iron depths, crystal deep) with wavy borders, stretched ore seams, chambers, winding tunnels, shafts and water pools; thought bubbles show a Delver's most urgent need; a list of first goals; looping machine sounds; storage limits for raw materials (digging pauses when full) with a storage crate; workshop turns iron into machine parts; in-place upgrades (O-017); second research branch (Hydroponics, Metalwork, Iron tools, Upgrades). | Conor 2026-12-20 |
| G-067 | Smelting furnace (Conor's art): burns coal to turn iron ore into iron bars, runs by itself while it has both; unlocked by Smelting. | Conor 2026-12-20 |
| G-029 | Rest is the last 1 minute of each 4-minute Shift at 1×. | Conor 2026-12-19 (resolves O-005) |

## Open questions

Consolidated from master §4, §17, Appendix A part M and Appendix B §7. The suggested action is
the master document's recommendation where it gives one.

| ID | Area | Question | Suggested next action | Blocks | Status |
| --- | --- | --- | --- | --- | --- |
| O-001 | Simulation | Tick duration (0.1–0.25 s suggested) and one rate convention (per tick / second / minute). | Resolved: per game minute (G-047). | 1 | Decided |
| O-002 | Simulation | Does simulation pause while menus are open? | Resolved: G-048. | 1 | Decided |
| O-003 | Needs | Fixed-rate consumption or discrete events (one meal per hunger cycle)? | Resolved: G-049. | 1 | Decided |
| O-004 | Needs | Full need-priority order beyond toilet-then-food. | Resolved: G-050. | 1 | Decided |
| O-005 | Shifts | Rest length within the 4-minute Shift. | Resolved: last 1 minute (G-029). | 1 | Decided |
| O-006 | Shifts | What happens if no bed is available or reachable. | Resolved by G-036. | 5 | Decided |
| O-007 | Shifts | Can the player inspect or command while the Shift Summary is open? Exact summary and recruitment controls. | Wireframe before stage 5. | 5 | Open |
| O-008 | Tasking | Priorities, multi-task queues, reassignment, idle behaviour, conflicts. | Resolved: G-051. | 1 | Decided |
| O-009 | Oxygen | Stored reserve with capacity, colony meter, or both? (Current concept: both.) | Resolved: G-052. | 1 | Decided |
| O-010 | Electricity | Storable with batteries, or generation/consumption with separate stored charge? | Resolved: G-053. | 1 | Decided |
| O-011 | Starting scenario | Exact starting resources, buildings, room layout. | Resolved: G-065. | 2 | Decided |
| O-012 | Recipes / balance | Quantities, durations, power draw, yields (all placeholders). | Balance after stage 6 loop is stable. | 7 | Open |
| O-013 | Food | Spoilage and refrigeration in first release? | Decide before stage 7. | 7 | Open |
| O-014 | Animals | How animal care enters the first release. | Stage after crop farming. | 7 | Open |
| O-015 | Archetypes | Is "Survivor" the final replacement name for Hauler? | Conor to confirm. | 7 | Open |
| O-016 | Trade | Currency, barter or value-based offers; how requests are generated; can they be refused? | Elevator/event logic doc. | 8 | Open |
| O-017 | Buildings | Upgrades in place, modules, or both? (Recommendation: direct upgrades for core machines, optional modules.) | Building database. Decided by Conor 2026-12-20 ("Do everything"): in-place upgrades for core machines (level II, ×1.5 speed, unlocked by the Upgrades research); modules not decided. | 2 | Decided (G-069) |
| O-018 | Survival / failure | Failure states, death/injury rules, colony loss, recovery, difficulty settings. | Decide before stage 5 balancing. | 5 | Open |
| O-019 | World shape | Finite world dimensions, aspect ratio, depth bands, boundary presentation. | Prototype then choose (stage 3). | 3 | Open |
| O-020 | World content | Biome/geology types, cave rules, resource frequency, rare sites, hazards. | World-generation spec. | 3 | Open |
| O-021 | Seed handling | Player-visible seed, sharing, custom seed, reroll? (Rec.: display/copy seed; optional custom.) | Decide in stage 3. | 3 | Open |
| O-022 | Chunks | Chunk dimensions, active radius, unload radius, save delta format. | Profile prototype (stages 3–4). | 3 | Open |
| O-023 | Deposits | Finite, renewable and conditionally renewable categories; show remaining quantity. | World-generation spec. | 3 | Open |
| O-024 | Overview map | Information revealed, filters, markers, zoom levels. (Rec.: explored regions, entrances, known deposits.) | Wireframe before stage 4. | 4 | Open |
| O-025 | Exploration | Only discovered entrances? Can expeditions reveal new entrances? | Define unlock chain. | 6 | Open |
| O-026 | Expedition party | Solo or teams; equipment, supplies, injuries, rescue. (Rec.: start solo.) | Expedition/offline spec. | 6 | Open |
| O-027 | Expedition timing | Real vs game time, duration scaling, max duration, return while online. (Rec.: elapsed real time mapped to game time, capped.) | Expedition/offline spec. | 6 | Open |
| O-028 | Expedition outcome | Success bands, reward tables, partial success, injury, loss. (Rec.: deterministic seeded result.) | Expedition/offline spec. | 6 | Open |
| O-029 | Offline colony | Which buildings run, how needs consume, grace period, max catch-up. (Rec.: hybrid aggregate.) | Expedition/offline spec. | 6 | Open |
| O-030 | Shifts offline | Do Shifts advance offline? Are summaries queued? Do recruitment offers expire? (Rec.: don't silently expire offers.) | Expedition/offline spec. | 6 | Open |
| O-031 | Clock handling | Device time changes, time zones. (Rec.: UTC timestamp, validate elapsed range.) | Save spec. | 6 | Open |
| O-032 | Save system | Slots, manual save, autosave cadence (every 5 Shifts suggested), cloud sync, migration, crash recovery. (Rec.: versioned local save first.) | Resolved for now: G-054. | 1 | Decided |
| O-033 | UI flow | Summary interaction, overview filters, expedition report, alerts. | Wireframe before final art. | 5 | Open |
| O-034 | Exploration risk | How danger, injuries, disease and events affect the colony without micromanagement. | Decide before stage 6. | 6 | Open |
| O-035 | Story canon | Names (Elias Venn, Surface Authority, Continuity Programme are placeholders), catastrophe lie details. | Keep provisional. | 8 | Open |
| O-036 | First Miner | Real name discovered later, temporary name, or unnamed? | Narrative prototype. | 8 | Open |
| O-037 | Memory loss | How much each Delver remembers. | Narrative prototype. | 8 | Open |
| O-038 | Elevator control | How the lift detects empty, remote control, override, could it be disabled again. | Elevator/event logic doc. | 8 | Open |
| O-039 | Surface expedition / endgame | How the first Delver reaches the surface and returns; final cinematic, new chapter, or liberation. | Choose after narrative prototype. | 8 | Open |
| O-040 | Story tone | Balance of humour/lightness against mystery and dystopia. | Conor. | 8 | Open |
| O-041 | Personality | Personality, relationships, morale, traits in first release? | Defer until purpose is clear. | 7 | Open |
| O-042 | Tutorial | Exact tutorial, early objectives, quest/event structure. | Starting scenario/tutorial doc. | 9 | Open |
| O-043 | Art specification | Style, character height, animation frames, palette, UI scale. Tile source size is fixed at 512 px (D-004); on-screen size pending D-003 test. | Style prototype; technical art bible. | 0 | Open |
| O-044 | Commercial | Monetisation, ads, analytics, privacy, cloud backend. | Decide before production architecture. | 7 | Open |
| O-046 | Movement | Delver height: 1 tile (provisional, Conor may revisit). | Resolved: 2 tiles of headroom (G-041). | 1 | Decided |
| O-047 | Needs | Penalty for sleeping without a bed. | Resolved: partial rest recovery only (Delver starts next Shift less rested). Conor 2026-12-19. | 5 | Decided |
| O-048 | Needs | What low needs actually do to a Delver (e.g. low rest: health loss, medic visit, sleeping through a Shift, slower work?). Applies to all needs. | Revisit when needs are balanced, before stage 5. | 5 | Open |
| O-049 | Resources | "Algae" is a terrain material yielding algae, not in the design catalogue. Add Algae as a resource, or treat it as Plant Matter? | Conor. | 2 | Open |
| O-050 | Art | Delver draw height. | Resolved: drawn 1.5 tiles tall, gameplay size 1 tile (Conor 2026-12-19). Building sizes still being tuned in `specs/art-assets.md`. | 0 | Decided |
| O-051 | Reach | With Delvers 2 tiles tall, is the 3 × 3 reach measured from the feet tile only, or from both body tiles (feet and head: 3 wide × 4 tall)? Feet-only means they can't dig the tile above their head, so they can't dig stairs upward. | Resolved: whole body, 3 wide × 4 tall (G-057). | 1 | Decided |
| O-045 | Accessibility | Colour-blind support, text scaling, touch target sizes, motion, contrast. | Resolved (basics): G-055. | 1 | Decided |
