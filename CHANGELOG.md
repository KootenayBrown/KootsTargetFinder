# Changelog

## 1.31.0

Changes for v1.31.0
- Quests panel search: type in the new search box to find a quest by name in your whole quest log, any zone. The X or closing the panel clears it.
- Quest links in chat: with the chat box open, click a quest's name in the Quests panel to put its clickable link in chat.
- Tidier panels: scroll bars show only when a list is longer than its panel, and Settings shows the addon's version next to its title.

## 1.30.1

Changes
- Mob killed: when the mob you found dies, the window says "Mob killed." From a quest with more to do, it adds "Press Find to go to the next mob."
- Quests panel: finished quests stay in the list, below the ones still in progress. The panel sits under the window at the same width; drag a bottom corner to make it taller (up to twice the window's height) and scroll for the rest.
- Window: one fixed size, with the version moved to the Koot's minimap tooltip. Your target's notes (Elite, Rare, Skinnable) get their own line, so nothing is cut off.
- Casting and alerts: right-click the spell icon next to Clear to change the spell. The speaker turns the found sound on or off; pick the sound in Settings. Ping on Find always uses the Attack ping.
- Your game settings are left alone: Walk to target is gone. If an earlier version left Click-to-Move changed, your own setting is put back.
- Koot's Addons: the minimap menu lists every Koot's addon you have running, and Target Finder's Options page explains each feature.

## 1.30.0

Changes
- Collect quests: an item named after its owner (Ataeric's Staff, Thule's Head) searches for that mob right away, and finds Archmage Ataeric or Thule Ravenclaw when in view, even when the quest log misspells the name (Corma's Heart finds Comar Villard). Other items say "Looking for the mob that drops ..." until one shows up.
- Quests panel: your class quests (filed under Warlock, Hunter...) now show with This zone on, wherever you are.
- Clearer messages: a faint "Type a name or click a mob" hint inside the empty search box, a blank status line until there is news, "Search cleared." after Clear, and the cleared message after your Mark mob dies in bright yellow on two lines.
- Longer status messages wrap to a second line instead of being cut off in a narrow window.

## 1.29.0

New: Collect quests in the Quests panel
- Quests that ask for an item a mob drops (such as Lake Creeper Moss) are listed with your kill quests. Click one and the search switches to the mob that drops it as soon as one is in view.

New: Send your pet in
- Settings now lists your pet's abilities with the cast spells: Pet: Attack, or Pet: Attack + an ability such as Firebolt, Torment or Growl.
- After Find has found and marked the mob, the next press sends your pet in and uses that ability. Never on friendly NPCs, players or corpses.
- Remembered per pet type, so your Imp and Voidwalker each keep their own choice.

Changes
- Mark: when the mob you picked yourself dies (or you deselect it), the search clears right away, even in combat. Click your next mob and press Mark, no Clear needed. Typed and quest searches stay as they are.
- Recent searches: every mob or player you Mark is saved in the Recent searches list (the arrow beside the search box, your last 5), so you can go back to it with one click.

## 1.28.0

New: Koot's minimap button
- One minimap button for all your Koot's addons, with the Koot's logo. Left-click for a menu of them, right-click for Options.
- Replaces Target Finder's own button. Its position and shown or hidden setting carry over.
- Also listed in the game's addon menu beside the minimap.

New: Mark your own target
- Click a mob or player yourself, then press Find: the button reads Mark, puts your marker on it and makes its name the search. Handy for picking one person out of a crowd.
- Typing a new search goes back to Find, even with something still targeted.

New: Koot's Addons in Options
- Esc > Options > AddOns > Koot's Addons (or /koots): the minimap button setting, and a page for each Koot's addon.
- Lists any Koot's addon you have installed but turned off, with an Enable and reload button.

Changes
- Quests panel: clicking a quest mob now finds it even when the quest words it differently from the mob's name (for example "Servants of Grol Freed" finds Servant of Grol). The search switches to the real name of a mob in view that counts for the quest.
- Clear removes your marker wherever it is, even with something else selected, and keeps your marker choice. It no longer causes "blocked action" errors.
- Find no longer takes the marker off a mob that already wears it when it finds that mob again.
- The search history and marker lists stay solid when you fade the background, so they're easy to read, and close with Escape or a click anywhere else.
- The version is shown in the title bar instead of the Settings panel.
- Quests panel: never narrower than the main window, and only as tall as the quests it lists (up to 15 lines, then it scrolls). It shrinks when there's nothing to show.
- Less work in the background: with the window closed and no search, the addon no longer scans nameplates every second.

## 1.27.0

New: Quests panel
- Click the ! icon (or /tfind quests) to open a Quests panel under the main window.
- Shows the kill objectives for quests in your current zone, with live progress. Click a mob to search for it.
- "This zone / All zones" button, and its own resize corner.

New: Walk to target
- Settings option that lets your Interact With Target key walk you to the found mob, then loot and skin it.
- Shows which key you have bound, or where to set one.

New: Ping on Find
- Settings option that pings the mob once when Find finds it, so you can spot it. Works solo.

New: Background opacity
- Slider in Settings to fade the panels so you can see the world through them.

Changes
- The Cast button turns red when the mob is out of range.
- Settings opens on the left side of the main window.
- Clearer messages when nameplates are off or no mobs are in view.

## 1.25.2
- New cast toggle next to Clear: shows your cast spell's icon. Click it to turn casting on Find on or off without opening Settings (gold border = on, grey icon = off). With no spell chosen, it opens Settings.
- The gear moved from the title bar to the bottom right corner, beside the resize grip.
- The Settings panel shows the addon version next to its title.
- Less chat: no more chat lines for things the window already shows (Found, marker, cast spell and toggle, sound, Exact, Lock, recent history cleared). Help, warnings and the install message stay.

## 1.24.0
- New gear icon in the title bar opens a Settings panel (also `/tfind settings`).
- Cast spell: pick an offensive spell from the ones your character knows (read from your spellbook, healing and passive spells left out), or type a spell name. Saved per character and per spec.
- "Cast my spell on Find": once the found mob is targeted and marked, the next Find press casts your spell on it. The Find button shows "Cast <spell>" when the next press will cast. Never casts on friendly targets, players or corpses. Can be turned off in Settings.
- Window is a little wider (310) to fit the gear icon.

## 1.23.3
- Performance: one click on Find now does its follow-up work once (buttons fire on mouse down and up). The list sort is built once instead of every second. No double list rebuild after combat.
- Sounds this client doesn't have are left out of the speaker's choices instead of playing silence.
- A new found-flash cancels the previous one, so the border can't get stuck green.
- Removed leftover resize settings and an unused parameter. Help text updated.

## 1.23.2
- "FOUND: <name>" is shown in a larger font.
- The recent-searches button is now a gold-bordered box with a gold arrow, easier to spot.
- New Exact button in the title bar (between the speaker and Lock): gold when on, grey when off. Exact match was removed from the minimap button's right-click.
- Window is a little wider (290) to fit the title bar.

## 1.23.1
- The mob info now shows directly under your target's name in the list, in a larger font.
- Fixed: clicking the resize corner could make the window jump larger. Resizing now follows only how far you drag; a click does nothing.

## 1.23.0
- New look: dark slate window with a thin gold border, gold title and divider, crosshair logo in the title bar and on the minimap button.
- Found flash: the window border flashes green when Find lands on a match.
- Cleaner text: consistent colors, more space between list rows, faint stripes on every other row.
- Mob info line: level, rank (Elite, Rare, Boss), creature type, melee or caster, and skinning for your target ("Possibly skinnable" for Beasts and Dragonkin, "Skinnable" on a corpse the game marks as skinnable).
- Recent searches: the arrow in the search box lists your last 5 searches that found something. "Clear history" empties it.
- Distance hint: "(near)" in the list for matches within about 28 yards, when the game provides it.
- Found sound: the speaker icon in the title bar switches between Raid warning, Ready check, Alarm and Off.
- Window is slightly wider (260) to fit the title bar.

## 1.21.6
- Fixed: `/tfind exact on` put "exact on" into the search box. `/tfind exact on`, `/tfind exact off` and `/tfind exact` now work as commands.
- When Find finds nothing with nameplates off, the status line explains that only the start of a name works without nameplates.

## 1.21.5
- Code cleanup: removed unused and leftover code, merged duplicate timers and click handlers, less work per second.
- Fixed: a search like "Chiken Meatball" could announce a match on a different player named "Chiken". Matches now require exactly what you typed.
- Clear's remove-all-markers attempt only stops for good if the game blocks that specific action.
- The leftover marker on a dead target's portrait is found on any target frame layout.
- Removed the `/tfind plates` and `/tfind debug` testing commands.
- `/tfind help` now explains Find, Clear and the marker icon.

## 1.21.4
- Same features as 1.21.3. The experimental Live / Dead toggle (1.22 to 1.22.2) was removed before release.

## 1.21.3
- Searching a new name now takes the marker off the previous mob first (while it is still your target), so an old marker can't look like a match.

## 1.21.2
- Removed the #numbering from the list and from above units in the world.
- Find now works with letters from anywhere in a name ("swoop" finds Dread Swoop) when the nearby list can see the match. Without nameplates, Find still needs the start of the name.

## 1.21.1
- Fixed: a misspelled two-word search (like "Dread Sweep") could target and mark a different mob ("Dread Swoop") through a first-word fallback. Find now only targets what you typed. Players are found by first name.
- Fixed: Find with no match showed the game error "You can't do that right now." The marker is only placed when something was found.

## 1.21
- Clear is now a full reset: removes the marker from your target (whichever marker it is), clears the target, empties the search box, the list and all remembered matches, and sets the marker back to Skull.
- Clear also tries to remove every raid marker at once. If the game blocks that, the addon stops trying.

## 1.20.5
- Fixed: Clear left the marker on the mob, and the list didn't show the marker icon. Forever can hide a mob's marker from addons, so the addon now remembers which mob Find marked and Clear takes it off.

## 1.20.4
- When your marked target dies, the leftover marker on Blizzard's target portrait is hidden.

## 1.20.3
- When a marked mob dies, the list's marker icon and the Clear button now catch up within a second (WoW removes the marker on death without announcing it). Clear no longer re-marks a corpse.

## 1.20.2
- Fixed: Clear did not remove the marker. It now uses /tm with your chosen marker, which takes it off when your target is wearing it.

## 1.20.1
- Clear now also removes the marker from your current target before clearing it.

## 1.20
- Marker picker: the icon button right of Clear shows which marker Find places. Click it to choose any of the 8 markers, or None. Skull is the default. Your choice is saved.

## 1.19
- Fixed: the skull was not placed. Midnight/Forever protect the function addons used for raid markers, so Find now places the skull itself with the game's `/tm 8` command. Spamming Find keeps the skull on instead of toggling it off.

## 1.18.1
- Clear now also clears your current target.

## 1.18
- Lock button in the title bar: locks the window so it can't be moved or resized. Click Unlock to move it again. Also `/tfind lock`.
- Clear button right of Find: empties the search box, the list and the status line.

## 1.17
- Removed Guild mode (the Name/Guild button and `/tfind name`, `/tfind guild`). Search is by name only. Players still show their guild in the list.

## 1.16
- Fixed: clicking the resize corner made the window jump larger. It now only changes when you drag.
- Name and Guild column labels above the list. Guilds line up in a column just past the longest name.

## 1.15
- List rows: the guild now sits right after the name and stays there when the window is stretched.

## 1.14
- The list always shows your current target when it matches the search, even with nameplates turned off.
- With nameplates off, the header says so ("Nameplates off: showing your target only") instead of "no matches".

## 1.13
- Shows players' full first and last name (for example "FOUND: Brost Godsmack") when the game provides it.
- The list matches on the full name, so a last name finds players in the nearby list.
- `/tfind debug` shows the raw name data for your current target.

## 1.12
- The list is now information only: it highlights your current target in green (row and #number in the world).
- Removed the Next button and clicking rows. WoW: Forever does not allow addons to target one specific unit when several share a name, so those could not work reliably.

## 1.11
- Next only targets units matching the search box: it runs /target <name> without clearing first, so the game can step to another unit with that name.
- Clicking a row selects it: the row gets a blue bar and that unit's #number turns large and blue in the world.

## 1.10
- Next now uses the game's own target cycling (like Tab): each press moves your target to the next unit in view. The status line says whether it landed on a match or tells you to press Next again.

## 1.9.3
- The #number now sits to the left of the nameplate so it no longer covers the skull icon.
- A skull icon shows in the list and next to the #number on whichever unit carries the skull.

## 1.9.2
- Clicking a row moves ">" to that row and skulls it. Next moves ">" to the following match and skulls it.
- If the game blocks the skull, the reason is shown in chat instead of failing silently.

## 1.9.1
- Forever blocks targeting through nameplates, so clicking a list row or Next now puts the skull on that unit. Click the skulled unit in the world to target it.

## 1.9
- Resizable window: drag the bottom-right corner. The list shows as many rows as fit (up to 25). Size is saved; `/tfind reset` restores the default.
- Fixed: same-name units (like several "Ironforge Guard") shuffled their #numbers every second, so clicking #2 could target the wrong one. Each unit now keeps its #number while it stays in view.
- Each match shows its #number above its head in the world, so you can see which row is which.
- Your current target is shown in green in the list.

## 1.8.2
- List rows and Next now target with the same /target method as Find.
- Clicking a row shows "Clicked: <name>" on the status line.

## 1.8.1
- `/tfind debug` now lists every nameplate visibility setting the client has.
- `/tfind plates` confirms whether the game accepted the change.

## 1.8
- Next button: cycles through the nearby matches one at a time. A ">" marks the one Next will target.
- `/tfind plates` turns friendly NPC nameplates on or off (needed to list friendly NPCs such as guards).
- `/tfind debug` prints what the addon sees on nameplates, for troubleshooting.

## 1.7
- Nearby list: shows matching mobs and players from visible nameplates (up to 8). Click a row to target that exact unit, even when several share a name.
- Guild mode: search nearby players by guild name. Toggle with the Name/Guild button or `/tfind guild` and `/tfind name`.
- In Guild mode, Find targets the first nearby guild member.

## 1.6
- Removed the Enter-to-search mode from 1.5. Enter just sets the name again.
- Fixed: two-word searches like "Chiken Meatball" now fall back to the first word, so Forever players (first and last name) are found by first name.

## 1.5
- Enter to search: pressing Enter in the name box locks in the name, then each Enter press runs Find. Enter returns to normal chat when the mob is found or the window closes.

## 1.4
- Fixed: typing a new name without pressing Enter kept searching for the old name. The search now follows the box as you type.

## 1.3
- Renamed to Koot's Target Finder (folder: KootsTargetFinder)
- Second chat command is now `/ktf` (`/tfind` unchanged)

## 1.2
- Hunter's Mark icon in the in-game addon list
- Credits for Kootenay Brown on install, in the minimap tooltip and in `/tfind help`
- Added `/tfind help` command
- Added README guide

## 1.1
- Minimap button (left-click toggle, right-click exact match, drag to move)
- `/tfind minimap` to show or hide the button

## 1.0
- First release: spam-click Find button, partial or exact name search, skull on match, saved window position
