# Data

`Sparklescope6000DB`, account-wide: what the account found and learned, and what is said once.

| Key | Holds |
|---|---|
| `schema` | Saved data layout number (7); the kit runs each migration step in order: 2 numbers found chests for the share, 3 folds `herbs` and `ore` into `nodes`, 4 moves the options to each character, 5 drops the source level, 6 does nothing now, 7 drops `interactOffTold` |
| `heldCVars` | The kit's note of the game settings still held when a reload came in combat or on the gamepad interface, read and cleared at the next load |
| `newCharacter` | The account's options before step 4, copied to each character on its first load. It, the account and a character can hold an old `shareFinds`; nothing reads it |
| `found.chests[objectID]` | Chests this account opened: `{ rev = revision }`; never shipped. A save may hold a `t` (older builds, migration step 2); nothing reads it |
| `shared.chests[objectID]` | Chests a group, guild or friend opened (`true`); kept apart from found. One this account then opens becomes its own find and is sent; only rows it has not opened are never sent on. Dropped when this account opens it and its loot holds a quest item |
| `exchange` | The share's collection ID, revision and each peer's cursor (toolkit docs/sharing.md) |
| `platesTold` | The one-time object plates line has been said |
| `firstSparkleTold` | The one-time line at the first sparkle ever shown has been said |
| `chestsHiddenTold` | The one-time line that chests do not sparkle in a dungeon has been said |
| `onceKeys` | The kit's list of the once-only flags above, so a working build can clear them and say each line again |
| `devLog`, `devLogRun`, `devLogKind`, `watch` | The log: a working build's, or a tester build's, which every beta and release is. A tester build's holds the character's class, race, level and professions, the options and settings sparkles depend on, each setting changed, why a picked object did not sparkle (once a session for each object and reason), each world object looted, picked or not, with its spot, except a picked herb or ore and the bobber, which leave no line (docs/design.md, "How each kind is recognized"), the zones, sharing, speed and errors. Characters are numbered, not named; the text of a game error can still hold another player's name. `devLogKind` says which build wrote the log: a tester build empties a working build's, whose lines name the character |
| `characters` | Tester build: how many characters have been numbered |

`Sparklescope6000CharDB`, per character: the options (toolkit decision 0090).

| Key | Holds |
|---|---|
| `schema` | The same layout number, kept per character |
| `nodes`, `chests`, `bobber` | The kinds that sparkle; `nodes` is herbs and ore, each shown only with its profession |
| `holdInteract` | Auto Enable Interact Key: hold Enable Interact Key on with keyboard and mouse while any kind is on |
| `announceChests` | Show Chat Alerts: say a line when a chest not on the list, found or shared is opened and learned, only while Chests and Containers is on |
| `character` | Tester build: this character's number on the account |

## Sharing

- The share's name is `Sparkle` (`Finds.lua`). The kit builds its message prefixes from it (`Share.lua`, `NewShare`). The addon's name is 16 characters, the kit's prefix limit (`Share.lua`, `MAX_PREFIX_LENGTH`; Blizzard's docs state none, `ChatInfoDocumentation.lua:469-482`).
- A row is `{ k = "chest", o = objectID }`. A receiver keeps it only if `o` is a whole number.
- Nothing else of a find is sent: no names, places or times.
- The exchange carries one collection ID for the whole account, so others can tell its characters are one player. Finds are always sent and always taken in (toolkit decision 0126).

## Known gaps

| Gap | Who can reach it today | What would make it worth fixing |
|---|---|---|
| A found chest a later chest list covers stays in `found.chests` and is still offered to peers | Saves that hold a found ID the shipped list also has. Harmless: a receiver drops listed IDs (`Finds.lua`, `merge`) | A share's size mattering. Then: a migration step at each regeneration; the kit's "Data" rules conflict on a load-time drop |
| A shared chest row is checked only as a whole number: the client has no list of objects to check it against, so a peer can teach any object with the plain interact cursor (a chair) as a chest, and shared rows never expire and have no cap | Party, raid, dungeon-finder and battleground groups, guild and friends who run the module; an honest wrong row needs only a learning bug, which tests/learn_spec.lua guards | A report of a wrong sparkle that came from sharing. Then: count a shared row only after this client has seen that object show the interact cursor and open loot, or a cap and a way to forget shared chests. A shared chest is dropped only when this account opens it and its loot holds a quest item; nothing else hides one short of turning Chests and Containers off |
| A shared quest object dropped that way comes back when another peer who holds it sends it, or its first sender sends it again | A player with two or more sharing peers who learned the same wrong object. Not seen in game | A report of one that came back. Then: keep the dropped IDs and skip them in `merge` |
| A quest object opened on its quest, whose loot happened to hold no quest item, is learned as a chest and sparkles for players not on the quest | A player on Kim'jael's quest who opens Kim'jael's Equipment (153123): four quest items at 25% each beside ordinary loot (cmangos classic-db), the only such object in it. Not seen in game | An `object looted` line with that ID and `outcome=learned`. Then: leave it out by ID |

## Chest list

`Data/Chests.lua` (`ns.chestList`) holds the object IDs of lootable world objects that are not herbs, ore or quest objects: 241 at Forever build 1.60.1.71346, whose `Lock` table is byte for byte 71139's.

- Left out as quest objects, which keep the game's own sparkle:
  - loot that is only quest drops (a negative chance in `gameobject_loot_template`, no coins), such as Darkshire's Storage Chest (1560);
  - objects flagged to open only on a condition (`GO_FLAG_INTERACT_COND`, flags 0x4), such as Mathystra Relic (12654). They open only for a player on their quest, and the server then marks them to sparkle (cmangos mangos-classic `GameObject::ActivateToQuest`, `GO_DYNFLAG_LO_SPARKLE`). vmangos, the second emulator database, has 24 of these 82 and agrees on 23; it gives Hive'Ashi Pod (178553) only a quest drop.
- Left out by ID (`NO_LOOT` in `tools/chests.py`): 24 with no loot in cmangos. vmangos (release db-917b123, checked 2026-11-29) gives 19 of them no loot and 5 only quest drops.
- Kept, since nothing settles them: 6 that vmangos gives loot (123330, 153462, 178464, 178504, 178664, 178665) and 47 it does not have (snapshot db-f57cf82, checked 2026-12-07). None was opened in a Forever log.
- No in-game check tells a chest from a chair before it is opened (docs/design.md, "How each kind is recognized"). So the list is the only way a chest sparkles before anyone has opened one of its kind. It is on for everyone, an exception to kit rule 11.

Generated by `tools/chests.py`, never edited by hand:

- Inputs, downloaded by hand and not committed:
  - cmangos classic-db's `gameobject_template` (GPL-3.0, this addon's licence; type 3 is the game's lootable-object type) and its `gameobject_loot_template`, for quest-only loot;
  - the Forever client's `Lock` table from wago.tools, which marks the locks that need Herbalism or Mining (`LockType` 2 and 3).
- The generator adds new IDs by itself and refuses to drop any without `--accept`.
- Forever's own new chests are not in it; learning on open and friends' finds cover those.
- Rebuild it when a game build changes the objects.

## TOC icon

`Art/Icon.tga`, the logo at 128 px. Both are built from `docs/logo-ink.png` by the kit's `tools/logo/logo.py` with `--ink --crop 655 503 1575`: the drawing fills 77% of the sheet's width, as Tackletron's float fills its height, and its top margin is 1.62 times its bottom one, so it sits a little low.
