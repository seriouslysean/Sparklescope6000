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

While the addon is enabled on keyboard it holds what the module will hold: object plates (`SoftTargetIconGameObject 1`), as a temporary CVar. The log shows whether the client accepts it and whether it survives a reload. With the gamepad interface on it holds nothing, since the game holds the same temporaries itself (`Blizzard_Gamepad_Core.lua`, `SetupCVarsForInputMode`).
