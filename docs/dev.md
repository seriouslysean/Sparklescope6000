# Development

## Setup

- Turn on the pre-push hook once per clone: `git config core.hooksPath .githooks`.
- Link the repository into the client and `/reload` after each change: `ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Sparklescope6000"`.
- In a linked clone also run `git config core.fileMode false`: the launcher changes file modes through the link.

## Checks

- `scripts/check` runs the toolkit's shared module check; the pre-push hook and CI run the same.
- `tests/learn_spec.lua` loads the addon's real files on the kit's stand-in client. Each test guards a known bug; the bugs are numbered at the top of the file.

## Testing on the Steam Deck

- `scripts/deploy-deck [ssh-host]` runs the checks, copies the working build to the Deck's AddOns folder over SSH, and stamps the copied TOC's version with the copy's time and commit.
- Run it from a checkout folder named `Sparklescope6000`: the copy takes the folder's name.
- A new addon folder shows in the game after a restart; after that, `/reload` loads each copy.

## Working build

- `Troubleshooting.lua` sits in debug blocks, and so do the drop marks in `Sparkles.lua`. A checkout runs all of it.
- A tagged build is a tester build (toolkit `docs/rules.md`, "Tester build"). It keeps the blocks but runs no watch handlers (`module.testerWatch` lists none) and no camera hooks. It keeps the lines in `module.testerKeep` and the kit's `state` line.
- `Sparkles.lua` traces each decision: sparkle shown, sparkle hidden and why, sparkle withheld and why, each setting this addon's own call raised, each object looted and what it meant. It times each update.
- `Settings.lua` traces each setting a player changes.

## Development commands

- `/sparklescope help` lists them. A tagged build has none.
- `/sparklescope drop <number>` sets the shown sparkle's look to that drop below its plate, until `/reload`. Herbs and chests share one look, so a drop set on one moves the other.
- `/boltgrip log` shows each addon's run, `log all` every addon's lines, and `log clear` empties them. The log is written at `/reload` or logout.

## Positioning

- The working build logs a `screenshot` line at each screenshot: the picked object's ID, the plate's scale, the sparkle's own scale and the camera zoom.
- Nameplates are restricted frames (`GetRect` on one fails with "Can't measure restricted regions"), and the object has no readable position. So read the plate's and the object's places off the screenshot, and compare them with those numbers.
- Several screenshots at different distances and zooms give the sparkle's drop and size as a fit, not a guess.
- After the first `drop`, every shown sparkle is marked until `/reload`: a red cross at the swarm's centre, a blue dot at the plate's bottom.
- Each screenshot also logs a `camera facts` line: the shown drop, whether the sparkle's centre can be read, the UI scale, the facing, and camera and nameplate settings that might follow the camera's angle.
- To fit the drop to the camera's angle, set it by eye with `drop` at a level, a middle and a steep angle, and take a screenshot at each.

## Tools

- `tools/chests.py`: builds `Data/Chests.lua` (`docs/data.md`, "Chest list").

## Translations

- Look up every player string in `Locales/enUS.lua` (AceLocale, keyed by the English text).
- Add a language as one more file in `Locales/`, listed in the TOC after `enUS.lua`, using Blizzard's own translated terms.
