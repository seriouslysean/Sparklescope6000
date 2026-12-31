# Development

## Setup

- A pre-push hook in the machine's own git config runs `scripts/check` at each push. Run it by hand first where there is none.
- `scripts/deploy-mac` copies the working build into the Mac's game and stamps its commit (kit decision 0133). It refuses a linked `AddOns/Sparklescope6000`.
- `/reload` loads each copy.

## Checks

- `scripts/check` runs the toolkit's shared module check; the pre-push hook and CI run the same.
- `tests/learn_spec.lua` loads the addon's real files on the kit's stand-in client. Each test guards a known bug; the bugs are numbered at the top of the file.

## Testing on the Steam Deck

- `scripts/deploy-deck [ssh-host]` runs the checks, copies the working build to the Deck's AddOns folder over SSH, and stamps the copied TOC's version with the copy's time and commit.
- Run it from a checkout folder of any name: the copy takes the TOC's name.
- A new addon folder shows in the game after a restart; after that, `/reload` loads each copy.

## Log

- The kit keeps it, and the version sets how much (toolkit `docs/rules.md`, "Working build"). A checkout or a test copy keeps every line.
- A beta keeps `object looted`, `setting changed`, `sparkle withheld` and `parent refused`. A working build adds `sparkle shown`, `sparkle hidden`, `setting held` and `interact unticked`.
- `effect load`, `cursor read`, `pick read` and `holds check` are timed.

## Development commands

- `/sparklescope help` lists them.
- `/boltgrip log` shows this session, `log all` the saved ones, and `log clear` empties them. The log is written at `/reload` or logout.

## Tools

- `tools/chests.py`: builds `Data/Chests.lua` (`docs/data.md`, "Chest list").

## Translations

- Look up every player string in `Locales/enUS.lua` (AceLocale, keyed by the English text).
- Add a language as one more file in `Locales/`, listed in the TOC after `enUS.lua`, using Blizzard's own translated terms.
