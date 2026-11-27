# Development

## Setup

```sh
git config core.hooksPath .githooks
ln -s "$PWD" "/Applications/World of Warcraft/_forever_/Interface/AddOns/Sparklescope6000"
```

## Checks

`scripts/check` runs the toolkit's shared module check; the pre-push hook and CI run the same.

## Testing on the Steam Deck

`scripts/deploy-deck [ssh-host]` runs the checks, copies the working build to the Deck's AddOns folder over SSH and stamps the copied TOC's version with the copy's time and commit, as Recipe Vacuum does. A new addon folder shows in the game after a restart; after that a `/reload` loads each copy.

## Working build

`Troubleshooting.lua` exists only in a checkout build. It records by itself, with no commands of its own: it writes to the toolkit's log (`/boltgrip log`, `/boltgrip watch on|off`) and keeps `devObjects` in the saved data: per game object ID, its name, how often it was the Interact Key's target, the cursors it showed, its tooltip line types, whether it had a plate, a vignette, and how often it was looted.

Sparkles.lua traces each decision (sparkle shown and why, no sparkle and why, plates on or released, chest learned) and times each update, in the same log.

## Positioning

The working build logs a `SHOT` line at each screenshot: the picked object's ID, the plate's and the sparkle's centers and sizes in the screenshot's own pixels (from the top left), the plate's scale and the camera zoom. The object itself has no readable position, so its place is read off the screenshot and compared with those numbers; several screenshots at different distances and zooms give the sparkle's drop and size as a fit rather than a guess.
