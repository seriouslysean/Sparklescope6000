# Third-party notices

`Libs/AceLocale-3.0`, `Libs/AceComm-3.0` and `Libs/CallbackHandler-1.0` are from Ace3 (github.com/WoWUIDev/Ace3), unchanged, under the Ace3 license in `Libs/Ace3-LICENSE.txt`. `Libs/AceComm-3.0/ChatThrottleLib.lua` comes with AceComm and is in the public domain, as is `Libs/LibStub/LibStub.lua`; each says so in its own header.

`Data/Chests.lua` is drawn from tables `gameobject_template` and `gameobject_loot_template` in cmangos classic-db (github.com/cmangos/classic-db, file `Full_DB/ClassicDB_1_12_1_z2815.sql.gz`, last changed there in commit 28ef625), licensed GPL-3.0 (`LICENSE.md` there; the same license as this addon, in `LICENSE`). Changed: `tools/chests.py` keeps only the object IDs of lootable objects that are not herbs, ore or quest objects and writes them as a Lua table.
