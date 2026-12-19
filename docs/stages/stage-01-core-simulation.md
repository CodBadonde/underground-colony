# Stage 1 — Core simulation

**Status:** Not started
**Milestone:** "Stage 1 — Core simulation"

## Goal
The smallest running colony simulation: one Delver, needs, tasks and a central resource ledger
ticking through Shifts, in a hand-built room, surviving save and reload.

## Scope
- [ ] Game-time model and tick (rate convention per O-001); pause; 1× / 2× / 4×.
- [ ] Shift clock: 4 real minutes at 1× including rest (G-012). Summary screen comes in stage 5.
- [ ] Central ledger: amount, capacity, production, consumption, net rate, depletion estimate,
      reservations (G-007, G-008).
- [ ] Data files for skills, aptitudes and archetypes (G-001 to G-006); XP and level maths with
      unit tests against the design document's tables.
- [ ] One Delver: needs (G-010), task assignment and queue (G-011), interrupt and resume.
- [ ] Hand-built room using the stage 0 terrain; touch pan and zoom.
- [ ] Resource HUD readable on the phone.
- [ ] Versioned save/load skeleton (schema version, atomic write) covering all of the above.

## Design inputs needed first
O-001 to O-005, O-008 to O-010, O-032 (skeleton only), O-045 (accessibility basics in the HUD).

## Test checklist for Conor
_Written when the stage is ready._

## Results and sign-off
_To be filled in by Conor's test session._
