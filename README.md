# Koot's Target Finder

Created by **Kootenay Brown**

A small target finder for World of Warcraft: Forever. Type a name (or just a few letters), spam-click **Find**, and when the mob is in range it gets targeted, your raid marker goes over its head and your found sound plays.

## What this addon is and isn't

**What it is:** a targeting tool. Type a name, or click a quest objective in the Quests panel, spam-click Find, and the closest match is targeted, marked and (if you choose) hit with your spell or your pet.

**What it isn't:**
- **A full quest helper.** The Quests panel lists the kill and collect objectives in your quest log. Quests with no mob to find (talk to someone, go somewhere, items from herbs or chests) aren't something Find can help with.
- **A way to pick one of several mobs with the same name.** Find always takes the closest one. WoW: Forever doesn't let addons target a specific unit from a list.
- **A direction finder.** Addons can't see where a mob is. Use Ping on Find to spot a live mob.
- **A corpse finder.** The game's /target doesn't reliably pick up dead mobs.
- **A settings changer.** The addon never changes your game settings or keybindings.

## Opening it

- **Koot's minimap button:** one button, the Koot's crosshair logo, on the edge of the minimap, shared by every Koot's addon you have. Left-click it for a menu of your Koot's addons, then click **Koot's Target Finder** to show or hide the window (right-click the entry for its settings). Hover it to see each addon's version. It is also in the game's addon menu beside the minimap.
- **Chat command:** type `/tfind` (or `/ktf`) to show or hide the window.
- **Start a search directly:** type `/tfind <name>`, for example `/tfind Hogger`.
- **Can't find the minimap button?** Type `/tfind minimap` to turn it back on.
- **Options:** Esc > Options > AddOns > **Koot's Addons** (or `/koots`) holds the minimap button setting, the list of your running Koot's addons, and a page for each addon. Target Finder's page explains each feature and has an **Open settings** button.

## The window

The window has one fixed size.

- **Find / Mark / Cast button:** see Using it, below.
- **Clear:** removes your marker wherever it is, clears your target, and empties the search box and the list. Your marker choice stays.
- **Spell icon (next to Clear):** left-click turns casting on Find on or off (gold border = on, grey = off). Right-click opens Settings to change the spell. When the button reads "Cast <spell>" and the mob is out of range, it turns dim red.
- **Marker (the skull at the end of the row):** shows which marker Find places (Skull by default). Click it and pick any of the 8 markers, or None.
- **Speaker (title bar):** one click turns the found sound on or off. Pick the sound in Settings.
- **Exact (title bar):** gold = only the full, exact name matches; grey = a few letters work. Also `/tfind exact on` / `off`.
- **Lock (title bar):** stops the window from being dragged. Also `/tfind lock`.
- **Recent searches:** click the arrow at the right end of the search box to pick one of your last 5 searches.
- **Mob info:** under your target's name in the list: level, creature type, and melee or caster on the first line; notes (Elite, Rare, Skinnable, Possibly skinnable) on a second line. Out of combat only.
- **Window off screen?** Type `/tfind reset` to move it back to the center.

## Using it

1. Type a name in the box and press **Enter**, or use `/tfind <name>`.
2. Click **Find** repeatedly (or use the keybind macro). Each click clears your target and looks for the name nearby.
3. When it finds a match, the status line shows FOUND, your marker goes on the mob and your found sound plays. With Ping on, it gets the Attack ping.
4. When the mob you found dies while it's still your target, the status line says "Mob killed." From a quest with more to do, it adds "Press Find to go to the next mob."

A few letters work. The game's /target matches from the start of a name, but when the nearby list can see a match, Find uses its full name, so letters from anywhere in the name work ("swoop" finds Dread Swoop). Forever players are found by their first name.

- **Mark your own target:** click a mob or player yourself and the button reads **Mark**. Mark puts your marker on it, pings it (if Ping is on) and makes its name the search. When that mob dies (or you deselect it), the search clears right away, so you can click your next mob and press Mark again.
- **Cast on Find:** with a spell picked and casting on, the first press finds and marks the mob, then the button reads "Cast <spell>" and the next press casts it. It never casts on friendly NPCs, players or corpses. **Pets:** with a pet out, the list also has **Pet: Attack** and **Pet: Attack +** each of your pet's abilities (Firebolt, Torment, Growl...); the next press sends your pet in and uses that ability. The choice is remembered per pet type.

### Nearby list

Under the Find button is a list of every match the addon can see on nameplates around you.

- **Your current target is highlighted green** (with "(target)").
- The list is for information only: Find always targets the closest match.
- Players show their guild.
- Friendly NPCs only show when friendly NPC nameplates are turned on in the game's options.
- **Letters from the middle of a name** need **enemy nameplates on**. With nameplates off, type the start of the name; Find still works and the list shows your target when it matches.
- The list updates out of combat only. During combat it shows "paused".

## Quests panel

Open it with the **!** icon (bottom right) or `/tfind quests`.

- Lists the kill and collect objectives of your quests, with live progress. **This zone** shows only this zone's quests and your class quests; click it for all zones.
- Click an objective to search for its mob, then press Find. An item named after its owner (Ataeric's Staff) searches for that mob, even when the quest misspells the name. Other items say "Looking for the mob that drops ..." until one is in view.
- **Search:** type in the Search quests box at the top to find a quest by name. While it has text it looks through your whole quest log, any zone. The X, or closing the panel, clears it.
- **Link in chat:** with the chat box open, click a quest's name to put its clickable quest link in chat.
- Quests still in progress are at the top. Finished quests stay in the list, green with a check, below them, until you turn them in. Finished objectives can still be clicked to farm more.
- The panel sits under the window at the same width. Drag either bottom corner to make it taller, up to twice the window's height and never past the bottom of the screen. Scroll with the mouse wheel for the rest.

## Settings

Open them with the gear icon (bottom right), `/tfind settings`, or by right-clicking the spell icon.

- **Cast my spell on Find:** pick one of your offensive spells or your pet's abilities, or type a spell name. Saved per character and per spec.
- **Found sound:** Raid warning, Ready check or Alarm. Each plays when picked. The speaker on the title bar turns it on or off.
- **Ping the mob when Find targets it:** the Attack ping, once, when Find finds a live mob.
- **Background opacity:** fades all panel backgrounds (20% to 100%).

### Keybinding

Make a macro with this line, put it on an action bar and bind that slot to a key:

```
/click KootsTargetFinderFindButton LeftButton 1
```

## Commands

| Command | What it does |
|---|---|
| `/tfind` | Show or hide the window |
| `/tfind <name>` | Search for a name |
| `/tfind exact` | Exact match: switch it, or use `/tfind exact on` / `/tfind exact off` |
| `/tfind minimap` | Show or hide the Koot's minimap button |
| `/koots` | Open Koot's Addons in Options |
| `/tfind lock` | Lock or unlock the window |
| `/tfind settings` | Open the settings panel |
| `/tfind quests` | Show or hide the Quests panel |
| `/tfind reset` | Move the window back to center |
| `/tfind help` | List commands, version and credits in chat |

## Koot's minimap button

- Left-click: menu of your running Koot's addons. Click an entry to open it, right-click it for its settings.
- Right-click: Koot's Addons in Options.
- Drag: move the button around the minimap edge (position is saved).

## Notes and limits

- **Combat:** Find still targets in combat. The automatic marker is placed only out of combat, because the game hides NPC names from addons during combat. Buttons the game locks in combat catch up when it ends.
- **Groups:** in a party or raid you must be the leader or have assist to place markers. Solo it always works.
- **Clicking Find clears your current target** each time. That is how it avoids marking the wrong mob when nothing matches.
- Settings (search name, window position, minimap position, sound) are saved per account; the cast spell per character.
- With the window closed and no search, the addon does no scanning at all.

## Installation

Unzip into:

```
World of Warcraft\_forever_\Interface\AddOns
```

The final path should be `...\AddOns\KootsTargetFinder\KootsTargetFinder.toc`.
