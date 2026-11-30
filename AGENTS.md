# Sparklescope 6000

A WoW Forever addon. Sparkles on the herb, ore, chest or fishing bobber the Interact Key has picked; quest items and corpses keep the game's own sparkle.

Client: WoW Forever 1.60.1 (Interface 16001). Blizzard's UI source for this client: [Gethe/wow-ui-source, `forever` branch](https://github.com/Gethe/wow-ui-source/tree/forever).

## Toolkit

A module of Jig Boltgrip's Toolkit. Every module follows the toolkit's shared [standards](https://github.com/seriouslysean/JigBoltgripToolkit/blob/main/docs/standards.md) and meets its [quality bar](https://github.com/seriouslysean/JigBoltgripToolkit/blob/main/docs/quality-bar.md) before a release; this file adds only what is specific to this module. `Libs/JigBoltgripToolkit` is the toolkit's own file: change it in the toolkit repository, never here.

- `scripts/check` runs everything CI runs. Turn on the pre-push hook once per clone with `git config core.hooksPath .githooks`, and never skip it. A clone symlinked into the game's `AddOns` folder also sets `git config core.fileMode false`; a new script gets its execute bit with `git update-index --chmod=+x`.
- Mouse and keyboard and gamepad are both first-class: nothing releases until both are checked in game.
- Comments say why, never history; measurements go in `docs/`, decisions in the toolkit's [docs/decisions](https://github.com/seriouslysean/JigBoltgripToolkit/tree/main/docs/decisions).
- Review each committed batch and each release or Deck copy with the toolkit's `module-review` skill (`~/Developer/JigBoltgripToolkit/.claude/skills/module-review/SKILL.md`).

## Rules

- Write docs and comments imperatively in one voice: no third person, no attributions or quotes of who decided (toolkit decision 0081).

## Layout

| File | What it does |
|---|---|
| `Core.lua` | The module's record, saved data and its schema number |
| `Voice.lua` | Every chat line, and the working-build trace |
| `Sparkles.lua` | The sparkle on the picked object, the object plates setting, chests learned from loot |
| `Settings.lua` | Options page and commands |
| `Troubleshooting.lua` | The log: a working build's captures, and what a tester build keeps |

## Docs

| Doc | Holds |
|---|---|
| [docs/using.md](docs/using.md) | What a player does with it: the three kinds, sharing, commands |
| [docs/design.md](docs/design.md) | What sparkles, how each kind is recognized, the game settings it touches, known limits |
| [docs/data.md](docs/data.md) | The saved data |
| [docs/development.md](docs/development.md) | Setup, checks, the Deck copy, the working build |
| [Toolkit decisions](https://github.com/seriouslysean/JigBoltgripToolkit/blob/main/docs/decisions/README.md) | Every decision, one file each, indexed by kind: date, reasons, rejected, versions, tests, what would reopen it |
