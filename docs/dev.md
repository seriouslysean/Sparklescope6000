# Development

## Setup

- Turn on the pre-push hook once per clone: `git config core.hooksPath .githooks`.
- Link the repository into the client and `/reload` after each change: `ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Sparklescope6000"`.
- In a linked clone also run `git config core.fileMode false`: the launcher changes file modes through the link.

## Checks

`scripts/check` runs the toolkit's shared module check; the pre-push hook and CI run the same. `tests/learn_spec.lua` loads the addon's real files on the kit's stand-in client and guards one known bug: loot from a bag item, opened while the Interact Key had a chair picked, taught the chair as a chest.

## Testing on the Steam Deck

`scripts/deploy-deck [ssh-host]` runs the checks, copies the working build to the Deck's AddOns folder over SSH and stamps the copied TOC's version with the copy's time and commit. A new addon folder shows in the game after a restart; after that a `/reload` loads each copy.

## Working build

`Troubleshooting.lua` sits in debug blocks. A checkout runs all of it; a tagged build is a tester build (toolkit `docs/rules.md`, "Tester build"), which keeps the blocks but runs only the watch handlers in `module.testerWatch` (none here) and no camera hooks. It keeps the lines in `module.testerKeep` and the kit's `state` line; a working build writes the `state` line too.

`Sparkles.lua` traces each decision (sparkle shown and why, no sparkle and why, plates on or released, each object looted and what it meant) and times each update, in the same log; `Settings.lua` traces each option a player changes.

## Development commands

- `/sparklescope help` lists them; the module adds none of its own, and a tagged build has none.
- `/boltgrip log` shows each addon's run, `log all` every addon's lines, and `log clear` empties them. The log is written at `/reload` or logout.

## Positioning

The working build logs a `screenshot` line at each screenshot: the picked object's ID, the plate's scale, the sparkle's own scale and the camera zoom. Nameplates are restricted frames (`GetRect` on one fails with "Can't measure restricted regions"), and the object has no readable position, so the plate's and the object's places are read off the screenshot and compared with those numbers; several screenshots at different distances and zooms give the sparkle's drop and size as a fit rather than a guess.

## Tools

- `tools/chests.py`: builds `Data/Chests.lua` from cmangos classic-db and the client's Lock table (`docs/data.md`, "Chest list"). It refuses to drop or change an entry without `--accept`.

## Translations

- Look up every player string in `Locales/enUS.lua` (AceLocale, keyed by the English text).
- Add a language as one more file in `Locales/`, listed in the TOC after `enUS.lua`, using Blizzard's own translated terms.
