# Data

`Sparklescope6000DB`, account-wide: the options every character shares unless it keeps its own, what the account found and learned, and what is said once.

| Key | Holds |
|---|---|
| `schema` | Saved data layout number (9). A save from before layout 7, the first beta's, starts fresh. 8 clears the found chests, which held books and quest objects saved before those were told apart, and what sharing kept. 9 moves the options here from the first character that logs in |
| `heldCVars` | The kit's note of the game settings still held when a reload came in combat or on the gamepad interface, read and cleared at the next load |
| `nodes`, `chests`, `bobber` | The kinds that sparkle. `nodes` is herbs and ore, each shown only with its profession |
| `holdInteract` | Auto Enable Interact Key: hold Enable Interact Key on with keyboard and mouse while any kind is on |
| `announceChests` | Show Chat Alerts: say a line when a chest neither on the list nor found before is opened and learned, only while Chests and Containers is on |
| `found.chests[objectID]` | Chests this account opened and learned (`true`), never shipped or sent. One a later chest list covers stays, and does no harm. Dropped when opened again with Tinkering, or when its loot holds a quest item or is a book |
| `platesTold` | The one-time object plates line has been said |
| `firstSparkleTold` | The one-time line at the first sparkle ever shown has been said |
| `chestsHiddenTold` | The one-time line that chests do not sparkle in a dungeon has been said |
| `onceKeys` | The kit's list of the once-only flags above, so a working build can clear them and say each line again |
| `log`, `logLevel` | The log the kit keeps, one text a session (toolkit `docs/rules.md`, "Working build"). A beta's adds, from this addon, each setting changed, why a picked object did not sparkle (once a session for each object and reason), and each world object looted, picked or not, with its spot, except a picked herb or ore and the bobber, which leave no line (docs/design.md, "How each kind is recognized"). The `state` line holds the options and the game settings sparkles depend on. Outside a working build characters are numbered, not named |
| `characters` | How many characters have been numbered, for the log |

A save from a working build of 2026-11-26 or 27 can also hold `devLootSparkles`, `devOutline`, `devOutlineMode`, `devLook`, `devEffect` and `enabled`. Nothing reads them and no released build wrote them, so nothing clears them.

`Sparklescope6000CharDB`, per character.

| Key | Holds |
|---|---|
| `schema` | The same layout number, kept per character |
| `character` | This character's number on the account, for the log |
| `characterSettings` | Character Specific Settings: this character uses its own options in place of the account's. Off until the player turns it on |
| `settings` | This character's own options, under the account's keys. Starts from the account's the first time, and is kept while Character Specific Settings is off |

## Known gaps

| Gap | Who can reach it today | What would make it worth fixing |
|---|---|---|
| An account file lost on its own resets the options: the character's copy is cleared without being read | A player who deletes only the account's file, on the first login after the options moved (layout 9) | A report of it. Then: the kit runs the account's steps for a table with no number |
| A new character that logs in first after layout 9 brings no options, so the choices other characters made are dropped | A player who updates and logs in on a brand new character before any other. Five checkboxes to set again, once | A report of it. Then: wait to move until a character that has options logs in |
| A quest object opened on its quest, whose loot happened to hold no quest item, is learned as a chest and sparkles for players not on the quest | A player on Kim'jael's quest who opens Kim'jael's Equipment (153123): four quest items at 25% each beside ordinary loot (cmangos classic-db), the only such object in it. Not seen in game | An `object looted` line with that ID and `outcome=learned`. Then: leave it out by ID |

## Chest list

`Data/Chests.lua` (`ns.chestList`) holds the object IDs of lootable world objects that are not herbs, ore or quest objects: 241 at Forever build 1.60.1.71346, whose `Lock` table is byte for byte 71139's.

- Left out as quest objects, which keep the game's own sparkle:
  - loot that is only quest drops (a negative chance in `gameobject_loot_template`, no coins), such as Darkshire's Storage Chest (1560);
  - objects flagged to open only on a condition (`GO_FLAG_INTERACT_COND`, flags 0x4), such as Mathystra Relic (12654). They open only for a player on their quest, and the server then marks them to sparkle (cmangos mangos-classic `GameObject::ActivateToQuest`, `GO_DYNFLAG_LO_SPARKLE`). vmangos, the second emulator database, has 24 of these 82 and agrees on 23; it gives Hive'Ashi Pod (178553) only a quest drop.
- Left out by ID (`NO_LOOT` in `tools/chests.py`): 24 with no loot in cmangos. vmangos (release db-917b123, checked 2026-11-29) gives 19 of them no loot and 5 only quest drops.
- Listed but never shown (`SET_OUT` in `Finds.lua`): 15 kinds of food and drink set out on tables, such as Festive Mug (180905) and Harvest Boar (180372). Leaving them off the list would not be enough, because opening one would teach it. Found by the names and loot of 198 of the 241 (Wowhead Classic, 2026-12-31). The other 43 have no page there.
- Kept, since nothing settles them: 6 that vmangos gives loot (123330, 153462, 178464, 178504, 178664, 178665) and 47 it does not have (snapshot db-f57cf82, checked 2026-12-07). None was opened in a Forever log.
- No in-game check tells a chest from a chair before it is opened (docs/design.md, "How each kind is recognized"). So the list is the only way a chest sparkles before anyone has opened one of its kind.

Generated by `tools/chests.py`, never edited by hand:

- Inputs, downloaded by hand and not committed:
  - cmangos classic-db's `gameobject_template` (GPL-3.0, this addon's licence; type 3 is the game's lootable-object type) and its `gameobject_loot_template`, for quest-only loot;
  - the Forever client's `Lock` table from wago.tools, which marks the locks that need Herbalism or Mining (`LockType` 2 and 3).
- The generator adds new IDs by itself and refuses to drop any without `--accept`.
- Forever's own new chests are not in it; learning on open covers those.
- Rebuild it when a game build changes the objects.

## TOC icon

`Art/Icon.tga`, the logo at 128 px. Both are built from `docs/logo-ink.png` by the kit's `tools/logo/logo.py` with `--ink --crop 655 503 1575`: the drawing fills 77% of the sheet's width, as Tackletron's float fills its height, and its top margin is 1.62 times its bottom one, so it sits a little low.
