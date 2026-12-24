# Archive

Mac apps that are no longer built. Their source is kept because it still works and
could come back, but they aren't in `build.sh`'s table, so neither `build.sh` nor
Widget Bar's Update from GitHub builds or installs them, and nobody checks them
after a change to `Shared/`.

Archiving an app doesn't remove a copy that's already installed. To do that, quit it,
delete it from `~/Applications`, and if you like, clear its saved settings with
`defaults delete` and its bundle id.

To bring one back, move its folder up into `desktop_widget/`, put its line back in the
`CLOCKS` table in `build.sh`, and add it to the lists of apps again in this folder's
parent `README.md`, the top `README.md`, `CLAUDE.md` and `GEMINI.md`. Build it before
anything else, in case `Shared/` has moved on without it.

## Hull Down

A first-person tank battle with a stick to each tread, in `HullDown/`. Archived in
December 2026 because Tall Order, which has tanks as well as walkers, is the better
game. The two share `Shared/Voxel` and `Shared/Pixels`, which stay where they are.
Installed, it is `~/Applications/HullDown.app`, with its settings in
`com.mbolding.hulldown`. Its line in the table was:

```
  HullDown HullDown     com.mbolding.hulldown      "Hull Down"
```

How it plays and how it's made:

- Five battlefields, with the enemy tanks coming in three groups on each, and a landship on the last. A tank's armour is **thick in front and thin at the sides and back**, yours and theirs, and the ground stops shells. So keep your front to them, and load behind a ridge with only the turret showing over it: **HULL DOWN** lights up on the dash when an enemy can see no more of you than that.
- **Aiming**: the gun lays its own range, so you only point it. The ring round the sight is how far a shot may stray, wide on the move and after a shot, and closing in a second or so when you hold still; holding the trigger down gets nowhere. A shell takes a second or two to arrive, so aim ahead of anything moving: on easy and normal a small blinking cross shows where. An enemy's gun glows, with two beeps, just before it fires. Hits in a row pay up to five times over, until a miss.
- With a controller: a **stick for each tread**, or **one stick** (chosen on the title screen, or in the Game menu), and the D-pad always drives on its own. **R** or any face button fires, **L** zooms the sight, further the harder it's squeezed, **Start** pauses and **Select** pauses, and then gives up. On the keyboard: the arrows or WASD, **Space** or **Z** fires, **Shift** or **X** zooms, Return pauses.
- A white crate under a green light, dropped between groups when you're the worse for wear, mends 40 of your armour. Scouts can be run over. Losing starts the same field again, with the score back at nothing.
- The **Game** menu can start at any field, skip to its last group (**⌘B**), and turn off the music (**⇧⌘M**), the engine, the sound effects, the rumble and the old monitor's lines and glow.
- Like Copperhead it has no picture or sound files and draws into a 384 x 216 picture in memory. The ground (`Shared/Voxel/Land.swift`, shared with Tall Order as are the next two) is a square kilometre of heights drawn a column of the screen at a time, as the voxel landscapes of 1992 were, with the tanks and trees (`Solids.swift`) set into it by `Outlook.swift`. The rules are in `Battle.swift`, the fields in `Fields.swift` and a bot that plays in `Bot.swift`: it drives behind the title, and stands in for a fair player, one who sits still and one who only holds the trigger (who should never win) when checking the balance. All but `App`, `Cabinet`, `Pads`, `Sound` and `Icon` uses only Foundation; keep it that way.
