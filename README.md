# Underground Colony

A mobile-first, 2D side-on underground colony survival and management game built in Godot.
The player grows a settlement underground after an apparent surface catastrophe, managing
Delvers, resources, production, research and exploration, while discovering that the story
about the surface is false.

## Where to start

| You want to know | Read |
| --- | --- |
| How to work on this repo (both Claude accounts) | [`CLAUDE.md`](CLAUDE.md) |
| Where development stands right now | [`docs/STATUS.md`](docs/STATUS.md) |
| The stages and their test gates | [`docs/ROADMAP.md`](docs/ROADMAP.md) |
| What has been decided and what is still open | [`docs/decisions/README.md`](docs/decisions/README.md) |
| The game design | [`docs/design/`](docs/design/) |
| Architecture and conventions | [`docs/architecture/README.md`](docs/architecture/README.md) |
| What changed and when | [`docs/CHANGELOG.md`](docs/CHANGELOG.md), [`docs/SESSION_LOG.md`](docs/SESSION_LOG.md) |

Tasks, bugs and design inputs are GitHub Issues, grouped into one Milestone per stage.

## Repository layout

```
underground-colony/
├── CLAUDE.md                 Session rules for both Claude accounts
├── README.md
├── .github/                  Issue and pull request templates (CI workflow added in stage 0)
├── docs/
│   ├── STATUS.md             The handoff note: current state and exact next step
│   ├── ROADMAP.md            Stages 0–9, scope and test gates
│   ├── CHANGELOG.md          What each merged change did, newest first
│   ├── SESSION_LOG.md        One row per working session, per account
│   ├── design/               Master design specification (PDF + text) and follow-on specs
│   ├── decisions/            Decision register and individual decision records
│   ├── architecture/         Systems overview, save format, data schemas, conventions
│   └── stages/               Scope, test checklist and results per stage
├── game/                     Godot project root (created in stage 0)
│   ├── assets/               Supplied art: tilesets/<material>/, sprites/, ui/, audio/, fonts/
│   ├── data/                 Skills, aptitudes, archetypes, resources, buildings, recipes, research
│   ├── scenes/
│   ├── scripts/              autoload/, sim/ (pure simulation), world/, view/, ui/
│   └── tests/
└── tools/                    Helper scripts
```

## Status

See [`docs/STATUS.md`](docs/STATUS.md).
