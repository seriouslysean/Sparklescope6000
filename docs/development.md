# Development

## Setup

```sh
git config core.hooksPath .githooks
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Sparklescope6000"
git config core.fileMode false
```

The last line is for a symlinked clone only: the launcher changes file modes through the link.

## Checks

`scripts/check` runs the toolkit's shared module check; the pre-push hook and CI run the same. `tests/learn_spec.lua` loads the addon's real files on the kit's stand-in client and guards one known bug: loot from a bag item, opened while the Interact Key had a chair picked, taught the chair as a chest.

## Testing on the Steam Deck

`scripts/deploy-deck [ssh-host]` runs the checks, copies the working build to the Deck's AddOns folder over SSH and stamps the copied TOC's version with the copy's time and commit, as Recipe Vacuum does. A new addon folder shows in the game after a restart; after that a `/reload` loads each copy.

## Working build

`Troubleshooting.lua` sits in debug blocks. A checkout runs all of it; a tagged build is a tester build (toolkit docs/standards.md, "Tester build"), which keeps the blocks but runs only the watch handlers in `module.testerWatch` (none here) and no camera hooks. It keeps the lines in `module.testerKeep` and the kit's `state` line; a working build writes the `state` line too. In a checkout it records by itself, with no commands of its own: it writes to the toolkit's log (`/boltgrip log`, `/boltgrip watch on|off`) 

Sparkles.lua traces each decision (sparkle shown and why, no sparkle and why, plates on or released, chest learned) and times each update, in the same log.

## Positioning

The working build logs a `screenshot` line at each screenshot: the picked object's ID, the plate's scale, the sparkle's own scale and the camera zoom. Nameplates are restricted frames (`GetRect` on one fails with "Can't measure restricted regions"), and the object has no readable position, so the plate's and the object's places are read off the screenshot and compared with those numbers; several screenshots at different distances and zooms give the sparkle's drop and size as a fit rather than a guess.

## Effects

The sparkle is the world's fireflies (file 190731). Tried against it in the working build and set aside (2026-11-27), because the fireflies read best: eleven other small effects (other fireflies, pollen, spore lights, embers) and the game's own loot glitter on quest objects with its variants (`particles/lootfx.m2` 165434, 1381346, 587634, and `spells/enchantments/sparkle_a.m2` 166027), each confirmed present in Forever 1.60.1.71139 by its m2 header from wago.tools. The glitter was also tried as the game draws it (one copy, its own speed and particle size) with a size and drop per kind; we kept the fireflies because camera angles break the glitter: the glitter sits on the object in the world, and ours, drawn in a frame over the plate, slides off it as the camera turns.
