# Data

`Sparklescope6000DB`, account-wide:

| Key | Holds |
|---|---|
| `schema` | Saved data layout number, for ordered migrations |
| `found.chests[objectID]` | Chests this account has opened (`true`); learned, never shipped |
| `herbs`, `ore`, `chests`, `bobber` | The options |
| `platesTold` | The one-time object plates line has been said |
| `devLog`, `devLogRun`, `watch`, `devObjects` | Working build only |

Found and shared finds are kept apart (toolkit standards, "Data"); sharing is not built yet.
