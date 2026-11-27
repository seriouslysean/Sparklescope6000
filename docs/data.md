# Data

`Sparklescope6000DB`, account-wide:

| Key | Holds |
|---|---|
| `schema` | Saved data layout number (3); the kit runs each migration step in order: 2 numbers found chests for the share, 3 folds `herbs` and `ore` into `nodes` |
| `found.chests[objectID]` | Chests this account opened: `{ t = server time, rev = revision }`; never shipped |
| `shared.chests[objectID]` | Chests party, guild and friends opened (`true`); kept apart from found and never sent on |
| `exchange` | The share's collection ID, revision and each peer's cursor (toolkit docs/sharing.md) |
| `sourceLevel`, `shareFinds` | Whether others' chests count, and whether this player's are sent |
| `nodes`, `chests`, `bobber` | The kinds that sparkle; `nodes` is herbs and ore, each shown only with its profession |
| `platesTold` | The one-time object plates line has been said |
| `devLog`, `devLogRun`, `watch`, `devObjects`, `devObjectCount`, `devEffect`, `devOutlineMode` | Working build only |

## Sharing

Prefixes `Sparkle1` and `Sparkle1D` (the addon's name is 16 characters, the most a prefix may have). A row is `{ k = "chest", o = objectID }`; a receiver keeps it only if `o` is a whole number. Nothing else is sent: no names, places or times.
