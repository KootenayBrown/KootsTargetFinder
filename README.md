# Koot's Target Finder

Created by **Kootenay Brown**

A small target finder for World of Warcraft: Forever. Type a name (or just a few letters), spam click **Find**, and when the mob is in range it gets targeted and a skull is placed over its head, with a raid warning sound.

## What this addon is and isn't

**What it is:** a targeting tool. Type a name, or click a quest mob in the Quests panel, spam-click Find, and the closest match is targeted, marked and (if you choose) hit with your spell.

**What it isn't:**
- **A quest helper.** The Quests panel only lists "slay" objectives from your quest log. Quests where you collect items ("8 Bear Hides"), and named mobs that drop a quest item, aren't listed, because the quest log doesn't say which mob drops what. Type those mob names in the search box instead.
- **A way to pick one of several mobs with the same name.** Find always takes the closest one. WoW: Forever doesn't let addons target a specific unit from a list.
- **A direction finder.** Addons can't see where a mob is. Use Ping on Find to spot a live mob, or Walk to target to have the game walk you there.
- **A corpse finder.** The game's /target doesn't reliably pick up dead mobs.

## Opening it

- **Version:** shown in the title bar, after "Koot's Target Finder" (shortened or hidden if the window is too narrow for it).

- **Koot's minimap button:** one button, the Koot's crosshair logo, on the edge of the minimap, shared by every Koot's addon you have. By default it sits at the **bottom-left of the minimap ring**. Left-click it for a menu of your Koot's addons, then click **Koot's Target Finder** to show or hide the window (right-click the entry for its settings). It is also in the game's addon menu beside the minimap.
- **Chat command:** type `/tfind` (or `/ktf`) to show or hide the window.
- **Start a search directly:** type `/tfind <name>`, for example `/tfind Hogger`. This opens the window and sets the name.
- **Can't find the minimap button?** Type `/tfind minimap` to turn it back on.
- **Options:** Esc > Options > AddOns > **Koot's Addons** (or `/koots`) holds the shared minimap button setting, the list of your Koot's addons, and a page for each addon.
- **Lock:** click **Lock** in the title bar once the window is where you want it. It can't be moved or resized until you click **Unlock** (or type `/tfind lock`).
- **Mob info:** directly under your target's name in the list: level, rank, creature type, melee or caster, and skinning hints. Out of combat only (the game hides this during combat).
- **Recent searches:** click the arrow at the right end of the search box to pick one of your last 5 searches that found something.
- **Found sound:** click the speaker icon in the title bar to pick Raid warning, Ready check, Alarm or Off.
- **Settings (gear icon, bottom right):** pick a **cast spell** from the offensive spells your character knows, or type one. Saved per character and per spec. **Ping the mob when Find targets it** pings the found mob once so you can spot it. **Walk to target with my Interact key** turns the game's Click-to-Move on while the window is open, so your Interact With Target key (bind it in Keybindings > Targeting) walks you to the found mob, then loots and skins it. Your own setting comes back when the window closes. The **Background opacity** slider at the bottom fades all panel backgrounds (20% to 100%). With **Cast my spell on Find** checked, the first Find press finds and marks the mob, and the next press casts your spell on it (the button reads "Cast <spell>"). It never casts on friendly NPCs, players or corpses. **Pets:** with a pet out, the list also has **Pet: Attack** and **Pet: Attack +** each of your pet's abilities (Firebolt, Torment, Growl...). Pick one and the next press sends your pet in and uses that ability (the button reads "Pet: Attack + <ability>"). The choice is remembered per pet type, so your Imp and Voidwalker each keep their own.
- **Quests (! icon, bottom right, or `/tfind quests`):** lists the kill and collect objectives of your quests in the current zone, with live progress (the "This zone" button switches to all zones). Click one to search for its mob, then press Find. For an item to collect, the search switches to the mob that drops it as soon as one is in view (items from herbs or chests have no mob to find). When the quest words it differently from the mob's name ("Servants of Grol Freed"), the search switches to the real name ("Servant of Grol") as soon as one is in view. Finished kills turn green. Drag its bottom-right corner to resize it.
- **Cast toggle (spell icon next to Clear):** click to turn casting on Find on or off without opening Settings. Gold border = on, grey = off. Your chosen spell is kept. When Find reads "Cast <spell>" and the mob is out of range, the button turns dim red.
- **Exact:** the button in the title bar, left of Lock. Gold = on (only the full, exact name matches), grey = off (a few letters work). Also `/tfind exact on` / `off`.
- **Mark your own target:** click a mob or player yourself, then press Find. The button reads **Mark**: it puts your marker on that target and makes its name the search, so the next Find finds the next one of the same name. When that mob dies (or you deselect it), the search clears right away, so you can click your next mob and press Mark again (in combat the button catches up when combat ends). Typing a new search goes back to Find, even with something still targeted.
- **Marker:** the icon button right of Clear shows which marker Find places (Skull by default). Click it and pick any of the 8 markers, or None for no marker.
- **Clear:** resets everything from the previous search. It removes the marker from your current target, clears your target, empties the search box and the list, and sets the marker back to Skull.
- **Resize:** drag the bottom-right corner of the window. A taller window shows more list rows (up to 25).
- **Window off screen?** Type `/tfind reset` to move it back to the center at the default size.

## Using it

1. Type a name in the box and press **Enter**, or use `/tfind <name>`.
2. Click **Find** repeatedly (or use the keybind macro). Each click clears your target and looks for the name nearby.
3. When it finds a match, the status line turns green, a skull is placed on the mob and a raid warning sound plays.

A few letters work. Find only targets a unit whose name contains exactly what you typed. The game's /target matches from the start of a name, but when the nearby list can see a match, Find uses its full name, so letters from anywhere in the name work ("swoop" finds Dread Swoop). Forever players are found by their first name, so type a player's first name (a last name still finds them in the nearby list).

### Nearby list

Under the Find button is a list of every match the addon can see on nameplates around you (up to 25; resize the window to see more).

- **Your current target is highlighted green** in the list (with "(target)").
- The list is for information only. WoW: Forever does not let addons target one specific unit when several share a name, so Find always targets the closest match.
- Players show their guild next to their name, under the Guild column.
- Friendly NPCs (guards, vendors) only show when friendly NPC nameplates are turned on in the game's options.
- **Letters from the middle of a name** ("horror" for Carrion Horror) need **enemy nameplates on**: the game's /target only matches the start of a name, and the addon reads the full name from the nameplate. With nameplates off, type the start of the name. Nameplates only appear for mobs that are close and in view, so for a mob far away, type the start of its name.
- The full list needs **nameplates turned on** and only sees units within nameplate range. With nameplates off, Find still works and the list shows your current target when it matches.
- The list updates out of combat only. During combat it shows "paused".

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
| `/tfind settings` | Open the settings panel (cast spell) |
| `/tfind quests` | Show or hide the quest sidekick |
| `/tfind reset` | Move the window back to center |
| `/tfind help` | List commands and credits in chat |

## Koot's minimap button

- Left-click: menu of your Koot's addons. Click an entry to open it, right-click it for its settings.
- Right-click: Koot's Addons in Options
- Drag: move the button around the minimap edge (position is saved)

## Notes and limits

- **Combat:** Clicking Find still targets in combat. The automatic skull is placed only out of combat, because the game hides NPC names from addons during combat.
- **Groups:** In a party or raid you must be the leader or have assist to place markers. Solo it always works.
- **Clicking Find clears your current target** each time. That is how it avoids marking the wrong mob when nothing matches.
- Settings (search name, window position, minimap position) are saved per account.
- With the window closed and no search, the addon does no scanning at all. With a search set, it keeps scanning so a keybound Find still works.

## Installation

Unzip into:

```
World of Warcraft\_forever_\Interface\AddOns
```

The final path should be `...\AddOns\KootsTargetFinder\KootsTargetFinder.toc`.
