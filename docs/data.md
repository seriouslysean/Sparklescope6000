# Data

`Sparklescope6000DB`, account-wide: what the account found and learned, and what is said once.

| Key | Holds |
|---|---|
| `schema` | Saved data layout number (6); the kit runs each migration step in order: 2 numbers found chests for the share, 3 folds `herbs` and `ore` into `nodes`, 4 moves the options to each character, 5 drops the source level, 6 moves Share My Finds to the account |
| `shareFinds` | Share My Finds: whether this account's learned chests are sent; friends' are always taken in |
| `newCharacter` | The account's options before step 4, copied to each character on its first load |
| `found.chests[objectID]` | Chests this account opened: `{ t = server time, rev = revision }`; never shipped |
| `shared.chests[objectID]` | Chests party, guild and friends opened (`true`); kept apart from found and never sent on |
| `exchange` | The share's collection ID, revision and each peer's cursor (toolkit docs/sharing.md) |
| `platesTold` | The one-time object plates line has been said |
| `firstSparkleTold` | The one-time line at the first sparkle ever shown has been said |
| `interactOffTold` | The one-time line that the Interact Key is off on keyboard has been said |
| `devLog`, `devLogRun`, `watch` | The log: a working build's, or a tester build's, which every beta and release is. A tester build's holds the character's class, race, level and professions, the options and settings sparkles depend on, each option changed, each object looted (its ID, name, loot, what it meant, and the map and spot where the player stood), the zones, sharing, speed and errors. Characters are numbered, not named; the text of a game error can still hold another player's name |
| `characters` | Tester build: how many characters have been numbered |

`Sparklescope6000CharDB`, per character: the options (toolkit decision 0090).

| Key | Holds |
|---|---|
| `schema` | The same layout number, kept per character |
| `nodes`, `chests`, `bobber` | The kinds that sparkle; `nodes` is herbs and ore, each shown only with its profession |
| `announceChests` | Show Chat Alerts: say a line when a chest not on the list, found or shared is opened and learned |
| `character` | Tester build: this character's number on the account |

## Sharing

Prefixes `Sparkle1` and `Sparkle1D` (the addon's name is 16 characters, the most a prefix may have). A row is `{ k = "chest", o = objectID }`; a receiver keeps it only if `o` is a whole number. Nothing else of a find is sent: no names, places or times. The exchange itself carries one collection ID for the whole account, so others can tell its characters are one player; with Share My Finds off, one switch for the account (toolkit decision 0103), it is not sent.

## Known gaps

| Gap | Who can reach it today | What would make it worth fixing |
|---|---|---|
| A shared chest row is checked only as a whole number: the client has no list of objects to check it against, so a peer can teach any object with the plain interact cursor (a chair) as a chest, and shared rows never expire and have no cap | Party, guild and friends who run the module; an honest wrong row needs only a learning bug, which tests/learn_spec.lua guards | A report of a wrong sparkle that came from sharing. Then: count a shared row only after this client has seen that object show the interact cursor and open loot, or a cap and a way to forget shared chests. Nothing hides a shared chest today short of turning Chests off |

## Chest list

`Data/Chests.lua` (`ns.chestList`) holds the object IDs of lootable world objects that are not herbs, ore or quest objects: 241 at Forever build 1.60.1.71139. An object whose loot is only quest drops (a negative chance in `gameobject_loot_template`, with no coins) is a quest object and keeps the game's own sparkle; 316 such objects, Darkshire's Storage Chest (1560) among them, were on the list and sparkled until 2026-11-27. An object flagged to open only on a condition (`GO_FLAG_INTERACT_COND`, flags 0x4) opens only for a player on its quest, and the server then marks it to sparkle (cmangos mangos-classic `GameObject::ActivateToQuest`, `GO_DYNFLAG_LO_SPARKLE`), so it is a quest object too, whatever else it drops; 82 such objects, Mathystra Relic (12654) and Sapphire of Aku'Mai (178184) among them, were on the list and sparkled until 2026-12-07. vmangos has 24 of them and agrees on 23; it gives the other, Hive'Ashi Pod (178553), only a quest drop. Another 24 with no loot in cmangos are left out by ID (`NO_LOOT` in `tools/chests.py`): the second emulator database, vmangos (release db-917b123, checked 2026-11-29), gives 19 of them no loot either and the other 5 only quest drops. Kept, since nothing settles them: 6 that vmangos gives loot (123330, 153462, 178464, 178504, 178664, 178665) and 47 that it does not have (snapshot db-f57cf82, checked 2026-12-07). None of these was opened in a Forever log. No in-game check tells a chest from a chair before it is opened (tested 2026-11-27: the Opening spell's range, the world-loot and loot checks, and the cursor's tooltip all came back empty on herbs and a Food Crate, and no event marks an object coming into range), so the list is the only way a chest sparkles before anyone has opened one of its kind. It is on for everyone, an exception to kit standards rule 11 (docs/design.md, "Chests").

It is generated by `tools/chests.py`, never edited by hand, from two inputs downloaded by hand and not committed: cmangos classic-db's `gameobject_template` (GPL-3.0, the same licence as this addon; type 3 is the game's lootable-object type) and the Forever client's `Lock` table from wago.tools, which marks the locks that need Herbalism or Mining (`LockType` 2 and 3), plus its `gameobject_loot_template` for quest-only loot. The generator adds new IDs by itself and refuses to drop any without `--accept`. Forever's own new chests are not in it; learning on open and friends' finds cover those. Rebuild it when a game build changes the objects.

## TOC icon

`Interface\Icons\INV_Misc_Spyglass_02`, a spyglass, for a scope: file 134441 in the community listfile (wowdev/wow-listfile). Not yet looked at in the AddOns list.
