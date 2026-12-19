# Desktop widgets for macOS

Small native Mac apps that float on the desktop: frosted, borderless windows that sit just above the desktop icons (or above every window, with Float on Top), show on every Space, and stay out of the Dock and menu bar. Eighteen are different: Dock Clock and Dock Load live in their Dock icons, Server List lives in the menu bar, and Map Browser, Text Extractor, Markdown Editor, Reveal Codes, Pilcrow, DICOM Viewer, Stipple, Polyhedra, Gopher Browser, News Reader, Relay Chat, Offsite, Panorama, Planner, Airwaves, Magpie and Rushlight are ordinary apps with windows and a menu bar. They're written in SwiftUI and built with a single script, so you don't need Xcode itself.

| App | What it is |
| --- | --- |
| **Clock Widget** (`Analog/`) | An analog clock with the weekday and date; second hand optional |
| **Word Clock** (`Word/`) | The time spelled out on an 11×11 letter grid, a native port of [`clocks/art/word_clock.html`](../clocks/art/word_clock.html) |
| **Soma Player** (`Soma/`) | A small [SomaFM](https://somafm.com) radio with a channel menu and what's playing, and [tilderadio](https://tilderadio.org), the tildeverse's community station, as a floating window or a drawer at the screen edge |
| **Dial Timer** (`Timer/`) | A round, up-to-an-hour timer: drag the face to set it, and a coloured wedge shows the time left. Also a stopwatch |
| **Month Calendar** (`Calendar/`) | This month's calendar, with today picked out |
| **Text Drawer** (`Drawer/`) | A drawer at the edge of the screen for text you drop on it: a thin tab peeks in, and slides out to the last twenty drops as cards, to copy or drag back out |
| **SDF Post** (`Post/`) | A drawer at the edge of the screen holding a pad that posts what's in it to your [SDF](https://sdf.org) site: a web blog, a gopher phlog and a Gemini gemlog at once, over ssh with your key |
| **Server List** (`Servers/`) | A menu bar item listing your Macs and servers: choose one to open Screen Sharing (`vnc://`) or an SSH session in Terminal (`ssh://`), like Finder's Go → Connect to Server |
| **Dock Clock** (`Dock/`) | An analog or digital clock with no window: its live Dock icon is the whole app |
| **Dock Load** (`Load/`) | CPU load and memory pressure as rings in its Dock icon, with the busiest processes in its Dock menu; also no window |
| **Map Browser** (`Maps/`) | An [OpenStreetMap](https://www.openstreetmap.org) browser, and an ordinary Mac app with windows, a menu bar and a Dock icon: search for places, save them, switch between map styles, and turn on Alabama's county borders, your county pins, the long trails, state parks and Corps of Engineers campgrounds |
| **Text Extractor** (`Extractor/`) | Another ordinary app: drop a PDF or Word document on it and it shows just the text, to select, copy or save as plain text |
| **Markdown Editor** (`Markdown/`) | A plain text editor for Markdown files, with light syntax colouring and no preview; an ordinary document app with New, Open, Save and window tabs |
| **Reveal Codes** (`Codes/`) | A Markdown editor that looks and works like WordPerfect 5.1 for DOS: the blue screen, F6 for bold, and Reveal Codes (Alt-F3), where the Markdown shows as codes like `[BOLD]` and `[Head 1]` |
| **Pilcrow** (`Pilcrow/`) | The same Markdown editing in the dress of Word 5.1a for the Macintosh: black and white, Times on a white page under the Ribbon and Ruler, with Show ¶ (⌘J) to see the Markdown |
| **DICOM Viewer** (`Dicom/`) | A viewer for DICOM medical images: open or drop files, folders or zip archives to see each series, scroll through its slices, change the window and level, and read the tags; it can also sort a flat folder of DICOM files into a folder per series, in place |
| **Stipple** (`Stipple/`) | Drop a picture on it and it's redrawn in dots, gathered where the picture is dark, or as one continuous line through them, to save as SVG for a pen plotter or PNG; a native take on Evil Mad Scientist's [StippleGen](https://github.com/mbolding/stipplegen) |
| **Polyhedra** (`Polyhedra/`) | The five Platonic solids to turn over and look at, each with a slider that morphs it into its dual through the truncations between, and the numbers for whatever is showing |
| **Gopher Browser** (`Gopher/`) | A browser for gopherspace, the menus-and-text internet that SDF and others still run, for Gemini, its successor over TLS, for Spartan, for finger and for anonymous FTP, with start pages for Gemini and FTP, bookmarks, searches, telnet links opened in Terminal, and the Mac's handler for `gopher://`, `gemini://`, `spartan://`, `finger://` and `ftp://` links |
| **News Reader** (`News/`) | A Usenet newsreader: subscribe to groups on any NNTP server, read them threaded with what you've read remembered, and follow up or post, with logins kept in the Keychain |
| **Relay Chat** (`Relay/`) | An IRC client for SDF's network, tilde.chat and Libera.Chat, or any other: channels and private conversations, nick completion, SASL logins kept in the Keychain, and it stays connected with its window closed, counting mentions on its Dock icon |
| **Offsite** (`Offsite/`) | A Finder-like window on an [rsync.net](https://rsync.net) account, or any SSH account with sftp: browse it, drop files on it to upload them, download, rename and delete, and look back through rsync.net's daily snapshots, over ssh with your key |
| **Panorama** (`Panorama/`) | Drop overlapping photos taken from one spot and it stitches them into one panorama, on a cylinder, a sphere or flat, cropped and with the exposures evened, saved at full size as JPEG, HEIC, PNG or TIFF, or a burst saved as a GIF held steady on the background |
| **Planner** (`Planner/`) | Your calendars as a week planner, a day's timeline beside its events written out, a month of busy days and a year shaded by hours booked, in ink on paper; a Mac take on PixelCal for Android |
| **Airwaves** (`Airwaves/`) | The radio around your Mac: every Wi-Fi network drawn on its channel like a Wi-Fi analyser, the network you're on with five minutes of signal and noise, and the Bluetooth devices nearby, named from what they advertise; a Mac take on PixelAir for Android |
| **Magpie** (`Magpie/`) | A small game for a small game controller, such as an 8BitDo Zero 2, or the keyboard: steal shiny things from a garden at night and get them to your nest before dawn, with owls about |
| **Rushlight** (`Rushlight/`) | A tiny dungeon for an Xbox controller, most other pads or the keyboard: carry a light down five cellars, lighting braziers to open the stairs, to the cold hearth at the bottom |
| **Widget Bar** (`Launcher/`) | A menu bar item, with an optional floating toolbar, listing the other widgets: open them, see which are running, and flip their Float on Top |

## Requirements

- A Mac with Apple Silicon, running macOS 14 (Sonoma) or newer
- Apple's command-line tools, for the Swift compiler. If `swiftc --version` doesn't print a version, run:

  ```bash
  xcode-select --install
  ```

## Install

Clone the repo and run the build script with `--install`:

```bash
git clone https://github.com/mbolding/my_web_clocks.git ~/repos/my_web_clocks
cd ~/repos/my_web_clocks
desktop_widget/build.sh --install
```

This builds every app, copies each to `~/Applications` and registers it with macOS (for any Finder action an app declares). It reopens any that were already running but doesn't launch the rest, so open the ones you want from `~/Applications`. To install only some, name their folders, in any case; apps named this way are opened too:

```bash
desktop_widget/build.sh timer soma --install
```

Other forms:

| Command | Does |
| --- | --- |
| `desktop_widget/build.sh` | Builds every app into `desktop_widget/build/` without installing |
| `desktop_widget/build.sh word --run` | Builds one and launches it from `build/` |
| `desktop_widget/build.sh --install` | Builds and installs to `~/Applications`, reopening the apps that were running |
| `desktop_widget/build.sh word --install` | Builds, installs and opens just the apps named |
| `desktop_widget/build.sh --update` | Installs every app not yet in `~/Applications`, rebuilds the installed ones whose code changed since they were built, and reopens only the ones that were running |
| `desktop_widget/build.sh --update --since=REV` | The same, taking commit `REV` as the one an installed app was built from when its Info.plist doesn't record it |

### Update

Choose **Update from GitHub…** from Widget Bar's menu bar item, or from a terminal:

```bash
cd ~/repos/my_web_clocks && before=$(git rev-parse HEAD) && git pull && desktop_widget/build.sh --update --since=$before
```

Installing quits the running copy first and starts the new one. Window positions and settings are kept.

### Start at login

The apps don't add themselves to login. Add the ones you want under **Open at Login** in **System Settings → General → Login Items** (**Login Items & Extensions** on newer macOS), choosing them from the Applications folder in your home folder.

### Copying a built app to another Mac

Building on each Mac is simplest. If you'd rather copy `~/Applications/<App>.app` across (AirDrop, iCloud Drive, a USB stick), macOS will first refuse to open it, because it's signed only for the Mac that built it. Either click **Open Anyway** in **System Settings → Privacy & Security**, or clear the download flag before opening it:

```bash
xattr -dr com.apple.quarantine ~/Applications/DialTimer.app
```

## Using them

All of them:

- **Drag** the window to move it (on Dial Timer, by its rim, or anywhere as a stopwatch); the position is remembered.
- **Right-click** for the app's options, **Accent Color**, **Float on Top**, and **Quit**. Clock Widget, Word Clock, Month Calendar and Soma Player also have **Behind Desktop Icons**, which tucks the widget under the icons with its frosted background faded almost away, so it sits on the desktop picture. Clicks there go to the desktop, so to bring it back, open the widget again (from Widget Bar or Finder): it comes to the front for a few seconds, long enough to right-click it. Widget Bar's float button brings it straight back too. Soma Player's media keys still work while it's behind the icons.
- **Accent Color** sets the highlight colour (the second hand, the timer's wedge, the pins and so on) for all of them at once. It starts as orange; **Match System** follows the accent colour in System Settings → Appearance.
- Widget Bar has a **pin** at its right end showing whether it floats on top; click it to switch.
- **⌘-click**, or **force click** on a trackpad, anywhere on a widget to flip its Float on Top. A force click doesn't also press what it lands on. While a widget floats on top, a thin edge in the accent colour runs around it, however the setting was changed: the menu, a click, a pin or Widget Bar.
- Opening a widget that's already running (from Widget Bar's Show, Finder, or `open -a`) brings its window up above everything for a few seconds, so you can find it.
- They follow the system's light or dark appearance.

**Soma Player**

- Pick a channel from the menu on its name and press play. It shows up in Control Center and answers the keyboard's play/pause key.
- tilderadio, the tildeverse's own station, is at the top of the menu above SomaFM's channels. Its song, cover art and listener count come from the station's AzuraCast server, and when a DJ is broadcasting live their name shows beside LIVE. Its DJs talk in `#tilderadio` on tilde.chat, which Relay Chat can join.
- **Put in a Drawer at the Screen Edge** in the right-click menu turns it into a drawer like Text Drawer's: a tab with its name beside it, low on the right edge, that slides out to the player when you hover or click it, and that can be moved to another edge or along it. **Make a Floating Window Again** in the tab's menu turns it back. Either way the app starts again in the new window, and carries on playing if it was.
- It never starts playing on its own, except to carry on after switching between window and drawer. SomaFM is listener-supported; the right-click menu has a link to [support it](https://somafm.com/support/).

**Dial Timer**

- Drag around the face to set whole minutes, up to 60; letting go starts it. Drag back to 0 to clear it.
- Tap the middle to pause or resume. When it's done it rings a bell every two seconds, for up to a minute, until you tap to dismiss it.
- The right-click menu has preset times, Reset, and **Chime When Done**. While idle, the middle shows the time of day.
- A running timer carries on if the app quits or the Mac restarts.
- Click the stopwatch symbol below the middle, or choose **Stopwatch** in the right-click menu, to count up instead; the hourglass in its place switches back. Tap the middle to start, pause and resume; the arrow above the middle resets a paused one. A hand sweeps the seconds and a faint wedge fills with the minutes. A timer left running keeps going, and switches the dial back when it rings; a running stopwatch likewise carries on behind the timer, and across a quit or restart.

**Widget Bar**

- It lives in the menu bar, as a grid of four squares. Its menu lists every installed widget, and picks up one that's newly installed or removed without a restart.
- In the menu, a tick marks a widget that's running, and a pin takes the tick's place while it floats on top. Click a widget that isn't running to open it; a running one has a submenu to **Show** it for a few seconds, flip **Float on Top**, or quit it. The drawers (Text Drawer, SDF Post, and Soma Player in drawer mode) always float, so they have no **Float on Top**, and **Show** slides one out.
- The menu also has **Update from GitHub…** (below) and **Show Floating Bar**, which brings back the toolbar of widget icons. It's hidden at first, and stays shown or hidden across restarts; hide it again from the menu or its own right-click menu. Opening Widget Bar again from Finder or `open -a` drops its menu down while the bar is hidden.

The floating bar, when it's shown:

- It floats on top by default and starts at the bottom right.
- The dot under an icon is grey while that widget runs on the desktop and in the accent colour while it floats on top; no dot means it isn't running.
- Click a widget that isn't running to open it. Click a running one to flip its Float on Top, or, for a drawer, to slide it out.
- Right-click an icon to float it or put it on the desktop, **Show** it for a few seconds, or quit it.
- **Update from GitHub…** is in the menu bar item's menu, and in the bar's right-click menu. After you confirm, it pulls the latest code into the checkout the apps were built from (fast-forward only, so local commits stop it) and runs `build.sh --update`, which rebuilds only the installed apps whose code changed and installs every app you don't have yet (the panel names them; they aren't opened). Each app records the commit it was built from (`SourceCommit` in its Info.plist), and an app is rebuilt when its own folder, a folder its `Sources.txt` names, `Shared/*.swift`, its row in build.sh's table or the rest of build.sh differ from that commit; an app built from uncommitted changes is always rebuilt. An app you delete from `~/Applications` comes back on the next update. Rebuilt apps that are running quit and reopen, Widget Bar too if it was rebuilt, so save your work in Markdown Editor first. While it runs, the menu bar icon turns into arrows and a small panel in the top right-hand corner shows each step: pulling, then which app is building with a bar for how many are done. It stays put through Widget Bar's own restart, and at the end says what was updated (the new commits, the apps rebuilt and any new ones), that there was nothing new, or why it failed, with **Open Log** for the full log (`~/Library/Logs/Widget Bar Update.log`). A clock beside the title counts the time so far, and **Details** opens the log under the bar as it's written, scrolled to the newest line; it stays open for later updates once chosen, and opens by itself when an update fails. When it fails for one of the usual reasons, a yellow box says what happened and what to do, with **Copy Command** where a command clears the way: the checkout is on another branch (`git switch main`), uncommitted changes are in the way (`git stash`), untracked files or local commits are in the way, GitHub couldn't be reached or refused the sign-in, or an app didn't build (its first error). The update never runs these itself. **Hide** tucks it away while the update runs (it comes back when it's done, and choosing the menu item again shows it), and **Close** dismisses the result. If Widget Bar isn't running at the end, a notification says how it went instead, and a failed log opens in TextEdit. If there's nothing new on GitHub, or nothing an installed app is built from changed, nothing is rebuilt.
- The **›** at the right end folds the bar into a small square at its right edge, to get it out of the way; click the square to open the bar again. It stays folded or open across restarts.

**Clock Widget** has a **Show Seconds** option in its right-click menu.

**Month Calendar** shows the current month, its weeks starting on the first day of the week set in System Settings, with weekends greyed and today on a circle of the accent colour. It moves on to the next day, and month, by itself. Click a day to open that week in Google Calendar, in Chrome (or your default browser if Chrome isn't installed). It starts just left of Clock Widget.

**Text Drawer**

- A thin tab in the accent colour peeks in from the right edge of the main screen, above other windows. Drag selected text from any app onto it (while something is being dragged near it, it slides out a little to take the drop) and it keeps a card: the first few lines, when it came and from which app. You can also paste text in: press **⌘V** in the open drawer, click the clipboard button at its top, or choose **Paste as a Card** from the tab's right-click menu. Rich text is kept as plain text, a link as its address, and a file as its path. It never watches what you copy, only takes what you drop or paste in, so a copied password never lands in it by itself.
- Hover over the tab or click it to slide out the cards, newest first; moving off it, clicking elsewhere or **Esc** slides it back. Click a card to copy it, or drag it out into any app. Hover a card and press **⌫** to delete it, or **⌘C** to copy it (after a click in the drawer, which gives it the keyboard). The pin on a card keeps it past the last twenty.
- Drag the tab along the edge to move it, or, while it's open, the accent strip along the screen edge. Either one's right-click menu has **Paste as a Card**, **Clear Unpinned Cards**, the **Edge** (left, right, or the bottom, where the tab lies flat and the drawer slides up), **Show Name Beside Tab** (the app's name in small type next to the tab, so two drawers can be told apart; clicks pass through it to whatever is underneath), the accent colour and **Quit**.
- The cards are kept in `~/Library/Application Support/com.mbolding.textdrawer`, so they come back after a restart.

**SDF Post**

- It's a drawer like Text Drawer: a tab in the accent colour peeks in from the right edge, below Text Drawer's so the two sit apart. Hover over it or click it to slide out the pad. Once you've clicked in it, it stays out while you type, until you click elsewhere or press **Esc**; otherwise it slides back when you move off it. Drop text or a text file on the tab and the pad opens with it in (text dropped on a draft goes on its end). Its name sits beside its tab, as Text Drawer's does. Drag the tab (or the open pad's accent strip) to move it along the edge, and right-click either for the options below, the **Edge**, the accent colour and **Quit**.
- Type, paste or drop text into it, or drop a text or Markdown file while it's empty, give it a title (or let the first line be one, a Markdown `#` taken off), and press **Post** (**⌘↩**). It goes up as a page on your web blog at `user.sdf.org/blog/`, a text file in your phlog at `gopher://sdf.org/1/users/user/phlog/`, and a page in a gemlog at `gemini://sdf.org/user/gemlog/`, each listed newest first; afterwards the three addresses are links under the text.
- It posts over the Mac's own `ssh` with the key SDF already knows, never a password, as the login in the tab's right-click menu (it starts as your Mac user name at sdf.org). It needs a gopher space and a web space on SDF already, from `mkgopher` and `mkhomepg`.
- Each post's text is kept as written in `~/.sdfpost/posts` on SDF, a private folder, and every page and index is made again from those on each post, so the three halves always agree; the phlog's copy is wrapped to 70 columns, with quotes carrying their `>`. A post's date is SDF's, which keeps UTC. Phlog posts written by hand are listed too, read from the phlog's own text.
- The first post adds a Gemlog link to the capsule's front page and, unless it's turned off in the tab's right-click menu, one `blog` link to the homepage, after its first heading; neither is touched again. The menu also opens the blog, phlog and gemlog.
- Nothing typed reaches SDF's shell: the post travels as base64 inside the script.

**Server List**

- It lives in the menu bar, as a server rack, with no window or Dock icon, and isn't on Widget Bar. Click it for the list.
- Choose a server to connect. Its address is handed to macOS, as Finder's **Go → Connect to Server** does: `vnc://` opens Screen Sharing, `ssh://` opens Terminal, and `smb://` or `afp://` mounts the share in Finder.
- Each item shows the host (or `user@host` for SSH) beside a display for Screen Sharing or a terminal for SSH.
- **Add Server…** adds one, typing its full address, such as `vnc://hostname` or `ssh://user@hostname`. **Remove** lists them by address to take one off. **Quit Server List** is at the bottom.
- It starts empty. The list is kept in its settings, so you can also set it in one go from a terminal:

  ```bash
  defaults write com.mbolding.serverlist servers -array vnc://my-mac ssh://me@my-mac
  ```

  A running Server List picks that up straight away.

**Dock Clock**

- Keep it in the Dock (right-click its icon → **Options → Keep in Dock**) and open it; the icon becomes the clock and keeps time while the app runs. When it quits, the Dock shows the plain icon again, since there's no Dock tile plug-in to draw it while closed.
- Right-click the Dock icon to choose **Analog** or **Digital**. Analog is the dial with the weekday and date; Digital is the hours and minutes in large figures under the weekday and date, in the system's 12- or 24-hour style, with the seconds as an accent bar filling across the minute. The choice is remembered across launches.
- The same menu has **Show Seconds** (the clock redraws once a minute without it) and **Accent Color**, the same shared colour as the widgets.
- It has no window, so it isn't `LSUIElement` like the others, and Widget Bar doesn't list it. Quit it from the Dock icon or with **⌘Q** while it's active.

**Dock Load**

- Keep it in the Dock and open it, as with Dock Clock. Its icon becomes a gauge, redrawn every two seconds: the outer ring and the number in the middle are how busy the processors are, all cores together, in the accent colour. The inner ring is memory pressure, how much of memory macOS counts as spoken for, and turns from green to yellow to red as macOS grades the pressure normal, warning or critical.
- Right-click the icon for the numbers behind it: CPU split into user and system time, memory pressure, and memory used (app memory, wired and compressed, as Activity Monitor adds it up). Below them are the five busiest processes, as `ps` reports them, so a share of one core that can pass 100%. Choosing one, or **Open Activity Monitor**, opens Activity Monitor; so does clicking the icon. **Accent Color** is the shared colour.
- It reads the kernel's counters directly and needs no permissions. It uses well under 1% of one core itself. Like Dock Clock it has no window, isn't on Widget Bar, and shows its plain icon when it isn't running.

**Map Browser**

- Drag to move the map; pinch, scroll or double-click to zoom, or use the **−** and **+** buttons (**⌘−** and **⌘=**). **⌘N** opens another window, and each new window starts where you last looked.
- Type a name in the search field and press Return. Results come from OpenStreetMap's Nominatim, nearest to the map first, and are listed in the sidebar. The first is shown straight away; click another to go there. You can also type coordinates (`33.5, -86.8`), a `geo:` address, or paste an openstreetmap.org link.
- Click the map to pin that spot and name it from OpenStreetMap: the shop, building or street address there. Click elsewhere to move the pin.
- Right-click the map for **What's Here?** (names the spot under the pointer), **Drop Pin**, **Save as a Place…**, **Copy Coordinates** and **Report a Problem Here…**, which opens openstreetmap.org's note form.
- **⌘D** or the star saves the pin, or the middle of the map, under **Places** in the sidebar and in the Places menu. Right-click a place to rename or delete it, or drag places to reorder them.
- **View** has the map styles (**⌘1**–**⌘4**: Standard, Humanitarian, CyclOSM and OpenTopoMap), **Show My Location** (**⌘L**) and **Open in Web Browser**. **Edit** has **Copy Link to This View**.
- **Settings** (**⌘,**) picks the style new windows start with. It also has **Sharper map, with smaller text**, which draws tiles at half size so they're crisp on a Retina screen, and a button to clear the saved tiles.
- Map tiles are cached in `~/Library/Caches/com.mbolding.mapbrowser`. Every request names the app in its User-Agent, as the OpenStreetMap tile and search policies ask, and searches go one at a time, at most once a second.
- While it waits on a server in the background (a search, naming a spot, or a block of state parks), the start of the status bar shows a spinner and what it's waiting for. Map tiles aren't counted, since they load all the time.
- The **Layers** button in the toolbar, and the **View** menu, turn on the layers: four ported from the 67 Counties wall map, and one of Corps campgrounds. All windows share them, and they stay on across launches.
  - **County Borders** (**⌥⌘1**) outlines Alabama's 67 counties, from the Census Bureau's 2023 boundaries; the map tiles already name them. Clicking the map in Alabama then names the county under the pin.
  - **County Pins** (**⌥⌘2**) shades each county by your run, bike, camp and paddle pins: gold for all four, grays for one to three, as on the wall map. The key at the bottom left switches between **All Four** and each pin, as **View → Colour Counties By** does, and counts the counties done. A click names what's left in that county. The pins are personal, so they aren't in this repository: **File → Import County Pins…** reads a JSON file of them, either a map of county id to `run`, `bike`, `camp`, `paddle` and `runLocated`, or a list of the wall map's documents with an `id` each, and keeps a copy in `~/Library/Application Support/com.mbolding.mapbrowser/County Pins.json`.
  - **Long Trails** (**⌥⌘3**) draws the Pinhoti (dashed), the Chief Ladiga, the Natchez Trace Parkway and the open Richard Martin section of the Singing River Trail (solid), the Alabama Scenic River Trail (teal) and the planned Singing River route (dotted). The first four come from their OpenStreetMap route relations. OpenStreetMap has no route for the last two, so they're traced from the wall map, which puts them within about 50 m of where it drew them, and the river trail's own smoothing on top of that.
  - **State Parks** (**⌥⌘4**) marks state parks anywhere with a dot, green for a state park and brown for a historic one, with their outlines, and from zoom 9 their names. Click a dot to pin the park and name it. The dots are drawn as one overlay rather than a pin each, since MapKit kept redrawing the map every frame with even a few park pins on it. They come from OpenStreetMap through the Overpass API for the part of the map you're looking at, from zoom 5 in, and are cached in one-degree cells for a month in `~/Library/Caches/com.mbolding.mapbrowser/Parks`. A wide view is fetched in blocks of up to 8 by 8 degrees, the middle first, and fills in as each arrives; one too wide for that (about zoom 6) says to zoom in, and when Overpass is busy, as it often is, it says so and tries again a minute later.
  - **Corps of Engineers Campgrounds** (**⌥⌘5**) marks the Army Corps of Engineers' 627 campgrounds across the country with red dots, named from zoom 9 in. Clicking one pins it with its number of sites; right-clicking it offers **Open on Recreation.gov**, its booking page. They come from Recreation.gov's RIDB data and are built into the app, so they show at once with nothing to fetch. RIDB counts reservable picnic shelters as campgrounds too, so only places with a site for staying the night are kept.
- **Show Alabama** (**⌥⌘0**, or the crosshair in the toolbar) fits the whole state in the window.
- The county, trail and campground data is built into the app as `Maps/AlabamaData.swift` and `Maps/CorpsData.swift`. `python3 desktop_widget/Maps/tools/build_layers.py` writes both again, using only Python's standard library, from the Census download, the trails' OpenStreetMap relations, the wall map's two traced lines in `Maps/tools/wall_map.json` and RIDB's export (a 250 MB download). Its downloads go in `Maps/tools/.cache/`, which git ignores.

**Text Extractor**

- Drop a PDF or Word document (`.docx` or `.doc`) on the window or the Dock icon, choose **File → Open…** (**⌘O**), or right-click the file in Finder and choose **Open With → Text Extractor**. RTF, OpenDocument and plain text files work too. A file dropped on the window replaces what it shows; files opened another way go to the front window if it's empty, and otherwise each get a window of their own (or a tab, if macOS is set to prefer tabs).
- The text is plain and can be selected, searched (**⌘F**) and edited before saving. The title shows the file's name, with its word and character counts below.
- **Copy All Text** (**⇧⌘C**) puts it all on the clipboard, and **Save as Text…** (**⌘S**) saves it as a `.txt` file, offering the original's name and folder. Both are also in the toolbar.
- A scanned PDF has pictures of its pages rather than text, so there's nothing to show; it says so, as it does for a password-protected PDF or a kind of file it can't read. It reads PDFs with PDFKit and the rest with `NSAttributedString`, so nothing is sent anywhere.

**Markdown Editor**

- An ordinary document app: **⌘N** for a new document, **⌘O** to open one, **⌘S** to save, and **File → Revert To** to go back to the last save. Open Recent, window tabs and version history work as in TextEdit. Drop files on its Dock icon or use Finder's **Open With**. It opens Markdown (`.md`, `.markdown`) and plain text files.
- There's no preview; the Markdown is coloured as you type. Headings are bold and larger, `*emphasis*`, `**strong**` and `~~strike~~` show as such, code spans and fenced code blocks are monospaced on a faint background, and link text, list markers, task boxes and quote markers take the accent colour. The markup itself stays visible, dimmed. Pipe tables line up in columns, following the alignment colons in the rule under the header, with the header bold and the pipes dimmed; the lining up is only on screen, so the file is saved exactly as typed.
- Smart quotes, smart dashes and text replacement are off, since they change Markdown's own punctuation (**Edit → Substitutions** turns them back on for a window). A file is saved back in the encoding it was opened in.
- **View** has **Make Text Bigger** (**⌘=**), **Make Text Smaller** (**⌘−**) and **Make Text Normal Size** (**⌘0**). **Settings** (**⌘,**) picks a monospaced or system font, the size, and the accent colour the widgets share.
- It never makes itself the default app for Markdown files. To have them open in it, select one in Finder, choose **Get Info → Open with**, pick Markdown Editor and click **Change All**.

**Reveal Codes**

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
- The engine underneath (`Shared/Markup`) knows nothing about WordPerfect; Pilcrow, below, is the same editing in Word 5.1's dress.

**Pilcrow**

- The same Markdown editor as Reveal Codes, dressed as Microsoft Word 5.1a for the Macintosh (1992) instead: System 7's black and white, Times on a white page with 1" margins, and Word's Ribbon and Ruler across the top. Both apps open the same files the same way, so a document can go back and forth between them.
- The Markdown is hidden and shown as formatting: bold, italic, strikethrough, code in Monaco, links underlined, headings in Helvetica Bold (heading 1 to 3, as Word named its styles), bullets, numbers, a quote indented with a bar beside it, a rule as a line and code blocks shaded. A dotted line marks where each 9" page would break, as in Word's Normal view, and the page box at the bottom left says which page the insertion point is on and the paragraph's style.
- The cursor follows Reveal Codes' rules, since the editing goes through the same engine: left and right step over the hidden markup, **⌘B** (or **B** on the Ribbon) turns bold on for what's typed next and off again, and inside bold text it turns bold off. The Ribbon's buttons go black while their formatting is on at the insertion point, and its style menu (or **Format → Style**, **⌥⌘0** to **⌥⌘3**) sets the paragraph's style.
- Tables are drawn as Word 5.1 drew them: a grid of cells in thin black lines, equal columns across the page, the header in bold over a thick line, the columns aligned as the Markdown says, and long cells wrapping inside their column. **Tab** and **Shift-Tab** move from cell to cell, Tab in the last cell adds a row, Enter adds one below, and **Insert → Table** puts in a new table.
- **Show ¶** (**⌘J**, the ¶ on the Ribbon) is its Reveal Codes: the Markdown is drawn in grey where it is, with a dot in each space and ¶ at each return, and the cursor then stops on it like any text.
- The Ruler shows inches from the left margin and the paragraph's indents. Markdown has no fonts or sizes, so the font and size boxes on the Ribbon only say what the page is set in.

**DICOM Viewer**

- Drop DICOM files, folders or zip archives on the window or the Dock icon, choose **File → Open…** (**⌘O**), or right-click a `.dcm` or `.zip` file in Finder and choose **Open With → DICOM Viewer**. Folders are searched all the way down, and zip archives are read without unzipping them yourself (they're unpacked into a temporary folder, which is deleted as soon as the files are read), and files are recognised by their contents rather than their names, so the many DICOM files with no extension work too; anything that isn't DICOM is skipped, with a note saying how many. A drop on the window replaces what it shows; files opened another way go to the front window if it's empty, and otherwise get a window of their own.
- The files are grouped into series (by Series Instance UID and image size), listed by study in the sidebar with a picture of each. Slices are in Instance Number order, then by position. A multi-frame file's frames are slices too.
- Scroll, or use the arrow keys, to move through the slices, one per notch or every few points of a trackpad swipe; **Page Up** and **Page Down** jump ten, **Home** and **End** go to the ends, and the slider under the image goes anywhere. **⌘[** and **⌘]** go to the previous and next series. The corners show the slice number and position, and the window.
- Drag across the image for window and level: right widens the window, down raises the level, and **Shift** makes it finer. It starts with the file's own window (or an automatic one from the middle slice if the file has none). The **Image** menu, the toolbar's window menu and a right-click on the image have the file's windows, **Auto** (1st to 99th percentile), **Full Range**, and for CT **Brain**, **Subdural**, **Abdomen**, **Lung** and **Bone**; **⌘1**–**⌘9** pick them, **⌘R** resets and **⌘I** inverts.
- Pinch or use **⌘=** and **⌘−** to zoom, **⌥**-drag to move the image, and double-click or **⌘0** to fit it again. Rectangular pixels are drawn at their true shape. **Edit → Copy Image** (**⌥⌘C**) copies the slice as shown.
- The inspector (**View → Show Inspector**, or the toolbar) lists the current file's tags: tag, name, VR and value, with each sequence's items indented beneath it, private tags named by their creator, and UIDs named where they're known. The field at the top filters them; select rows and **⌘C** to copy them, or **Edit → Copy All Tags** (**⇧⌘C**) for the lot.
- It reads explicit and implicit VR little endian, explicit big endian and deflated files; uncompressed pixels of 1 to 32 bits, signed or not, in MONOCHROME1, MONOCHROME2, RGB, YBR_FULL and palette colour; and RLE and baseline JPEG compression, with JPEG 2000 tried through macOS's own decoder. Rescale slope and intercept (or a modality LUT) are applied. Files compressed another way, such as JPEG Lossless or JPEG-LS, still show their tags, with a note that the image can't be shown. The parser is a Swift port of the one in [`dicom/index.html`](../dicom/index.html). Files are read on the Mac; nothing is sent anywhere.
- **File → Sort into Series Folders…** tidies a folder of loose DICOM files into subfolders inside it, laid out like a scanner's own export: a folder per series name (`localizer_sag+cor+tra`, `T1w_MPR-HCP`, `cmrr_mbep2d_diff_PA`), so the many series a scanner can make of one scan, like a diffusion run saved as a series per direction, stay together. A switch in the preview makes it a folder per series number instead (`002_t1_mprage_sag`), every series on its own, and it's remembered. If the folder holds more than one study, each study gets a folder first (`20171012_Smith_John`). Choose the folder or drop it on the window, and it reads just the headers and shows the folders it would make, with what goes in each, before anything moves. The files are moved, not copied: inside the same folder that's only a rename, so a folder of several gigabytes sorts in a moment and needs no extra space. Only files lying directly in the folder are sorted; its subfolders, hidden files and files that aren't DICOM stay where they are. Each move is written to `.dicom-sort-log.tsv` in the folder as it happens, and **Undo Sort** reads it to put every file back and remove the folders it made.
- It never makes itself the default app for DICOM files; to have `.dcm` files open in it, use Finder's **Get Info → Open with → Change All**.

**Stipple**

- Drop a picture on the window or the Dock icon, choose **File → Open…** (**⌘O**), or right-click it in Finder and choose **Open With → Stipple**. Anything macOS can open works: JPEG, PNG, HEIC, TIFF, GIF and so on. A picture dropped on the window replaces what it shows; pictures opened another way go to the front window if it's empty, and otherwise each get a window of their own.
- Dots are scattered by the picture's darkness, then settle a step at a time as you watch: each moves to the darkness-weighted middle of the area nearest it (weighted Voronoi stippling, after Adrian Secord, with Lloyd's method), until they barely move. The subtitle counts the steps. **Keep Settling** (**⌘K**) pauses it, or carries on for another run of steps; **Start Over** (**⌘R**) scatters a fresh set.
- **Dots** and **Line** (**⌘1**, **⌘2**, or the toolbar) switch between separate dots and one continuous line through them all ("TSP art"): a route along a Hilbert curve, untangled with 2-opt moves until no two stretches cross. It's worked out when the dots stop, and drawn while it improves.
- The settings, at the side (the toolbar's right-hand button shows and hides them), are the number of dots, the **White cut-off** above which the picture counts as blank, **Light on black** to stipple the light parts in white on black, the smallest and largest dot (dots grow with the darkness they cover) or the line's width, and how many steps a run takes. Changing the number, the cut-off or Light on black starts over. **Show the picture underneath** (**⌘U**) puts the original faintly behind the dots, to compare. They're kept for next time.
- **Save as SVG…** (**⌘S**) writes circles or one polyline, in drawing units 1,200 on the picture's long side; black on white has no background, ready for a pen plotter. **Save as PNG…** (**⇧⌘S**) renders it 2,400, 4,800 or 9,600 pixels on the long side, picked under **Export**. **Edit → Copy Drawing** (**⌥⌘C**) puts a PNG on the clipboard.
- It's written fresh in Swift rather than ported, since StippleGen is LGPL. Pictures are read on the Mac and nothing is sent anywhere.

**Polyhedra**

- Pick a solid from the toolbar, the **Solid** menu or **⌘1**–**⌘5**: tetrahedron, cube, octahedron, dodecahedron or icosahedron. Drag to turn it, pinch to zoom, and double-click (or **⌘0**) to set it straight. **Spin** (**⌘J**) turns it slowly by itself.
- The slider under **Towards its dual** slices its corners off until only its dual is left. It stops at five named shapes, with a dot for each to jump to: the solid, its truncation, the rectified solid (cut to the edge midpoints), the truncated dual, and the dual; the cube goes through the truncated cube, the cuboctahedron and the truncated octahedron to the octahedron. **⌘]** and **⌘[** step between them, and **Morph Back and Forth** (**⌘K**) runs it there and back by itself. The solid's own faces are in the accent colour and the dual's are pale, so you can watch one set give way to the other.
- **View** has **Faces**, **Edges**, **Corners** and **The Hidden Side** (**⌥⌘1**–**⌥⌘4**), which shows the edges and corners round the back, dashed, through the faces. **Centre and Spokes** (**⌥⌘5**) marks the centre with a line out to every corner, and turns the faces see-through to show them.
- **Angles** (**⌥⌘6**) labels each different angle once, where it's easiest to see: inside one face of each kind, with an arc at every corner; between two faces, at the middle of a heavier edge (the dihedral angle); and with the spokes showing, at the centre between the spokes to the ends of an edge.
- The inspector's numbers are measured from the shape on screen rather than looked up: the corners, edges and faces (with Euler's V − E + F = 2), the faces by kind, the faces round each corner (3.8.8 for the truncated cube), the Schläfli symbol for the Platonic solids, the angles inside the faces, between them and at the centre, and at the named stops the circumradius, midradius, inradius, surface area and volume for edges of length 1. Below them are the solid's symmetry group, its dual and the element Plato gave it.
- Each shape is worked out as the intersection of the solid's face planes with its dual's, moved closer as the slider goes, and drawn flat-shaded in a SwiftUI `Canvas`; there's no SceneKit and nothing to download.

**Gopher Browser**

- It opens at SDF's gopher server, the home page until you choose another with **Go → Set This Page as Home**. Type an address in the toolbar (**⌘L**) as `gopher://host/` or just the host's name, with a port after a colon and the item type and selector after the slash, as in `gopher://sdf.org/1/maps/`, or as `gemini://host/path`. A web address typed there opens in your web browser.
- Menus are set in a monospaced font, as their ASCII art expects, with each link's type as a symbol beside it in the accent colour: a folder for a menu, a page for a text file, a magnifying glass for a search, a picture, a globe for a web link and an arrow for a file to save. The status bar says where the link under the pointer goes. Text files open as text you can select and search with **⌘F**, pictures show in the window, web links open in your web browser, and other files ask where to save them. Telnet links open in Terminal (below).
- Gemini pages are set in the system font, wrapped to a comfortable width, with their headings, lists and quotes, links one to a line (an arrow for Gemini, a folder for gopher, a globe for the web), and preformatted blocks kept monospaced. A Gemini page that's an image shows it, other text shows as text, and anything else offers to save it. Redirects are followed, up to five.
- A search, or any question a Gemini page asks, shows a field for the words and sends them; Veronica-2 among the bookmarks searches all of gopherspace, Kennedy searches Gemini, and TLGS searches Gemini and Spartan. The starting bookmarks also have Cosmos for new gemlog posts, and the Bubble BBS and Station, which can be read but need a client certificate to post.
- Spartan pages (`spartan://host/path`, port 300) are gemtext like Gemini's, over plain TCP with no certificates, and their links have a shield. A Spartan page's `=:` links, drawn with a pencil, ask for words first and send them to the server as the request's data, which is how Spartan does searches, guestbooks and uploads of text. Redirects stay on the same server, as Spartan requires. A reply the server calls `application/octet-stream` that is plain text is shown as text.
- Finger (`finger://host/user` or `finger://user@host`, port 79) shows what a server says about a user, from their `.plan` and `.project` files on a Unix host like SDF, or who's on if the user is left out. Gemini links to finger and Spartan open here too.
- FTP (`ftp://host/path`, port 21) browses the anonymous archives that are still open. A folder is a list of names with their sizes and dates, folders first, under the server's welcome or the folder's note; `..` (or **⌘↑**) goes up. Text files and pictures open in the window, and anything else asks where to save it and is fetched straight to disk, however large. It logs in only as `anonymous`, with a placeholder for the password, never your address, because FTP sends passwords unencrypted. Folders come from `MLSD` where the server has it and otherwise from `LIST`, whose `ls -l` and DOS lines are read as best they can be; any line it can't read is shown under the list.
- Two start pages are built in: **Go → Gemini Start Page** (`about:gemini`) for places to begin in Geminispace (search, gemlog aggregators, the BBSes, Gemipedia, capsule hosts and Gemini's own documents) and **Go → FTP Start Page** (`about:ftp`) for the archives (GNU, the BSDs, Slackware, FUNET's archive and its RFCs, ibiblio, Aminet, Asimov's Apple II archive and more). Both are among the starting bookmarks, and either can be the home page.
- A telnet link, from a gopher menu or a Gemini page, or a `telnet://` address typed in the toolbar, opens a new Terminal window on that server, saying which name to log in as when the gopher menu gives one. It uses `telnet` if Homebrew has installed it (`brew install telnet`), and otherwise the app's own small client, which answers the server's option negotiation the way nc can't, so SDF and BBSes get to their login prompts; **Control-]** closes it.
- Gemini servers mostly sign their own certificates, so the first one a server shows is remembered, the way SSH remembers hosts. If it later shows a different one that the Mac doesn't itself trust, the page stops and says so, with **Trust the New Certificate** to accept it. Pages that ask for a client certificate aren't supported.
- **⌘[** and **⌘]** go back and forward, **⌘R** reloads, **⌘.** stops, and **⇧⌘H** goes home, and **⌘↑** goes up a folder in FTP. **⌘D** bookmarks the page, the **Bookmarks** menu lists them, and **Edit Bookmarks…** (**⌥⌘B**) renames, reorders and deletes them. **Go** lists the pages you've visited lately. Right-click a link to open it in a new window, copy it or bookmark it.
- **⌘+** and **⌘−** make the text bigger and smaller, and **⌘0** puts it back. **Save Page As…** (**⌘S**) saves the page as the server sent it, and **⌥⌘C** copies its address.
- It's the Mac's handler for `gopher://`, `gemini://`, `spartan://`, `finger://` and `ftp://` links, so one clicked in any other app opens in a window of its own (for `ftp://`, Finder is the Mac's default until you choose **Gopher Browser → Open Gopher, Gemini and FTP Links Here**, which makes it the default for all five). Each request is one connection to the server with nothing else sent: plain TCP to port 70 for gopher, 300 for Spartan and 79 for finger, none of which are encrypted, and TLS to port 1965 for Gemini. FTP uses a command connection to port 21 and a second connection the server opens for each listing or file, also unencrypted.

**News Reader**

- It starts with three servers: tilde.club's, for the tildeverse's own groups (over TLS), Gmane's, which carries thousands of mailing lists as newsgroups, and Eternal September, which carries the whole of Usenet, free, but needs an account even to read. Register at eternal-september.org, then put the user name and password in **Settings → Servers**, where you can also add, change and remove servers. Passwords go in your Keychain.
- The sidebar lists each server's subscribed groups with how many articles in each are unread; it starts subscribed to a few of tilde.club's busier groups. **Subscribe to Groups…** under a server (**⇧⌘G**) lists every group it carries, to search and tick.
- A group shows its latest 500 articles as threads, the thread with the newest reply first and each reply under the one it answers. Unread articles have a dot in the accent colour; opening one marks it read. **⌘]** goes to the next unread article, **⇧⌘U** marks the open one unread again, **⇧⌘K** marks the whole group read, and **⇧⌘N** gets new articles.
- Articles are set in a monospaced font, as Usenet's quoting and ASCII art expect, with quoted lines shaded by depth, the signature dimmed and web, gopher and other addresses made links. Encoded names and subjects, quoted-printable and base64 bodies, other charsets, the plain text part of multipart articles, and format=flowed paragraphs are all undone. **⇧⌘H** shows every header.
- **Follow Up** (**⌘R**) starts a reply to the open article's groups (or the ones its Followup-To names), "Re:" its subject, with it quoted under who wrote it; **New Post** (**⌥⌘N**) starts a new thread. Posts go out under the name and address in **Settings → Posting**, which every reader can see, so many people use a disguised address; a signature there goes under each post. Long lines are wrapped as format=flowed, so other readers can rewrap them.
- **⌘+** and **⌘−** make the text bigger and smaller, and **⌘0** puts it back. Each server gets one connection, kept open between commands and opened again if the server drops it for idling.

**Relay Chat**

- Choose a nick in **Settings → Identity** first; it's what people will call you. Then pick a network in the sidebar and **Connect**. It starts with three, each with a channel to join: SDF's (`#sdf`), the tildeverse's tilde.chat (`#meta`), and Libera.Chat (`#libera`), all over TLS on port 6697. **Settings → Networks** adds, changes and removes them, with a nick of a network's own, the channels to join, and the account and password for a registered nick, sent by SASL. Passwords go in your Keychain.
- The sidebar lists each network with a dot for whether it's connected, then its channels and private conversations, with how many messages are unread, and mentions and private messages in the accent colour. A network's own buffer holds what its server says, such as its message of the day.
- Type in the line at the bottom and press Return. **Tab** finishes a nick, again for the next match, and **↑** and **↓** go through what you've sent. Commands start with `/`: `/join #channel`, `/part`, `/me does something`, `/msg nick text`, `/query nick`, `/nick name`, `/topic`, `/whois nick`, `/ns` for NickServ, `/away`, `/close`, `/quit`, and `/help` for the rest; others go to the server as they are.
- Some channels only let people logged in to a registered nick talk, and the log says so with a pointer to **Network → Log In or Register…**. That sheet logs in to a nick you've registered, or registers the one you're using with the network's NickServ (with a **Suggest** button for a strong password), asks for the code NickServ emails if it sends one, and saves the account and password so SASL logs you in from then on. SDF has no NickServ, so its nicks can't be registered. If your nick was taken when you connected, as by a connection of yours that hasn't timed out, you're on with an underscore added until you log in; then NickServ is asked for it back, and it's taken as soon as whoever has it leaves.
- A password typed in a NickServ command (`/msg NickServ`, or `/ns` for short) is shown as dots in the log and kept as dots in the input history.
- **Join Channel…** (**⌘J**) takes a channel's name, or lists every channel on the network, busiest first, to search. SDF and tilde.chat only list their channels a minute after you connect.
- Channels show their topic above the log and who's in them at the side (**⌥⌘U**), operators first; double-click someone to talk privately. The log keeps IRC's bold, italics and colours, gives each nick a colour of its own, makes links clickable, highlights lines that say your nick, and follows new lines only while it's scrolled to the bottom. **View → Show Joins and Departures** hides the comings and goings.
- Closing the window leaves you in your channels: the app stays in the Dock, counts mentions and private messages on its icon, and sends a notification for them. Clicking the Dock icon brings the window back. Quitting says goodbye to each network, and the networks that were connected come back at the next launch. A dropped connection is tried again after a pause.

**Offsite**

- Set the account in **Settings** (**⌘,**), or in the window the first time: `user@host`, or a `Host` from `~/.ssh/config`. It logs in with the Mac's own `ssh` and key, never a password. If the account doesn't have the key yet, the window says so and gives the one command that adds it, to run in Terminal with the account's password once. For rsync.net that's their `dd … oflag=append` line, which keeps any keys already there; elsewhere it's `ssh-copy-id`.
- The window is a Finder list of the folder, starting in the account's home: name, date modified, size and kind, sortable by any column. Double-click or press Return to open a folder, or a file with its app on the Mac (a copy is fetched first); **Space** or **⌘Y** is Quick Look. Dotfiles are hidden, as in Finder, until **View → Show Hidden Files** (**⇧⌘.**). **⌘[** and **⌘]** go back and forward, **⌘↑** to the enclosing folder, **⇧⌘H** home, and the path along the foot jumps to any folder above.
- Drop files or folders from Finder on the window, or choose **Upload…** (**⌘U**), to upload them into the folder showing; it asks before replacing anything of the same name, and a folder merges with one already there. **Download** (**⌘D**) puts the selection in Downloads, under a new name where one is taken, and shows it in Finder. **New Folder…** (**⇧⌘N**), **Rename…**, **Delete…** (**⌘⌫**) and **Copy Path** (**⌥⌘C**) are in the File and Edit menus, the toolbar and the right-click menu. Work under way shows at the foot with a button to stop it, and **⌘R** refreshes.
- rsync.net keeps ZFS snapshots of the account. The clock menu in the toolbar (and **Go → Snapshots**) shows the same folder as it was in any of them, read-only, to download what was changed or deleted since; **Now** comes back. It's hidden on an account without snapshots.
- The foot shows the account's usage from its `quota` command.
- Everything goes through `sftp` in batch mode, so a file's name only ever reaches the account as a quoted argument and never a remote shell. All the windows share one connection (ssh's `ControlMaster`, whose socket is in a private `/tmp/offsite-<uid>` folder, since a path under `~/Library` is too long for one), so after the first, folders open at once. A name with a line break in it is refused rather than sent, since sftp reads one command a line. sftp can only remove empty folders, so deleting one lists everything in it first and removes it from the bottom up.

**Panorama**

- Drop photos on the window or the Dock icon, choose **File → Add Photos…** (**⌘O**), or right-click them in Finder and choose **Open With → Panorama**. A folder stands for the pictures in it. Take them from one spot, turning between shots, each overlapping the next by a third or so; several rows work too. They're kept in the order they were taken (by their EXIF time, else by name), in the strip along the foot, where hovering over one shows a button to take it out. **New Panorama** (**⌘N**) starts again.
- Stitching starts as soon as there are two. Corners are found in a 1,400-pixel copy of each photo and described by small patches of the picture around them (MOPS, after Brown, Szeliski and Winder), matched between every pair of photos, and sorted by RANSAC into the pairs that really overlap. The best-connected photo is placed first and the rest are turned from their neighbours, then a bundle adjustment moves every camera, and the focal length, until all the matches line up at once. The horizon is levelled from the axis the camera turned about, and each photo gets a gain so the overlaps match in brightness. Photos that overlap nothing are dimmed and marked ⚠︎ in the strip and left out.
- When the matches still miss by a lot, it looks for a picture or two that don't belong, such as a panorama saved earlier from the same photos and dropped in with them: it places the rest without each (or each pair) in turn, and leaves out what makes the miss far smaller, marked ⚠︎ in the strip like photos that matched nothing.
- The focal length comes from the photos' EXIF (the 35 mm equivalent) and is refined from the matches; without one it's worked out from them. The inspector shows it, the view in degrees, how many photos were placed, and how far matched points still miss on average.
- **Cylinder**, **Sphere** and **Flat** (**⌘1**–**⌘3**, or the toolbar) are how it's unrolled: a cylinder for one sweep, up to all the way round; a sphere for several rows or a lot of sky and ground, as a 360° viewer expects; flat for an ordinary wide-angle picture with straight lines straight, under about 120°. **Crop to the Filled Area** (**⌘K**) trims to the largest rectangle the photos cover. **Even Out Exposure** (**⇧⌘E**) applies the gains.
- Each part of the panorama comes almost entirely from the photo that saw it most squarely, with narrow seams between them, so anything that moved between shots isn't ghosted across a wide blend. It doesn't correct parallax, so for subjects close to the camera, turn it about the lens rather than your body.
- **Save…** (**⌘S**) reads the photos again at full size (or half or a quarter, under **Size**) and draws the panorama from them, as JPEG, HEIC, PNG or TIFF, with the camera, date and place of the middle photo. Uncropped edges are transparent in PNG and TIFF and black otherwise. Panoramas are kept under 400 megapixels; the inspector shows the size before saving. Twelve-megapixel photos need about a third of a gigabyte of memory each while saving.
- **Save as Animation…** (**⌥⌘S**) saves the placed photos one after another as a looping GIF, up to 960 pixels across, each shown for as long as there was between the shots (up to a second). It's for a burst of something moving. When the photos share at least half their view, each is turned into the middle photo's view and cropped to what they all saw, so the background holds still. When the camera followed the subject, each frame is the whole panorama, dimmed, with one photo lit in its place.
- Everything is worked out on the Mac and nothing is sent anywhere.

**Planner**

- An ordinary app with a window, a menu bar and a Dock icon, for looking at your calendars rather than editing them. It reads the calendars Calendar already syncs (iCloud, Google, Exchange and any others under Calendar's accounts) through EventKit, and never changes them. The first time it opens, macOS asks for access to your calendars; it needs full access to read events. Nothing leaves the Mac. It's a reinterpretation of PixelCal, the Android calendar viewer in `mbolding/android-apps`, in the same paper-and-ink look; unlike Month Calendar, the small floating widget, it shows your events.
- **Day**, **Week**, **Month** and **Year** are in the toolbar and the View menu (**⌘1**–**⌘4**). **‹** and **›** move by a day, a week, a month or a year, as do the arrow keys, **⌘←** and **⌘→**, and a two-finger swipe sideways on the trackpad. **Today** (**⌘T**) comes back, and its label is red while you're elsewhere. The window's subtitle says how many events there are and how many hours are booked.
- **Week**: seven columns in the window, like a printed week planner. The hours run 7 to 9 unless something is earlier or later, all-day events lie along the top across the days they cover, each day's header shows its booked hours, and today's column is faintly red with a line at the current time. Click a day's header or empty space for that day.
- **Day**: a column of hours with events as blocks tinted in their calendar's colour, overlapping ones side by side, free stretches of half an hour or more between 8 and 6 marked *free 1 h 30 m*, and a red line at the current time; today it says what's on now, or how long until the next thing. Beside it, since a Mac window has the room, the day's events are written out with their places, calendars and notes.
- **Month**: a grid of days, each with a strip of its busy hours (7 to 9, as ink on a hairline) and as many titles as fit. Click a day for its timeline.
- **Year**: twelve small months, each day a square shaded by the hours booked, darker for busier, from one hour to eight or more, with a red tick under days with all-day events and a red box around today. Hover over a day for its count, click it for its timeline, or click a month's name for the month.
- Click an event for a card with its time and length, place, calendar, link and notes; double-click it, or use the card's **Open in Calendar**, to change it in Calendar. **Back** (**⌘[** or Escape) returns to wherever a click came from. Declined events are struck through and left out of the booked hours.
- The sidebar lists every calendar by account, including calendars shared with you that Calendar shows under an account's **Delegates** (EventKit keeps those apart, so Planner reads them separately). A Google calendar that doesn't appear in Calendar itself won't appear here either: tick it at [calendar.google.com/calendar/syncselect](https://calendar.google.com/calendar/syncselect), which chooses the Google calendars Apple devices sync; untick one to hide it in Planner (Calendar's own choices aren't touched). The view and the hidden calendars are remembered. **Refresh** (**⌘R**) asks the accounts to sync now; Planner also updates by itself when they do.
- It follows the Mac's light or dark appearance. Because the apps here are signed ad hoc, macOS may ask for calendar access again after Planner is rebuilt.

**Airwaves**

- An ordinary app with a window, a menu bar and a Dock icon, for seeing the radio around the Mac. It only listens: it never joins, connects or sends anything. It's a reinterpretation of PixelAir, the Android radio explorer in `mbolding/android-apps`, in the same paper-and-ink look. A Mac has no NFC reader or cellular modem, so PixelAir's NFC and Cell tabs became **Connection**.
- **Wi-Fi**, **Connection** and **Bluetooth** are in the toolbar and the View menu (**⌘1**–**⌘3**). Only the tab on screen scans, and nothing scans while the window is hidden, minimised or covered.
- The first time it opens, macOS asks for **Location**: it shows Wi-Fi network names and addresses only to apps allowed to use Location Services. Airwaves never asks where the Mac is. Without it, networks show as *(hidden)*; the **allow** or **location settings** link on the Wi-Fi tab fixes that. Opening the Bluetooth tab asks for **Bluetooth**.
- **Wi-Fi**: a chart for each band (2.4, 5 and 6 GHz) in the classic Wi-Fi analyser style, each network a trapezoid as wide as its channel and as tall as its signal, so crowded channels are obvious. The strongest few are named, and the network this Mac is on is red. Below, every network with its signal, channel, band, width, Wi-Fi standard (4 to 7), security and address; hover over a row to pick its trapezoid out in the chart. Pick a band and an order (signal, name, channel) with the underlined words. It scans every 20 seconds, and **⌘R** or the toolbar's ↻ scans now.
- **Connection**: the network this Mac is joined to, with its signal, noise, signal-to-noise ratio and transmit rate, a chart of signal and noise over the last five minutes (a reading a second), the link's standard, channel, security, access point, transmit power and addresses, and **Sharing the air**: the other networks whose channels overlap this one.
- **Bluetooth**: a live Bluetooth LE scan of every device heard in the last 2 minutes, with its averaged signal and a sparkline. It names the maker from the advertisement (Apple, Google, Microsoft, Samsung, Garmin, Adafruit…), Apple's message types (Find My, AirPods, Handoff, AirPlay, a nearby iPhone or Mac…) and common services (Fast Pair, Tile, Eddystone, heart rate, battery, keyboard, and the Nordic UART service of Bluefruit and CircuitPython boards). Order by first heard (steady, the default), signal (re-sorted every 10 seconds) or name; **‖ hold** (**⇧⌘H**) freezes the list. macOS gives each device an identifier of its own instead of its address, and many devices change address every few minutes, so one phone or AirTag can appear more than once.
- It follows the Mac's light or dark appearance. Because the apps here are signed ad hoc, macOS may ask for Location and Bluetooth again after Airwaves is rebuilt.

**Magpie**

- You're a magpie. Bring the night's count of shiny things to the nest in the middle before the moon has crossed the sky. Each one you carry slows you down, up to six, but a haul is worth far more than the same shinies one at a time: 10 points for one, 60 for three, 210 for six. Time left over scores too.
- Owls patrol the garden and chase what they see. You're safe in the ring round the nest and out of sight in a bush. **Dash** gets you clear, and **Drop** leaves a shiny that draws nearby owls away for a few seconds. Being caught costs one of three lives and scatters what you carried; finishing a night wins one back. Later nights ask for more and bring more owls, faster.
- With a controller: the D-pad (or a left stick) flies, **A** dashes, **B** drops, **Start** pauses and carries on, **Select** pauses, and then gives up. Controllers disagree about which button is A, so the button you start the game with becomes Dash, and the other face buttons are Drop. On the keyboard: the arrows, **Z** or Space, **X**, Return and Escape. **⌘N** starts a new game, **⌘P** pauses and **⇧⌘M** turns the sound off.
- The bar along the bottom says which controller is connected, and the pad drawn on the title screen lights up with what you press, to check that it gets through. The game pauses if the controller disconnects or you switch to another app.
- To pair an [8BitDo Zero 2](https://manual.8bitdo.com/zero2/zero2_macos.html): press **A** and **Start** to turn it on in macOS mode (the light blinks three times a cycle), hold **Select** for 3 seconds until it blinks fast, and connect to **Wireless Controller** in System Settings → Bluetooth. After that, Start reconnects it. Any controller macOS supports should do.
- The rules are in `Garden.swift`, which has no drawing or input in it, so a bot can play it from the command line to check the balance after a change.

**Rushlight**

- Carry your light down five cellars to the cold hearth at the bottom. Each floor is laid out afresh, and its stairs stay barred until you've walked up to every brazier to light it. A game takes a few minutes, and it's one life: run out of hearts and you start again from the top.
- With an Xbox controller: the **left stick** (or D-pad) walks, the **right stick** aims, **A** strikes, **B** dodges, which nothing can hit you through, **X** eats bread to heal, **Y** opens the map, **RT** throws fire and **LT** raises the lantern, further the harder you squeeze. **Menu** pauses and carries on, **View** pauses, and then gives up. It rumbles where macOS can drive the pad's motors; a button in the bar along the bottom (or **Game → Rumble**) turns that off.
- On other pads the shoulder buttons do the triggers' jobs too, so one with only a D-pad plays. Pads disagree about which button is A, so away from an Xbox pad the button you start the game with becomes A. On the keyboard: the arrows or WASD, **Space** or **Z** strikes, **X** dodges, **Shift** raises the lantern, **C** throws fire, **E** eats, **Tab** opens the map, Return and Escape pause. **⌘N** starts a new game, **⌘P** pauses and **⇧⌘M** turns the sound off.
- Raising the lantern and throwing fire burn oil, which braziers, pots and fallen foes give back. Moths flutter at the light, rats take aim and then charge, damps spit water, which you can knock away with a well-timed strike, and shades come through the walls: raised light stops them, and only then can a blade touch them, though fire always can. The Snuffer waits at the bottom.
- Each of the first four floors has a chest with one thing to keep: a keener blade, a longer wick, another heart or lighter boots.
- The rules are in `Cellar.swift` and `Geometry.swift`, which have no drawing or input in them, so a bot can play it from the command line to check the balance after a change.

## Uninstall

Quit the app from its right-click menu, delete it from `~/Applications`, and if you like, remove its saved settings:

```bash
defaults delete com.mbolding.dialtimer
```

The settings domains are `com.mbolding.clockwidget`, `com.mbolding.wordclock`, `com.mbolding.somaplayer`, `com.mbolding.dialtimer`, `com.mbolding.monthcalendar`, `com.mbolding.sdfpost`, `com.mbolding.textdrawer`, `com.mbolding.serverlist`, `com.mbolding.dockclock`, `com.mbolding.dockload`, `com.mbolding.mapbrowser`, `com.mbolding.textextractor`, `com.mbolding.markdowneditor`, `com.mbolding.dicomviewer`, `com.mbolding.stipple`, `com.mbolding.polyhedra`, `com.mbolding.gopherbrowser`, `com.mbolding.newsreader`, `com.mbolding.relaychat`, `com.mbolding.offsite`, `com.mbolding.panorama`, `com.mbolding.magpie`, `com.mbolding.rushlight` and `com.mbolding.widgetbar`, plus `com.mbolding.desktopwidgets` for the accent colour they share. Map Browser also keeps its map tiles and state parks in `~/Library/Caches/com.mbolding.mapbrowser`, and your county pins in `~/Library/Application Support/com.mbolding.mapbrowser`, News Reader and Relay Chat keep passwords in the Keychain, under their names, and Offsite keeps the files it fetched for opening or Quick Look in `~/Library/Caches/com.mbolding.offsite` until it quits.

## How it's put together

```
desktop_widget/
├── build.sh        the build script; lists every app in its CLOCKS table
├── Shared/         the floating window, right-click menu, FloatPin, the accent colour, the edge drawer window, and the icon renderer
│   └── Markup/  The Markdown engine Reveal Codes and Pilcrow share: Markdown read as hidden codes, editing by WordPerfect's rules, and the file
├── Analog/         App.swift, Icon.swift, ClockFace.swift; Widget/ is a parked WidgetKit version
├── Word/           App.swift, Icon.swift, WordFace.swift
├── Soma/           App.swift, Icon.swift, the view and player
├── Timer/          App.swift, Icon.swift, the dial, its view, the timer, the stopwatch and the chime
├── Calendar/       App.swift, Icon.swift, CalendarFace.swift
├── Drawer/         App.swift, Icon.swift, the cards and the drawer's view, run in Shared/'s edge drawer
├── Servers/        App.swift (the menu bar item), Icon.swift, the saved server list, InfoPlistExtras.xml
├── Dock/           App.swift, Icon.swift, DockTile.swift, InfoPlistExtras.xml; ClockFace.swift links to Analog's
├── Load/           App.swift (with the Dock menu), Icon.swift, LoadTile.swift, the sampler, InfoPlistExtras.xml
├── Maps/           App.swift (with the menus and Settings), Icon.swift, the window, map view and model, tiles, search and places, the layers and state parks, background activity, AlabamaData.swift and CorpsData.swift and tools/ that builds them, InfoPlistExtras.xml
├── Extractor/      App.swift (with the menus), Icon.swift, the window, the model and the text extraction, InfoPlistExtras.xml (with its document types)
├── Markdown/       App.swift (with the menus and Settings), Icon.swift, the document, the editor and its highlighter, InfoPlistExtras.xml (with the document types)
├── Codes/          App.swift (with the menus), Icon.swift, the 80-column layout and Reveal Codes rows, the screen, the key template and Touch Bar, Sources.txt (naming Shared/Markup), InfoPlistExtras.xml (with the document types)
├── Pilcrow/        App.swift (with the menus), Icon.swift, the page (its text view, styling and Show ¶), the Ribbon, Ruler and page box, Sources.txt, InfoPlistExtras.xml (with the document types)
├── Dicom/          App.swift (with the menus), Icon.swift, the DICOM parser, pixel decoding, series and tag list, the window, image view and model, InfoPlistExtras.xml (with the document types)
├── Stipple/        App.swift (with the menus), Icon.swift, the stippler, the line, the drawing and saving, the window and model, InfoPlistExtras.xml (with the document types)
├── Polyhedra/      App.swift (with the menus), Icon.swift, the solids, the plane-intersection geometry, the stage, the window and model, InfoPlistExtras.xml
├── Gopher/         App.swift (with the menus, and the `--telnet` entry), Icon.swift, the shared connection, gopher and its menus, Gemini and gemtext with its certificate check, Spartan, finger, the telnet hand-off to Terminal and the telnet client it runs, the window and model, InfoPlistExtras.xml (with the URL schemes)
├── News/           App.swift (with the menus), Icon.swift, the NNTP connection, articles and their MIME and threading, servers, subscriptions and read marks, the window and model, Settings, InfoPlistExtras.xml
├── Relay/          App.swift (with the menus, and staying open with no window), Icon.swift, the IRC connection and messages, each network's session, formatting codes, the shared state with the Dock badge and notifications, the window, Settings, InfoPlistExtras.xml
├── Offsite/        App.swift (with the menus and Settings), Icon.swift, the sftp and ssh runner and listing parser, the window and model, InfoPlistExtras.xml
├── Panorama/       App.swift (with the menus), Icon.swift, photo reading, the corner features and matching, the aligner and bundle adjustment, the renderer, the GIF animation, the window and model, InfoPlistExtras.xml (with the document types)
├── Magpie/         App.swift (with the menus), Icon.swift, the rules, the controller and keyboard, the sounds, the drawing, the window and the game's state, InfoPlistExtras.xml
├── Rushlight/      App.swift (with the menus), Icon.swift, the rules and the grid they're played on, the controller and keyboard, the rumble, the sounds, the pixel art, the drawing, the window and the game's state, InfoPlistExtras.xml
└── Launcher/       App.swift, Icon.swift, the menu bar item, the bar, the launcher that finds and drives the widgets, and the updater with its progress panel
```

Each app is a folder: `App.swift` holds the `@main` entry (window size and any extra menu items), `Icon.swift` draws its app icon, and the rest is its face. App icons are drawn at build time from the app's own SwiftUI code, so no image files are checked in. Draw highlights with the `accent` environment value rather than a fixed colour, so they follow the shared Accent Color setting; it falls back to orange where no window sets it, as in the app icons. An app can add keys to its `Info.plist` with an `InfoPlistExtras.xml` file (a drawer adds `DesktopWidgetDrawer` there, and the Dock apps set `LSUIElement`). Every app gets `LSUIElement` and the `DesktopWidget` key (which Widget Bar looks for) unless that file sets the key itself, as Dock Clock, Dock Load, Map Browser, Text Extractor, Markdown Editor, Reveal Codes, Pilcrow, DICOM Viewer, Stipple, Polyhedra, Gopher Browser, News Reader, Relay Chat, Offsite, Panorama, Planner, Airwaves, Magpie and Rushlight do to show their Dock icons and stay out of Widget Bar, and Server List does to stay out of it. Map Browser, Text Extractor, Markdown Editor, Reveal Codes, Pilcrow, DICOM Viewer, Stipple, Polyhedra, Gopher Browser, News Reader, Relay Chat, Offsite, Panorama, Planner, Airwaves, Magpie, Rushlight and Server List don't use `DesktopClock.run` at all: their `App.swift` is an ordinary SwiftUI `App`, with a `WindowGroup` for Map Browser (with `Settings`), Text Extractor, DICOM Viewer, Stipple, Polyhedra and Gopher Browser, a `WindowGroup` and `Settings` for News Reader and Offsite, a single `Window` and `Settings` for Relay Chat, a single `Window` for Panorama, Planner, Airwaves, Magpie and Rushlight, a `DocumentGroup` and `Settings` for Markdown Editor, a `DocumentGroup` for Reveal Codes and Pilcrow, and a `MenuBarExtra` for Server List. Text Drawer and SDF Post run `EdgeDrawer.run` (in `Shared/EdgeDrawer.swift`) instead, and Soma Player runs it in drawer mode (its `drawerMode` setting, which Widget Bar also reads): a tab at the screen edge that slides out to the app's panel, with its own edge and place along it, and a tab that takes drops. A window can be round (`round: true`, as Dial Timer is); if its face has drags of its own, turn off dragging by the background (`movableByBackground: false`) and put `MovesWindow` on the parts that should move it.

To add one: make a folder with those files, then add a line to the `CLOCKS` table in `build.sh` (folder, executable name, bundle id, display name). An app that shares source with another names the shared folders in a `Sources.txt`, one to a line, as Reveal Codes and Pilcrow do for `Shared/Markup`. `build.sh` marks every app it builds with a `DesktopWidget` key in its `Info.plist`, which is how Widget Bar finds them, so a new widget appears on the bar once it's installed. A drawer's `InfoPlistExtras.xml` adds `DesktopWidgetDrawer`, so the bar leaves out its Float on Top. Each widget writes its `floatOnTop` setting to its own preferences domain and watches it, which is how the bar reads and flips it from outside.

The WidgetKit version of the analog clock in `Analog/Widget/` is only built when an Apple Development signing certificate is present, because macOS ignores widgets that aren't signed by one.
