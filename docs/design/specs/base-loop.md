# Base game loop — first draft

**Status:** Draft by Account A, 2026-12-19; Conor answered the four questions the same day (G-057 to G-060): no thirst, hand crank then coal, plant/harvest jobs, art first. Nothing here is decided until Conor
confirms it (then it becomes G- rows in `docs/decisions/README.md`). Conor asked to think this
through, and to make the art, before more building.

## The loop in one picture

```
dig ──► materials ──► build machines ──► machines turn inputs into oxygen / water / food / power
 ▲                                                         │
 │                                                         ▼
 └── more Delvers (one every 5th Shift) ◄── colony survives Shifts ◄── Delvers consume oxygen,
                                                                        eat meals, use toilet/wash, sleep
```

Each new Delver raises consumption, so the colony has to grow its production to keep up. That
pressure is the core of the game.

## Pieces, in the order I suggest building them

Rates are per game minute (G-047). All numbers are placeholders until balancing.

### 1. Oxygen (partly built)
- **Algae oxygen generator** — exists. Burns algae dug from the walls. Algae is finite, so it is
  the early-game answer.
- **Water oxygen generator** — the long-term answer once algae runs low: water + power → oxygen
  (matches the design's "Basic Oxygen Generator").
- **Oxygen storage tank** — raises oxygen capacity; upgradable later (G-052).

### 2. Water (new)
- **Water source** — a permanent spring placed by world generation (one near the start room, more
  further out). Can't be dug and never runs out.
- **Water pump** — built over a water source. Needs a Delver operating it (an ongoing work order),
  producing water per minute while someone works it. It stops when nobody is on it.
- **Water storage tank** — raises water capacity.
- Water is used by: the water oxygen generator, grow beds, the wash station, and some recipes.
- Question: do Delvers also drink (a thirst need)? The design has no thirst need; I suggest
  **no thirst**, so water is a colony resource used by machines and washing.

### 3. Food (new)
- **Grow bed** (Conor's planter art) — planted and harvested as jobs; uses water while growing; yields
  raw mushrooms.
- **Basic grill** — a Delver cooks raw mushrooms into **cooked mushrooms** (a meal). Work order like the pump.
- **Food storage** — raises food capacity.
- **Emergency rations** — a starting supply delivered by the elevator, so the colony survives until the
  first harvest.
- Hunger: the bar drains steadily; when it hits "soon", the Delver eats one meal from the ledger
  (G-049, G-050). Cooked meals refill more than rations.

### 4. Power (new)
- **Basic generator** — makes power per minute while it has fuel. Fuel proposal: **coal**, a new
  terrain material dug like copper (needs a 47-piece coal tile set). Alternative with no new tile set:
  a hand-crank generator worked by a Delver.
- **Battery / battery bank** — stores surplus power (G-053).
- **On/off switch** on every machine, with a clear OFF marker (G-053).

### 5. Hygiene (new, small)
- **Wash station** — uses water; refills the hygiene need.

### 6. More Delvers
- Every 5th Shift the elevator brings a choice of recruits (design: pick 1 of 3, or decline).
  The newcomer arrives at the elevator. Full Shift Summary screen comes later; a simple pop-up first.

## Art list for Conor

Everything at the same style and scale as the existing buildings. "States" are separate images.

| Item | States | Footprint idea (tiles, w × h) |
| --- | --- | --- |
| Water source (spring in the rock) | 1, or a few frames of shimmer | 1 × 1 tile in the terrain |
| Water pump | off, working | 2 × 2, sits over the spring |
| Water storage tank | 1 (maybe fill levels later) | 2 × 3 |
| Oxygen storage tank | 1 | 1 × 2 |
| Water oxygen generator | off, working | 2 × 2 |
| Grow bed / planter | empty (have it), planted, growing, ready | 2 × 1 |
| Basic grill | off, cooking | 2 × 2 |
| Food storage | 1 | 2 × 2 |
| Wash station | 1 | 1 × 2 |
| Hand-crank generator | idle, cranking (2 crank positions) | 2 × 2 |
| Coal generator | off, running | 2 × 2 |
| Battery | 1 (maybe charge levels later) | 1 × 2 |
| Coal tile set | 47-piece sheet like mud/copper/algae (Conor has it) | — |
| Resource icons | water (have), raw mushroom, cooked meal, ration, coal, power | HUD size |
| Need icons | hunger, toilet, hygiene, rest, health | HUD size |
| Warning icons | no oxygen, no food, no water, no power | HUD size |
| OFF marker | one image used on any machine | overlay |

Until the art arrives, the code can use plain labelled placeholder boxes so the loop can be
played and balanced, then the real art drops in with no code change.

## Questions for Conor
1. Thirst: no thirst need (water for machines and washing only)? Suggested: yes, no thirst.
2. Power fuel: coal from a new terrain material, or a hand-crank generator first?
3. Grow beds: plant and harvest as jobs (suggested), or must a Delver tend them all the time?
4. Build order above OK, with placeholder boxes until the art is ready?
