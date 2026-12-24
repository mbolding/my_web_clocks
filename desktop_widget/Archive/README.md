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
parent `README.md`, the top `README.md`, `CLAUDE.md` and `GEMINI.md`. If its `Sources.txt`
names a folder that's in `Archive/Shared/`, move that back to `Shared/` too. Build it before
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

## Reveal Codes

A Markdown editor dressed as WordPerfect 5.1 for DOS, in `Codes/`. Archived in December
2026. Markdown Editor still opens the same files. Its engine and file type, which it
shares with Pilcrow, are archived too, in `Shared/Markup/` here; its `Sources.txt` expects
them back in `desktop_widget/Shared/Markup`.
Installed, it is `~/Applications/RevealCodes.app`, with its settings in
`com.mbolding.revealcodes`. Its line in the table was:

```
  Codes   RevealCodes   com.mbolding.revealcodes   "Reveal Codes"
```

How it works:

- A Markdown editor dressed as WordPerfect 5.1 for DOS: 80 columns of grey on blue, scaled to fill the window, with nothing else on the screen but the status line, `Doc 1 Pg 1 Ln 1" Pos 1"`. Pos is in bold while bold is on at the cursor, as WordPerfect showed it. Files are plain Markdown, opened and saved like any document (**⌘N**, **⌘O**, **⌘S**, **File → Revert To**, recent files).
- The Markdown is the formatting codes. Bold shows bright, italic underlined (as a text screen showed it), code in cyan and links in yellow. Headings are bright (a top-level one in capitals), list items get a bullet or their number, a quote a bar down its side, a rule a line across, and a code block a line above and below. Each line of the file is a paragraph: Enter ends it, and wrapping is only on screen, at 6.5" between 1" margins. A dashed line marks every 54th line, a page in WordPerfect's measure.
- The cursor moves over the text only, skipping the hidden codes, and sits just before the character it's on: on a bold word's first letter it's inside the bold, and on the space after it, outside. **F6** turns bold on, you type, and **F6** again steps past the closing code, as in WordPerfect; inside bold text it turns bold off for what's typed next. **F8** does the same for italic, and **Ctrl-F8** offers strikeout and code. With a block on, they format the block.
- **Alt-F3** or **F11** is Reveal Codes: the screen splits under a ruler of the margins and tab stops, and the lower half shows the text with its codes written out, `[BOLD]word[bold]`, `[ITALC]`, `[Head 1]`, `[Bullet]`, `[LINK]…[link:address]`, `[CODE BLOCK]`, `[HRt]` at each return and `[SRt]` where a line wraps. There the cursor stops on codes too, and Backspace or Delete on one takes it out with its partner, so deleting `[BOLD]` unbolds the word.
- Markdown's pipe tables are drawn as WordPerfect 5.1 drew its tables, in box-drawing lines, with a double line under the header, each column as wide as its widest cell (narrowed to fit the page, long cells wrapping inside their column) and aligned left, centre or right as the rule under the header says (`:---`, `:---:`, `---:`). **Tab** and **Shift-Tab** go from cell to cell, Tab in the last cell adds a row, and Enter adds a row below. **Alt-F7** (or **Format → Insert Table**) puts in a new table of two columns. In Reveal Codes the rule under the header is `[Tbl Def:3 cols]` and each `|` is a `[Cell]`.
- **Alt-F8** is Style, a menu on the status line in WordPerfect's way (`1 Head 1; 2 Head 2; … 8 Normal: 0`), which makes the line (or each line of the block) a heading, a bulleted or numbered list item, a quote, a code block or a plain paragraph. Enter carries a list or quote on to the next line, and Enter on an empty item ends it. Backspace at the start of a list item or heading takes that formatting off first.
- **Alt-F4** or **F12** turns a block on, which the arrow keys then stretch; Shift and the arrows, or dragging, make one too. **F2** and **Shift-F2** search forward and back, **F10** saves, **Shift-F10** opens, **F7** closes the window, **F1** or **Esc** cancels and **F3** is the help screen. On a Mac laptop the F-keys need **fn** held down.
- Nobody remembered WordPerfect's keys either: it came with a cardboard template for around the function keys, its labels in four colours, black for the key alone, green with Shift, blue with Alt and red with Ctrl. Here a template strip above the status line shows the keys (`F1 Cancel F2 Search F3 Help F6 Bold …`), and holding Shift, Alt or Ctrl swaps in that set's labels. Click one to use it. **View → Show or Hide Key Template** (**⌥⌘T**) turns it off once the keys stick.
- The Touch Bar shows the same keys as buttons, in the template's colours, changing as Shift, Alt or Ctrl is held. Tapping one does its job, so there's no need for the F-keys at all. The Touch Bar only shows an app's buttons when it's set to (System Settings → Keyboard → **Touch Bar Settings…** → **Touch Bar shows: App Controls**); set to show Spaces or the Control Strip, it shows them while **fn** is held.
- The Mac's keys work alongside: **⌘B**, **⌘I**, **⌥⌘R** for Reveal Codes, the **Format** menu (with **Style**, and **⌥⌘1** to **⌥⌘3** for headings), **⌘C**, **⌘X**, **⌘V** (copying the Markdown), **⌘Z** (a run of typing undoes in one), and Home, End, Page Up and Page Down.
- The engine underneath (`Shared/Markup`) knows nothing about WordPerfect; Pilcrow is the same editing in Word 5.1's dress.

Still to do, if it comes back. `GridLayout.swift` and `ScreenView.swift` are the WordPerfect screen:

- **The VGA font.** VileR's Oldschool PC Font Pack (int10h.org, CC BY-SA 4.0) has IBM's VGA 8x16 font as a TrueType file. Bundle it in the app's Resources (build.sh would copy it), with credit in the README, in place of Menlo.
- **Pull-down menus (Alt-=).** 5.1's menu bar across the top of the screen: File, Edit, Search, Layout, Mark, Tools, Font, Graphics, Help, drawn in the grid.
- **Print (Shift-F7).** The pages as WordPerfect would print them, in a typewriter face with 1" margins, through `NSPrintOperation`, so Save as PDF works too.
- **Links typed in.** A Link entry on the Font menu that asks for the address on the status line, as F2 asks for the search.
- **Spell (Ctrl-F2)** through `NSSpellChecker`, word by word on the status line as WordPerfect did it.
- **The CRT look**, optional: scanlines and a glow, as a Metal shader on the screen layer (build.sh would compile the `.metal` file with `xcrun metal`).

## Pilcrow

A Markdown editor dressed as Word 5.1a for the Macintosh, in `Pilcrow/`. Archived in
December 2026, along with Reveal Codes. Markdown Editor still opens the same files. It needs `Shared/Markup/` back as well, as Reveal Codes does. Installed, it is
`~/Applications/Pilcrow.app`, with its settings in `com.mbolding.pilcrow`. Its line in the
table was:

```
  Pilcrow Pilcrow       com.mbolding.pilcrow       "Pilcrow"
```

How it works:

- A Markdown editor dressed as Microsoft Word 5.1a for the Macintosh (1992): System 7's black and white, Times on a white page with 1" margins, and Word's Ribbon and Ruler across the top.
- The Markdown is hidden and shown as formatting: bold, italic, strikethrough, code in Monaco, links underlined, headings in Helvetica Bold (heading 1 to 3, as Word named its styles), bullets, numbers, a quote indented with a bar beside it, a rule as a line and code blocks shaded. A dotted line marks where each 9" page would break, as in Word's Normal view, and the page box at the bottom left says which page the insertion point is on and the paragraph's style.
- The cursor follows WordPerfect 5.1's rules, which the engine underneath (`Shared/Markup`) was written to: left and right step over the hidden markup, **⌘B** (or **B** on the Ribbon) turns bold on for what's typed next and off again, and inside bold text it turns bold off. The Ribbon's buttons go black while their formatting is on at the insertion point, and its style menu (or **Format → Style**, **⌥⌘0** to **⌥⌘3**) sets the paragraph's style.
- Tables are drawn as Word 5.1 drew them: a grid of cells in thin black lines, equal columns across the page, the header in bold over a thick line, the columns aligned as the Markdown says, and long cells wrapping inside their column. **Tab** and **Shift-Tab** move from cell to cell, Tab in the last cell adds a row, Enter adds one below, and **Insert → Table** puts in a new table.
- **Show ¶** (**⌘J**, the ¶ on the Ribbon) works like WordPerfect's Reveal Codes: the Markdown is drawn in grey where it is, with a dot in each space and ¶ at each return, and the cursor then stops on it like any text.
- The Ruler shows inches from the left margin and the paragraph's indents. Markdown has no fonts or sizes, so the font and size boxes on the Ribbon only say what the page is set in.

The engine: `MarkupEngine.swift` reads Markdown as a word processor's hidden codes and `MarkupEditor.swift` edits it by WordPerfect's rules, and neither knows how the text is drawn. Its tests (headless, in a scratch `main.swift` compiled with the two engine files) covered parsing, the cursor's stops, F6 on and off, blocks, Reveal Codes deletes, Enter in lists and bold, and styles.

Still to do, if it comes back:

- **Outline view** folds the document by heading level, which suits Markdown's headings exactly: a View menu item, with the outline's +/− markers in the margin and ⌃⇧↑/↓ to move a heading and its section.
- **Page view** with the pages drawn as sheets, their edges and the gaps between, and printing them.
- **Chicago.** The menu face isn't on today's Macs and can't be bundled; a free look-alike (ChiKareGo, say, if its licence allows) for the Ribbon and page box.
- **The Ruler's indents** draggable, to nest a list item or set a quote's width, written back as Markdown indentation.
- **Table glitches.** Reported 2026-11-19 without details. A read-through fixed what it found (up and down arrows stuck at a table's lines in Reveal Codes, cells shifted by spaces outside the pipes, blank lines in narrowed columns, new empty rows squashed flat in Pilcrow); anything still seen in use goes here. Known and left: a row with fewer cells than the table and no closing pipe has no lines round its missing cells in Pilcrow.
- **Faster restyling.** Every edit restyles the whole document, which is fine for a few thousand words; past that, restyle only the paragraphs an edit touched.
