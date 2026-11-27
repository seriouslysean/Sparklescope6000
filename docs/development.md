# Development

## Setup

```sh
git config core.hooksPath .githooks
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Sparklescope6000"
```

## Checks

`scripts/check` runs the toolkit's shared module check; the pre-push hook and CI run the same. `tests/learn_spec.lua` loads the addon's real files on the kit's stand-in client and guards one known bug: loot from a bag item, opened while the Interact Key had a chair picked, taught the chair as a chest.

## Testing on the Steam Deck

`scripts/deploy-deck [ssh-host]` runs the checks, copies the working build to the Deck's AddOns folder over SSH and stamps the copied TOC's version with the copy's time and commit, as Recipe Vacuum does. A new addon folder shows in the game after a restart; after that a `/reload` loads each copy.

## Working build

`Troubleshooting.lua` exists only in a checkout build. It records by itself, with no commands of its own: it writes to the toolkit's log (`/boltgrip log`, `/boltgrip watch on|off`) and keeps `devObjects` in the saved data: per game object ID, its name, how often it was the Interact Key's target, the cursors it showed, its tooltip line types, whether it had a plate, a vignette, and how often it was looted.

Sparkles.lua traces each decision (sparkle shown and why, no sparkle and why, plates on or released, chest learned) and times each update, in the same log.

## Positioning

The working build logs a `SHOT` line at each screenshot: the picked object's ID, the plate's scale, the sparkle's own scale and the camera zoom. Nameplates are restricted frames (`GetRect` on one fails with "Can't measure restricted regions"), and the object has no readable position, so the plate's and the object's places are read off the screenshot and compared with those numbers; several screenshots at different distances and zooms give the sparkle's drop and size as a fit rather than a guess.

## Effects

The working build's Effect Test slider holds small, colored 3D effects like the fireflies, each confirmed present in the Forever build 1.60.1.71139: wago.tools returned the file as a model (it starts with the m2 header) for 190731, 532916, 1019313, 190963, 190964, 123939, 194001, 194002, 192746, 202225, 202229 and 195951, and an error for a file that does not exist. 896669 and 1019314 gave no answer and are left out.
