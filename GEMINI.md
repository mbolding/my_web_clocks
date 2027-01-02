# GEMINI.md

This file provides guidance to the Gemini CLI when working with code in this repository.

## Project Overview

This is a collection of creative, self-contained web clock implementations. Each clock is a single HTML file with embedded CSS and JavaScript — no build process, no npm dependencies. External libraries (Three.js, Matter.js, SunCalc, etc.) are loaded from a CDN only when a specific clock needs them. Clocks open directly in a browser.

## Repository Structure

```
/
├── index.html                 # Landing page: 12 featured clocks with pictures, the searchable index of all clocks behind them, plus "Other Apps"
├── thumbs/                    # Pictures of the featured clocks for the landing page, 640x480 JPEGs
├── README.md                  # Public overview of the repo and the live site
├── LICENSE                    # MIT
├── clocks/
│   ├── art/                   # Color/visual concept clocks + the literary clock series
│   ├── nature/                # Sun, moon, circadian, sundial clocks
│   ├── retro/                 # Binary, flip, ASCII, arcade, vintage-style clocks
│   ├── simulation/            # Physics/particle/agent simulation clocks
│   └── utility/                # Countdown timers, dial/desktop clocks, pomodoro
├── LITERARY_CLOCK_IDEAS.md    # Backlog + tracker of literary/thematic clock concepts
├── LANGUAGE_CLOCK_IDEAS.md    # Ranked backlog of programming-language clocks (and the engine each needs) and of maths-concept clocks
├── CLOCK_AUDIT.md             # Collection-wide review: what to improve, archive, add
├── CLAUDE.md                  # Equivalent guidance file for Claude Code (keep in sync with this file)
├── archive/                   # Clocks retired from the gallery, kept but unmaintained
├── brain/                     # Brain Explorer: MNI152 atlas viewer + prebuilt data, listed under "Other Apps"
├── automata/                  # Digraph Automata Bench: single-file cellular automata on directed graphs, listed under "Other Apps"
├── carbon13/                  # 13C Carrier Calculator: single-file Prisma 13C MRS carrier frequency calculator, listed under "Other Apps"
├── phosphorus31/              # 31P Carrier Calculator: single-file Prisma 31P MRS carrier frequency calculator, listed under "Other Apps"
├── galaxy_mri/                # Galaxy Traveling-Subject MRI: interactive multi-site MRI teaching case (index.html + style.css + app.js + img/), listed under "Other Apps"
├── growth_and_form/           # On Growth and Form: interactive figures for D'Arcy Thompson's 1917 book, one page per demo plus img/, listed under "Other Apps"
├── compneuro/                 # BME 450/550 Computational Neuroscience: course site, Spring 2027 draft laid out as a textbook (five main pages + contents, glossary and index + a background page and demo per assignment in background/ + starter code in starter/ + browser tasks in tasks/ + course.js data + site.js + demo.js + neuron.js + style.css), listed under "Other Apps"
├── idne702/                   # IDNE 702 Topics in Neuroengineering II: a close copy of compneuro/ for a separate weekly graduate class, listed under "Other Apps"
├── dicom/                     # DICOM Explorer: single-file three-plane DICOM viewer + tag browser, listed under "Other Apps"
├── desktop_widget/            # Native macOS apps (SwiftUI): desktop clocks, Soma Player, Dial Timer, Month Calendar, Text Drawer, SDF Post, Server List, Dock Clock, Dock Load, Map Browser, Text Extractor, Manicule, Tagline, DICOM Viewer, Stipple, Polyhedra, Gopher Browser, News Reader, Relay Chat, Offsite, Panorama, Planner, Airwaves, Magpie, Rushlight, Copperhead, Pocket Change, Tall Order, Thin Air, Star Turret, Cat on the Rails, Raster Time (a screen saver), Widget Bar — not web pages
├── games/                     # Standalone games — not clocks, listed only under "Other Apps"
├── plate/                     # Standalone installable PWA (QR code generator) — not a clock, listed under "Other Apps"
└── wrangler.jsonc             # Cloudflare Workers static-assets config for deployment
```

Each clock file lives in exactly one category directory, e.g. `clocks/retro/binary_clock.html`, `clocks/art/dune_clock.html`. There is no build output — the repo root and `clocks/` are served as-is.

Two kinds of clock break the one-file rule. `clocks/simulation/state_machine_clock/` is an installable PWA: a folder with `index.html`, `manifest.webmanifest`, a caching service worker (`sw.js`) and its icons, linked from the gallery as the folder. And `vintage_clock` and `macos_clock` in `clocks/retro/` load image files kept beside them (`old_clock_face.jpg`, `os6.png`). Keep any new assets next to the clock that uses them.

`archive/` holds clocks that have been retired from the gallery: the two
expired NeuroGateways '26 event clocks, `life_clock` (superseded by
`life_zoom_clock`), three flocking variants now folded into
`flocking_clock` as modes, and seven clocks (`conference`, `utility`, `arcade`,
`glitch`, `spectrum`, `ode`, `particle`) dropped when the gallery was slimmed
down in December 2026; `archive/README.md` says why for each. The files stay in the repo and stay
reachable by direct URL, but they are not listed in `index.html`, not counted in
the collection, and not maintained. Retire a clock by `git mv`-ing it here,
deleting its `.clock-row` from `index.html`, and adding a short entry to
`archive/README.md` saying why. Don't apply the clock-file conventions below to
anything in here.

`games/` holds standalone games rather than clocks, currently `chasm.html`, an
Atari 2600-style cavern flyer that moved over from the personal-site repo. It
does carry a clock — the time, in its own 4x5 pixel font, above the title and in
the status strip — which is what earns it a place here, but it is a game first
and is not filed or counted as a clock. They
are listed in the "Other Apps" section at the foot of `index.html`, outside the
gallery's categories, so they are not counted or filtered with the clocks. Keep
them self-contained single files like the clocks, but don't expect the
clock-file conventions (the `_clock.html` naming, the category directories) to
apply.

`games/four_wells.html` is Four Wells, Klondike patience with a rival. The four
foundations are Wells: each card in one is a point of power a turn. An uncovered
card can be spent instead of moved, for an effect set by its school (Ember burns
the House, Dawn mends you, Grove grows thorns that hurt the House every turn,
Tide weakens its strike), and drawing from the stock ends the turn, when the
House strikes you for an amount that grows as the game goes on. There are no
creatures or combat: an earlier version had them and they were taken out. The
rules are in the page's Rules dialog, and the three difficulty rows are the
`LEVELS` table. It shows the time in its header. `window.fourWells` exposes the
state and the moves, which is how a bot can be run through it to check the
balance after a rules change.

`brain/` is Brain Explorer, a three-plane MNI152 viewer with eight public
atlases, listed under "Other Apps" and not counted as a clock. Unlike the clocks
it is not a single file: `brain/index.html` fetches its volumes and label tables
from `brain/data/`, so it has to be served (it won't run from `file://`). The
data is prebuilt and committed. `brain/tools/build_data.py` (Python: nibabel,
numpy, scipy, pillow) regenerates it from TemplateFlow, and is only needed when
the data changes; the site itself still has no build step. Sources, licences
and the data formats are in `brain/README.md`. Apart from its own data, the
only thing it fetches is a URL the user types into "Load" to open an overlay.
Don't apply the clock-file conventions to it.

`automata/` is the Digraph Automata Bench, a single self-contained
`automata/index.html` for running cellular automata on directed graphs. A small
text language declares the states, builds the graph (rings, grids, random and
de Bruijn graphs, chords) and sets the rules; the page runs, steps or resets the
automaton and draws its history. It fetches nothing. It is listed under "Other
Apps" and not counted as a clock. Don't apply the clock-file conventions to it.

`carbon13/` is the 13C Carrier Calculator, one self-contained
`carbon13/index.html` for setting the ¹³C carrier on the Siemens Prisma at the
scanner. It takes the session's ¹H system frequency and a target chemical
shift, returns the ¹³C frequency to enter, and tabulates where the glycogen,
urea and lipid resonances fall relative to the carrier. It fetches nothing. It
is listed under "Other Apps" and not counted as a clock. Don't apply the
clock-file conventions to it.

`phosphorus31/` is the 31P Carrier Calculator, the ³¹P counterpart of
`carbon13/`: one self-contained `phosphorus31/index.html`. It takes the
session's ¹H system frequency and a target shift on the in vivo scale (PCr = 0),
returns the ³¹P frequency to enter, and tabulates where the PCr, Pi, ATP and
phosphoester resonances fall relative to the carrier, with the excitation a
rectangular pulse of a given length gives each. Ξ(³¹P) refers to 85 % H₃PO₄, so
where PCr sits on that scale is an input of its own. It also gives pH from the
Pi shift, entered in ppm or as the Pi and PCr (or α-ATP) peak positions in Hz. It fetches nothing. It is listed under "Other Apps" and not counted
as a clock. Don't apply the clock-file conventions to it.

`galaxy_mri/` is Galaxy Traveling-Subject MRI, an interactive teaching page on a
multi-site traveling-subject MRI study, with the sites renamed as Star Wars planets
and the volunteers as Star Wars characters. Unlike most of the apps it is split
into `index.html`, `style.css` and `app.js`, with its figures in `galaxy_mri/img/`.
The charts are drawn in plain JavaScript from numbers written into `app.js`; it
fetches nothing beyond its own images and Google Fonts. It is listed under "Other
Apps" and not counted as a clock. Keep the site and volunteer names anonymized:
don't add real site names, cities or a geographic route map. Don't apply the
clock-file conventions to it.

`growth_and_form/` holds interactive figures for D'Arcy Thompson's *On Growth
and Form* (1917 edition), built chapter by chapter during a reading of the book.
`index.html` is a contents page that lists every chapter, links the demos that
exist and marks the rest as planned; each demo is its own self-contained page
beside it (so far four for Chapter I, `simple_things.html`, `diagram_of_forces.html`,
`amoeba_forces.html` and `nonliving_forms.html`, and `transformations.html` for Chapter XVII). Thompson's own
figures, which are public domain, sit in `growth_and_form/img/` named by figure
number, and each demo shows the relevant ones next to the working version with
page references to the 1917 text. The pages share a look (cream paper, a serif
face, sepia rules, red accent) written into each file's `<style>`, with no shared
stylesheet. They fetch nothing beyond their own images. When adding a demo, add
the page, link it from the chapter's entry in `index.html` in place of the
"planned" line, and keep page references to the 1917 pagination. It is listed
under "Other Apps" and not counted as a clock. Don't apply the clock-file
conventions to it.

`compneuro/` is the course site for BME 450/550 Computational Neuroscience at
UAB, Spring 2027, a first draft. It has five main pages: `index.html` (the
home page, which opens with a book-style cover and a preface and also holds how
a week works), `modules.html` (the schedule week by week, then the modules and
assignment briefs), `readings.html`, `grading.html` and `tools.html`. The site is laid out like a textbook:
`contents.html` is a table of contents built from `course.js` (front matter, the
modules as Parts I to V and the assignments as Chapters 1 to 13, end matter), and
the end matter is the readings, `glossary.html` (terms and a notation table, each
linked to the headings of the background pages that use them) and
`book-index.html` (an index and a colophon). Contents, Glossary and Index
are linked from every footer. There is no link back to the clock gallery.
`schedule.html`, `rhythm.html` and `tas.html` are forwarding stubs for old links
(the course has no TAs: Dr. Bolding runs every class and is the only source of help). It
also has `start.html` (Start here), the one link to give students: the first
weeks as a dated checklist (the `start` list in `course.js`), the weekly routine
and where to get help. **First-weeks instructions live only there**; other pages
link to it instead of repeating dates or steps. `cheaha.html` (how to use Cheaha),
`github.html` (handing in through GitHub's website, the course's default) and
`git.html` (git from a terminal, optional) are how-to reference, linked from the
tools page rather than the nav. There is a background page for each assignment in
`background/` (`a1.html` to `a13.html`), all sharing `style.css` (system fonts
set as a modest textbook, serif text on warm paper with small-caps labels and
numbered equations, while the nav, tables and controls stay sans; one accent
colour, light and dark, print styles) and the same header and top navigation. Every date, module, assignment, grading weight and reading lives in
`compneuro/course.js`, a plain object on `window.COURSE`, and `site.js` renders
the schedule, modules, weights and reading list from it: the
schedule is derived by walking the class days from `firstClass` to `lastClass`,
placing each assignment's `launch` and `due` (A13's `due: 'demo'` means demo day),
merging the special `sessions` (`noClass: true` marks a day with no meeting) and
dropping `breaks`. So a date changes in `course.js` and nowhere else; `site.js`
shows a warning bar if a date lands on a day with no class or in a break, and
`?today=YYYY-MM-DD` previews the highlighted week. `site.js` finds the site root
from its own URL, so the same file works from `background/`.

Each background page opens, after the brief, with a "Read this first" box: the
short path to read before building and the sections to keep open while building.
It comes from the assignment's `path` in `course.js` (`read` and `build`, each a
list of heading ids with a reason); `renderPath` in `site.js` counts the minutes
from the page's own words and tags every section left out as Optional. Renaming a
heading's id on a background page means changing it in `path` too, or the warning
bar shows. `background/matrices.html` is a matrix primer for students without
linear algebra, attached to A11 through its `primer` in `course.js`, which also
puts it in the contents before Chapter 11.

Each background page explains that week's model in plain language with its
equations in MathML (drawn by the browser, no maths library), what to watch for,
questions for the report-out and the assignment's readings. Its heading, dates,
brief, readings and previous/next links are filled from `course.js`; the prose
is written in the page. Each has a "Try it" demo on plain canvas: A1 reuses
`neuron.js` (the home page's leaky integrate-and-fire neuron, with constant,
frozen or fresh noisy input, 20 trials, a raster and a reliability score), and
A2 to A13 each have their own `background/aN-demo.js` built on the shared
helpers in `demo.js` (`window.Demo`: HiDPI canvases, axes, sliders, segmented
buttons, a seeded random generator). A5 can record a few seconds from the
microphone and A10 can read the phone's motion sensor; both run only on a button
press and the data stays in the page. Below the readings each page has a
folded "Going deeper" section (`<details class="deeper">`, optional theory with
the derivations written out) and the assignment's optional challenges, which
come from its `challenges` list in `course.js` and are not graded.

Every assignment has starter code in `starter/aN/`: `aN_starter.py` (NumPy,
SciPy and Matplotlib, cells marked `# %%`) and `aN_starter.m` (no toolboxes,
sections marked `%%`, with each helper function in its own `.m` file beside it,
since a script's local functions are not portable between MATLAB and Octave),
plus small sample data where the assignment uses a recording. A starter gives
the brief's starting point and stops short of its minimum: it runs as it is,
draws its plots and prints what is left, and the student's part is marked
`TODO`. The MATLAB files are tested in GNU Octave. Each assignment also has
`aN_matlab.zip`, its MATLAB files and sample data in one folder `aN`, built by
`compneuro/tools/make_matlab_zips.py` from the `files` and `zip` of its
`starter` in `course.js`: rerun that script whenever a starter `.m` file or
sample data file changes, or the zip goes stale. A5, A7, A8 and A10 have a
browser task in `tasks/` (`aN.html` with `aN.js`) that the student runs on
themselves: a voice recorder, a reaction-time task, a light-and-sound
localization task and a phone motion logger with a metronome. Each saves its
data as a WAV or CSV file on the student's own device, in the format the
starter reads, and sends or stores nothing. An assignment's `starter`, `task`
and `data` (an open dataset, such as A4's natural images) appear under
"Materials" in its brief, and `tools.html` lists every starter. Readings are
`{ authors, year, title, source, url, free, note }`, and each was checked against
PubMed or the publisher. Each assignment marks exactly one `required: true` (read
by everyone) and at most one `grad: true` (read by BME 550 students as well); the
rest show as optional, under "Going further"; `readings.html` gathers them, with `generalReadings` for
the course-wide books, and can show only the free ones. The site is public: no
student names, rosters, grades or enrollment numbers, and the
only contact details are the instructor's email address, texting
number and web site (markbolding.com, where office hours are scheduled). It fetches nothing. It is listed under
"Other Apps" and not counted as a clock. Don't apply the clock-file conventions
to it.

`idne702/` is the course site for IDNE 702 Topics in Neuroengineering II, a
separate graduate class that meets once a week, on Wednesdays. It is a close copy
of `compneuro/`, with the same assignments, demos, starters and code, its own
`course.js` dates and its own class repository. Each Wednesday reports on last
week's assignment and then launches the next. `gradForAll: true` in its
`course.js` makes the `grad: true` readings required for everyone, and every
student writes a review paper (dates in `reviewPaper`) in place of the Specific
Aims page. From `critiquesFrom` on, the schedule names each week's `grad: true` paper
for a student-led critique. The two sites never mention or link to
each other. A fix to anything they share (background pages, demos, starters,
tasks, `site.js`, the Cheaha guide) goes into both; the repository names, folder
names (`~/idne702`) and dates are what differ. Each site has its own
`tools/make_matlab_zips.py`, which rebuilds only that site's zips, so run both
after changing a shared starter. It is listed under "Other Apps"
and not counted as a clock. Don't apply the clock-file conventions to it.

`dicom/` is DICOM Explorer, a three-plane viewer and tag browser for DICOM files
the user opens or drops in, listed under "Other Apps" and not counted as a
clock. It is one self-contained `dicom/index.html` with its own parser: explicit
and implicit VR, big endian, deflated, RLE, and baseline JPEG through the
browser's decoder. Other compressed transfer syntaxes still show their headers
but not their pixels. Modality and VOI LUTs in the file are applied, and a set
of display colour maps sits beside the window controls. Files are read locally and nothing is fetched or sent.
The "Demo" button writes a synthetic phantom series as real DICOM bytes in
memory, so it goes through the same parser. Don't apply the clock-file
conventions to it.

`desktop_widget/` holds native macOS apps rather than web pages: small floating
SwiftUI windows, currently an analog clock, a word clock ported from
`clocks/art/word_clock.html`, Soma Player (a SomaFM radio, with tilderadio too, as a floating window or an edge drawer), Dial Timer (a round timer), Month Calendar
(this month's calendar),
Text Drawer (a tab at the screen edge that slides out to the text you've dropped or pasted
on it, as cards to copy or drag back out),
SDF Post (a pad in an edge drawer like Text Drawer's, whose text it posts, over
ssh, to an SDF member's web blog, phlog and gemlog at once),
Server List (a menu bar item listing servers that opens Screen Sharing or SSH),
Dock Clock (an analog or digital clock, chosen from its Dock menu, drawn into its
Dock icon, with no window),
Dock Load (CPU load and memory pressure as rings in its Dock icon, likewise
windowless, with the busiest processes in its Dock menu),
Map Browser (an OpenStreetMap browser built as an ordinary windowed app, with a
menu bar, Dock icon and Settings, rather than a floating widget, with layers from
the 67 Counties wall map: Alabama's county borders and your county pins, the long
trails, and state parks fetched live from OpenStreetMap, plus the Corps of
Engineers' campgrounds; the county, trail and campground data is generated into
`Maps/AlabamaData.swift` and `Maps/CorpsData.swift` by `Maps/tools/build_layers.py`),
Text Extractor (another ordinary windowed app: drop a PDF or Word document on it
for its plain text),
Manicule (a Markdown text editor with light syntax colouring and no
preview, likewise an ordinary app, built on SwiftUI's `DocumentGroup`, with a
tag line and mouse buttons after Tagline's, for its Edit language, the shell and sums; `Syntax`,
`Prompt` and `Pointing` use only Foundation, so they can be tested without a Mac;
keep them that way, and keep it so that a click in ordinary prose runs nothing),
Tagline (likewise, but in plain AppKit: an editor and shell after Plan 9's Acme,
with tiled windows under editable tags, where the middle button runs text and the
right one opens or finds it; the engine, `Address`, `Sam`, `Plumb`, `Tag`, `Strip`,
`Files`, `Shell`, `Words` (your own commands, from a file), `Terminal`, the pty behind its `win` windows, `Completion`, their Tab, and `Remote`, the `tagline` command that scripts work its windows with, uses only
Foundation, so it can be tested without a Mac, and the parts Manicule also
uses are in `Shared/Acme`, named in each app's `Sources.txt`; keep it that way, and keep shell
commands to what the user explicitly runs; the two apps share the words file and the scripts
folder (the scripts it starts with are in `Shared/Acme/Examples.swift`, and its README.md is
written from the comment at the top of each, so describe a script there, not in the apps'
Help, which covers scripts in general), and each answers
`tagline` for its own windows in its `Serving.swift`; `Shared/Undo`,
which is AppKit, has the workaround for a macOS bug that spoils Redo in long texts),
DICOM Viewer (another ordinary windowed app: open or drop DICOM files or folders
for their series, window and level, and tags, with a Swift port of the parser in
`dicom/index.html`),
Stipple (likewise an ordinary app: drop a picture on it to redraw it in
weighted Voronoi stipple dots or one continuous "TSP art" line, saved as SVG or
PNG),
Polyhedra (likewise: the five Platonic solids to turn over, each morphing into
its dual through the truncations between, with numbers measured from the shape),
Gopher Browser (likewise: a browser for gopherspace over raw TCP, Gemini
over TLS, Spartan, finger and anonymous FTP, with start pages for Gemini and FTP
built in, bookmarks and searches, telnet links opened in Terminal through a
small telnet client of its own, and the Mac's handler for `gopher://`,
`gemini://`, `spartan://`, `finger://` and `ftp://` links),
News Reader (likewise: a Usenet newsreader over NNTP, with subscriptions,
threads, read marks, follow-ups and new posts, and logins kept in the Keychain),
Relay Chat (likewise, but it stays connected with its window closed: an IRC
client with SASL logins, a Dock badge and notifications for mentions),
Offsite (likewise: a Finder-like window on an rsync.net account, or any SSH
account, over the Mac's own sftp and key, with uploads, downloads and the
account's ZFS snapshots to look back through),
Panorama (likewise: drop overlapping photos on it and it stitches them into
one panorama, with its own corner matching, RANSAC and bundle adjustment in
Swift, since Vision's image registration only follows small movements, and
saves it at full size, or a burst as a GIF held steady on the background),
Planner (likewise: the Mac's calendars, read through EventKit and never
changed, as a week planner, a day's timeline beside its events written out, a
month of busy days and a year shaded by hours booked, a reinterpretation of the
Android PixelCal; distinct from Month Calendar, which shows no events),
Airwaves (likewise: the radio around the Mac, read through CoreWLAN and
CoreBluetooth and only listened to, as Wi-Fi channel charts, the joined
network's signal and noise over five minutes, and nearby Bluetooth LE devices,
a reinterpretation of the Android PixelAir; it needs Location access, since
macOS hides Wi-Fi names without it),
Magpie (likewise: a small game for a D-pad and two buttons, made for an 8BitDo
Zero 2 and read through GameController, with the keyboard as well; a magpie
carries shiny things to its nest at night while owls hunt it; the rules are in
`Magpie/Garden.swift`, apart from drawing and input, so a bot can play it to
check the balance),
Rushlight (likewise: a tiny dungeon made for an Xbox controller, with sticks,
an analog trigger and rumble, that other pads and the keyboard play too; five
laid-out-by-dice cellars whose stairs open once their braziers are lit; the
rules are in `Rushlight/Cellar.swift`, kept apart the same way),
Copperhead (likewise: a sideways space shooter in the manner of a 1990s demo,
made for an 8BitDo Pro 2's D-pad, triggers and rumble; the copper bars charge a
beam while the ship is inside one; the whole picture, the pre-rendered ships and
the music are worked out in Foundation-only Swift, from `Shared/Pixels/Screen.swift`
up to `Game.swift`, so a bot can play it and its frames can be looked at without a
Mac; keep it that way),
Pocket Change (likewise, in `Pocket/`: five one-minute games for a D-pad and one
button, made to suit an 8BitDo Pro 2 or Zero 2; each game is a `Toy` in a file of
its own with a `bot()` that plays the demonstrations and checks the medals, all
Foundation-only in the same way; it and Copperhead share the screen in memory,
the lettering, the synthesiser, the Metal set-up and the rumble in
`Shared/Pixels`, named in each app's `Sources.txt`, which build.sh reads),
Tall Order (likewise, in `Tall/`: walkers and tanks from the cockpit of either,
the left stick walking and the right one twisting the torso, with heat, plates
that wear out a side at a time and houses to knock down, seven machines to
drive, a hangar between fields for upgrades (`Kit.swift`, `Hangar.swift`), and a
giant crawler to stop at the end, shot apart a gun and a tread at a time
(`Behemoth.swift`);
the voxel ground,
the drawing, the smoke and the treads are in `Shared/Voxel`, and the screen, the
synthesiser and the rumble in `Shared/Pixels`; the rules are in
`Battle.swift` and `Machine.swift`, the enemies in `Minds.swift`, and `Bot.swift`
plays it, all Foundation-only in the same way),
Thin Air (likewise, in `Thin/`: a space fighter game from the cockpit, with the
left stick steering and the right one for speed and dodging; `Lens.swift` draws
with a camera that can point any way, over skies painted once on the inside of a
box, the shapes and vector sums are in `Shared/Solid`, which Tall Order uses too,
and the screen, synthesiser and rumble in `Shared/Pixels`; the rules are in
`Fight.swift`, the raiders in `Minds.swift`, and `Bot.swift` plays it, all
Foundation-only in the same way),
Star Turret (in `Turret/`, apart from the rest: a seated space gunner for a Windows
Mixed Reality headset, in C++, Objective-C++ and Metal, with a Makefile of its own
because build.sh only compiles Swift, and needing macOS 26 and Homebrew's hidapi
and libusb; the rules are in `Turret/src/game.cpp`, plain C++ that a bot plays in
`make test`, which needs no headset; never commit the calibration of a real
headset, which carries its serial number),
Cat on the Rails (likewise: a cozy game, mouse first, with the keyboard or a
controller as well, in `Rails/`; a cat travels the world by train and plane,
tasting three dishes and a glass in each of 19 cities and filling a journal with
stickers, dishes, a Spice Trail, glasses and cat friends; the challenge is
paying fares in fish coins, earned in a one-minute café-serving shift
(`Rails/Shift.swift`), in a "Where's it from?" quiz on the dishes and drinks
(`Rails/Quiz.swift`), and by carrying treats in a three-slot satchel to the
cats who wish for them, but there is nothing to lose; spare coins buy keepsakes
for the cat to wear from a little stall in each city (`Rails/Shop.swift`); the cities, dishes and routes are written out in `Rails/World.swift`, and
everything is drawn in code, though PNGs in `Rails/Resources/Art`, which
build.sh copies into the app as it does any app's `Resources` folder, stand in
for dishes, glasses and city scenes, as `Rails/Art.swift` describes),
Raster Time (a screen saver, not an app, in `Raster/`: nine demoscene effects in
one Metal shader, `Raster/Resources/Parts.metal`, compiled from source at run time,
each a function of pixel and time alone; `Saver.swift` in place of `App.swift` is
what makes build.sh build a `.saver`, and it works round macOS not telling savers
to stop)
and Widget Bar
(a menu bar item, with an optional floating toolbar, that opens the others and
flips their Float on Top; it finds them by
the `DesktopWidget` key build.sh adds to every Info.plist). Each app is a folder with `App.swift`
(the `@main` entry, which calls `DesktopClock.run`), `Icon.swift` (an `IconFace`
view the build renders into the app icon) and its own views; `Shared/` has the
floating window, the edge drawer, right-click menu, `FloatPin`, the shared accent colour (draw
highlights with the `accent` environment value, not a fixed colour) and the icon
renderer.
`desktop_widget/Archive/` holds apps that are no longer built, currently Hull Down,
the tank game that Tall Order replaced, and Reveal Codes and Pilcrow, Markdown
editors after WordPerfect 5.1 and Word 5.1a, with the engine they share in
`Archive/Shared/Markup`. Their source is kept,
but they aren't in the `CLOCKS` table or the lists of apps, and aren't maintained;
`desktop_widget/Archive/README.md` says why and how to bring one back.
`desktop_widget/build.sh [name…] [--run|--install]` builds them with `swiftc`
(no Xcode project; Apple Silicon, macOS 14+), and a new app needs a line in its
`CLOCKS` table. `desktop_widget/build/` is gitignored. Install steps and usage
are in `desktop_widget/README.md`. Unlike the rest of the repo this does have a
build step: verify changes by building and running the app, not in a browser.
Don't apply the clock-file conventions to it.

`plate/` is a separate, self-contained installable PWA (manifest + service worker + icons) unrelated to the clock collection; it lives at the repo root rather than under `clocks/` and is listed under "Other Apps" in `index.html`, not among the clocks or in their counts. Treat it as its own project — don't apply the clock-file conventions below to it, and don't fold it into `clocks/`.

## Building and Running

The web pages have no build process; only the native apps in `desktop_widget/` are built.

### Viewing clocks
Open `index.html` directly in a browser for the gallery, or open any clock file under `clocks/<category>/` directly.

```bash
xdg-open clocks/retro/binary_clock.html   # Linux
open clocks/retro/binary_clock.html       # macOS

# Or serve locally (needed for clocks that fetch/import cross-origin modules):
python3 -m http.server 8000
# then visit http://localhost:8000/
```

There is no build, lint, or test command for the web pages — verify changes by loading the HTML file in a browser and checking the console for errors. The one build step in the repo is `desktop_widget/build.sh` for the native macOS apps, described above. The language clocks load their interpreters from jsDelivr, so they need a network connection; `glsl_clock`, `mos6502_clock` and `befunge_clock` are the exceptions.

### Deployment
The site deploys as static assets via Cloudflare Workers (see `wrangler.jsonc`: `assets.directory` is `.`, `nodejs_compat` flag enabled). `wrangler deploy` serves the repo root as-is; there's no build step to run first. `.assetsignore` keeps the git history and `desktop_widget/` off the site: Cloudflare rejects a deploy with any file over 25 MiB, and the history's pack file is bigger than that.

## Development Conventions

### Adding a New Clock

1. Pick the right category directory under `clocks/` (`art`, `nature`, `retro`, `simulation`, `utility`); only create a new one if the clock genuinely doesn't fit an existing category.
2. Name the file `descriptive_clock.html` (snake_case, ends in `_clock.html`).
3. Keep the clock fully self-contained: styles in `<style>`, logic in `<script>`, no build step. Only pull in a CDN library (Three.js, Matter.js, SunCalc, etc.) when the concept genuinely needs it.
4. Add an entry to `index.html`: an `<a class="clock-row">` with `href="clocks/<dir>/<file>.html"`, a `title` attribute holding the full description, and `.clock-name` + `.clock-description` spans. Place it in the `.clock-list` of the matching `<section class="category">` — and for a literary clock, in the `.clock-list` under the right `.group-title` sub-group. Add `data-keywords="<author> <source work>"` so the clock is findable by author as well as by title. Counts in the tabs, headings and tagline are derived from the DOM at load, so there is nothing to bump by hand. A new clock goes in the index only; to feature it on the front page too, see "`index.html` gallery" below.
5. If it's part of the literary series, add/update its entry in `LITERARY_CLOCK_IDEAS.md` (move it into "Currently Implemented" with a ✅ and one-line description).
6. Implement responsive sizing with CSS `clamp()`. Add dark mode via `prefers-color-scheme` where it fits — not all clocks use it; many literary/art clocks are intentionally locked to one themed palette.
7. If the change affects overall project structure or conventions, mirror it into `CLAUDE.md`, which documents the same architecture for Claude Code.

### Common Implementation Patterns

**Time updates**
- Simple digit/text clocks: `setInterval(updateClock, 1000)`.
- Smooth/physics/canvas animations: `requestAnimationFrame(animate)` loop.

**Responsive sizing**
```css
font-size: clamp(min, preferred, max);
```

**Canvas sizing (HiDPI)** — size the backing store in device pixels and scale the
context once, so the canvas stays sharp on Retina and 4K displays. Keep CSS-pixel
`width`/`height` variables for the drawing code to use; reading `canvas.width`
after this returns device pixels, not layout pixels.
```javascript
function resizeCanvas() {
    const dpr = window.devicePixelRatio || 1;
    width = window.innerWidth;
    height = window.innerHeight;
    canvas.style.width = width + 'px';
    canvas.style.height = height + 'px';
    canvas.width = Math.round(width * dpr);
    canvas.height = Math.round(height * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
}
```
Read `devicePixelRatio` inside the handler rather than once at load, so dragging
the window to a display with a different ratio re-scales correctly.

**Dark mode** (where used)
```javascript
if (window.matchMedia('(prefers-color-scheme: dark)').matches) {
    document.documentElement.classList.add('dark');
}
```

**Date formatting** — most clocks spell out day/month names locally rather than relying on `Intl`:
```javascript
const days = ['Sunday', 'Monday', ...];
const months = ['January', 'February', ...];
```

**`index.html` gallery** — a single static file with two views. It opens on the front page: the 12 featured clocks as `.feature` cards in `.feature-grid`, each with a picture in `thumbs/<clock file name>.jpg` (640x480), and a button to `#all`, the whole index. A `front` class on `<html>` picks the view; it is set in the head before first paint, and dropped for `#all` or while there is text in the search box, so a search on the front page covers every clock. Keep the featured set at about 12, swapping one out when one goes in; featured clocks stay listed in the index as well.

In the index, a sticky `.controls` bar holds a `#search` box and a `.tabs` nav (`data-filter` per button). Below it sits one `<section class="category" data-category="...">` per category, each holding one or more `.clock-list` grids of `.clock-row` links. The Literary section splits its list into sub-groups, each introduced by a `.group-title` `<h3>` immediately before its `.clock-list`.

The inline `<script>` builds a cached search index per row from the row text, its `data-keywords`, its group heading and its category heading — so "kafka" finds The Trial and "shakespeare" finds all three plays. It then toggles a `.hidden` class on non-matching rows, and on any group heading, list or category left empty. The tab filter and the search box combine with AND. `/` focuses the search box and Escape clears it. Descriptions are truncated to a single line in CSS; the full text stays in the DOM (so search still matches it) and in `title=` for hover.

**Gallery category vs. directory** — these are deliberately not the same. `clocks/art/` holds both the literary series and the abstract/colour clocks; in the gallery the literary ones appear under the `literary` section and the rest under `art`. The directory is where a file lives; the section is how it is browsed. Don't move files to make the two line up.

**CDN libraries in use** — Three.js (`sundial_clock`, `xyz_clock`), Matter.js (`gravity_clock`), SunCalc (`sun_moon_clock`, `timeline_clock`), all from cdnjs. Prefer these over adding a new dependency unless a clock's concept requires something else, and load them from cdnjs so there is one CDN to trust. Neither Three.js clock uses OrbitControls: `xyz_clock` carries a small inline orbit control instead, which avoids pulling a second copy of Three.js through a module CDN.

**Language clocks** — nine clocks in `clocks/retro/` each run a real interpreter, compiler or emulator in the page, show the program they run beside the output, and give the visitor a prompt in that language (an editor, for the shader, the 6502 and Befunge). Each program sits in a `<script type="text/plain" id="jprogram">` or `id="program"` block, which is both what the source panel shows and what the page loads, so edit it there. The interpreters are not on cdnjs, so the six that need one are the exception to the one-CDN rule and load from jsDelivr, pinned to an exact npm version or GitHub commit. None of the engines is copied into the repo. Ideas for more, ranked, with the engine each would need, are in `LANGUAGE_CLOCK_IDEAS.md`; check it before starting one and update it when one is built.
- `j_clock`: the J Playground's WebAssembly build (`jamalgam.js` plus a ~5 MB `jamalgam.wasm`, J's standard library embedded), pinned to one commit of `jsoftware/j-playground`, which carries no licence file. The page uses only `em_jinit` and `em_jdo`. Inside `{{ }}` definitions don't use `u`, `v`, `m` or `n` as local names: J reads a body that mentions them as an adverb or conjunction.
- `bqn_clock`: BQN's reference implementation, `docs/bqn.js` from `mlochbaum/BQN` (ISC), plus its BQN386 font. `bqn.js` is a classic script that declares many short global names (`run`, `str`, `list`), so the page's own script is wrapped in a function to avoid clashes. Definitions persist through a session made with `•ReBQN {repl⇐"loose"}`.
- `forth_clock`: WAForth from npm (MIT) through jsDelivr's `+esm` wrapper, which puts the class at `default.default`. The page runs two Forth machines, one for the clock and one for the prompt, so a visitor's stack never mixes with the clock's. `TIME` reaches the page's clock through `SCALL`. WAForth has no `.R`, so use pictured numeric output (`<# #S #>`).
- `prolog_clock`: Tau Prolog 0.3.4 from npm (BSD-3), `core.js` and `lists.js`. Tau compiles grammar rules wrongly when the body has a constant terminal such as `[past]` (the rest of the list is left unbound), so every word goes through `word(W) --> [W].` Keep it that way. `write/1` output is caught by replacing the session's `standard_output.stream`, and queries run one at a time through a promise queue.
- `lisp_clock`: BiwaScheme 0.8.3 from npm (MIT), its ES module `release/biwascheme.mjs`. The face is an SXML-style list that the program's own `->svg` turns into markup, which the page puts in the DOM as is. `display` output is caught by setting `Port.current_output` to a `Port.CustomOutput`. The clock and the prompt share one global environment, so a visitor can redefine the clock's functions while it runs.
- `glsl_clock`: a WebGL fragment shader, compiled by the browser's own GLSL compiler, so it loads nothing and works offline. It uses WebGL 1 (GLSL ES 1.00) for the widest support and drops to `mediump` on GPUs without `highp` in fragment shaders. The only inputs are the uniforms `u_resolution`, `u_time` (seconds since local midnight) and `u_view`; the shader computes the hands itself. The editor recompiles as the visitor types and keeps the last program that compiled running when an edit fails. Under reduced motion it draws once a second with `u_time` floored, so the second hand ticks instead of sweeping. It has four shaders, each in its own `<script type="text/plain">` block (`program`, `program-ink`, `program-meta`, `program-brass`) and chosen with buttons or the URL hash (`#ink`, `#meta`, `#brass`): the classic distance-field face, an ink wash (noise-roughened distances soaking into paper), metaballs (the hands joined with a smooth minimum) and brass (a raymarched 3D dial with soft shadows, whose second view shows the steps each ray took). Each keeps its own edits while another is showing, and each has its own cap on the canvas size, lowest for brass, since it does the most work per pixel.
- `sql_clock`: sql.js 1.15.2 from npm (MIT), SQLite 3.54 compiled to WebAssembly: `dist/sql-wasm.js` plus the `sql-wasm.wasm` it fetches through `locateFile`. The program is three views (`now`, `hands`, `face`); `face` is a recursive CTE over a 41 x 21 grid whose rows, joined with `group_concat(... ORDER BY x)`, are the picture. It needs SQLite's math functions (`sin`, `cos`, `sqrt`, `pi`), which this build has, but not `mod()`, so use `%`. The time comes from `strftime(..., 'now', 'localtime')`, which follows the browser's time zone. The clock and the prompt share one in-memory database, so a visitor can drop and recreate the views while it runs.
- `mos6502_clock`: a 6502 and a two-pass assembler, both written in the page, so it loads nothing. The emulator covers the 151 documented NMOS opcodes, decimal-mode `ADC`/`SBC` and the `JMP ($xxFF)` page-wrap bug, with near-real cycle counts (no page-crossing extras); an undocumented opcode stops the CPU with a message. It runs at 1 MHz against the real clock, budgeted per animation frame. Three devices sit at `$D000`: a clock chip (`$D000`-`$D002`, BCD hours, minutes, seconds, latched when `$D000` is read), `TIMER` (`$D003`; its interrupt is raised on every real second and held until this is read) and six LED digits (`$D010`-`$D015`, segment bits `-gfedcba`). The program reads the clock chip once at reset and keeps the time itself in the IRQ handler. Every instruction from an interrupt to its `RTI` is recorded and replayed over the listing during the next second; reduced motion turns the replay off. When the tab comes back from being hidden, the CPU is reset, so it reads the clock chip again.
- `befunge_clock`: a Befunge-93 interpreter written in the page, so it loads nothing: the full instruction set on an 80 x 25 torus of bytes, with an empty stack popping 0 and division by zero giving 0. `&` answers the hours, minutes and seconds in turn, all read at one moment; `~` answers the characters of `HH:MM:SS` and a newline. The program is three rows: the pointer circles a rectangle, putting the digits into row 1 with `p`, so the clock is part of the program's own grid. Only the part of the grid that holds the program is drawn, and it grows if the pointer or a `p` leaves it. The readout under the grid copies row 1, columns 2 to 9, only when the pointer passes (0, 0), so a half-written time never shows. At the default 400 steps a second a lap of 102 steps takes about a quarter of a second.

**GPU simulations** — `clocks/simulation/turing_clock.html` runs a Gray–Scott reaction–diffusion system on a 400 x 400 grid with two WebGL 1 framebuffers, ping-ponging one step per draw. Each chemical is stored as 16 bits split across two 8-bit channels (`U` in red and green, `V` in blue and alpha) rather than in float textures, so it works on every WebGL device, phones included; the paint shader blends the packed values by hand, since the GPU can't filter them. The time enters only as the map of the two rate constants `F` and `k`: patterns survive inside the hands' and marks' shapes and die elsewhere. New ground is seeded in 6 x 6 patches, since a single seeded cell just diffuses away. The rules each cell runs (`F` and `k` for each region and the two update lines) are a block of GLSL in `<script id="rules">`, shown in an editor and spliced into the step shader at `//@RULES@` after a `#line 1`, so compile errors name the visitor's own line numbers. Copy this layout for another grid simulation on the GPU.

**Other network calls** — `circadian_clock` reverse-geocodes the browser's coordinates through `nominatim.openstreetmap.org` to name the user's location. It is the only clock that sends location data off-device, it degrades to plain coordinates when the call fails, and OpenStreetMap's usage policy is not written for anonymous static-site traffic. Don't copy the pattern into new clocks without a reason.

**Reduced motion** — clocks whose motion is decorative rather than timekeeping should hold still when the visitor asks them to. For a canvas layer, stop scheduling the loop so one frame stays on screen; where the readout is written from inside that loop, keep it ticking on an interval.
```javascript
const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
function animateSnow() {
    // ...
    if (!reduceMotion.matches) requestAnimationFrame(animateSnow);
}
```
Animations that carry the time (a sweeping second hand, a turning epicycle) are not decoration and should keep running.

## Literary Clock Series

`clocks/art/` contains a large, ongoing series of literature-themed clocks (Kafka, Dante, Ulysses, Infinite Jest, Dune, Hamlet, etc.), each reinterpreting a source work's structure or themes as a timekeeping device. `LITERARY_CLOCK_IDEAS.md` is the running backlog/tracker for this series — check it before starting a new literary clock to avoid duplicating a concept, and update it once a listed idea is implemented. One entry, `slow_post_clock.html` (The Slow Post), is original fiction rather than a reinterpretation: a short story in 23 pages, mostly letters, that the reader turns in order. The wall clock in the drawing shows the real time, the hour sets the light, and nothing is ever locked by the clock. The time enters the story twice, at the end: the last letter asks how long it took to arrive and is answered with the present moment, and the reader signs a book that is dated the same way. The page reached and the signatures stay in `localStorage` (key `slow_post_letters`). Each page is a `<section>` with the next button's label in `data-next` and the drawing's state in `data-scene` (`dark` after Ilse takes the lamp, `lamp2` once it is replaced). The dates and distances agree with each other (two years a letter, forty runners, twelve hundred days on foot), so check them all if you change one. An earlier version, a hypertext novella with the letters gated by date, is in the history of PR 21.
