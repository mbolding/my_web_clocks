# Web Clocks

A growing collection of creative, self-contained web clock implementations — each one a single HTML file with embedded CSS and JavaScript, no build step and no dependencies beyond the occasional CDN library.

**Live site:** https://web-clocks.mark-bolding.workers.dev

## What's here

88 clocks across five categories. The front page features 12 of them, and the rest are one tap away under "All clocks":

| Category | What it covers |
| --- | --- |
| `clocks/art/` | Color/visual concept clocks, plus a large ongoing **literary clock series** (Kafka, Dante, Ulysses, Hamlet, The Tempest, The Dispossessed, Dune, and dozens more) |
| `clocks/nature/` | Sun, moon, circadian, and sundial clocks |
| `clocks/retro/` | Binary, flip, ASCII, Asteroids, and other vintage-style clocks |
| `clocks/simulation/` | Physics, particle, and agent simulation clocks (gravity, flocking, epicycles, a chaotic double pendulum, ...) |
| `clocks/utility/` | Countdown timers, dial/desktop clocks, pomodoro timers, and other practical tools |

`games/` holds standalone games rather than clocks — currently `chasm.html`, an original cavern flyer written to the Atari 2600's hardware limits, which does tell the time, in the same pixel font it draws everything else with. The other is `four_wells.html`, Klondike patience with a rival: the foundations give power, uncovered cards can be spent for an effect, and each draw from the stock lets the House strike you. Games are listed under "Other Apps" at the foot of the gallery, not among the clocks.

`brain/` is Brain Explorer, a three-plane MNI152 brain viewer with eight public atlases (Harvard-Oxford, Schaefer/Yeo, FreeSurfer aseg, DKT, thalamic nuclei). Click anywhere to read every atlas's label at that point, and drop in your own NIfTI maps as overlays. It needs to be served rather than opened from disk; see [`brain/README.md`](./brain/README.md).

`galaxy_mri/` is Galaxy Traveling-Subject MRI, an interactive teaching page about a multi-site traveling-subject MRI study, with the sites renamed as Star Wars planets and the volunteers as Star Wars characters. It walks through anatomy, resting-state and task fMRI reproducibility with charts, group brain maps, a timing puzzle and a short quiz.

`growth_and_form/` holds interactive figures for D'Arcy Thompson's *On Growth and Form* (1917), added chapter by chapter during a reading of the book. The first is Chapter XVII's theory of transformations: carry a fish, circle, crab or your own drawing through Thompson's deformed co-ordinate nets, see the area and angle change in every cell, push a map until it folds, and fit the same deformation from landmarks with a thin-plate spline. Thompson's own figures are shown alongside. Chapter I has four more: the "simple things" he says took great physicists to explain (a thrown stone, a hanging chain, a soap film's colours, the caustic in a cup), a hanging cord with its force polygon, a drop solved from the Young–Laplace equation alongside a chart of which force wins at each size, and non-living forms (ripples, convection cells, a headland bay).

`compneuro/` is the course site for BME 450/550 Computational Neuroscience (UAB, Spring 2027), a first draft laid out like a textbook, with a cover, preface, table of contents, glossary and index: the weekly rhythm, the schedule with five modules and their draft assignments, a reading list, grading and computing, with a background page for each of the thirteen assignments that explains its model, runs it as an interactive demo in the browser and goes deeper into the theory for anyone who wants it, plus starter code in Python and MATLAB for every assignment, browser tasks for the ones where students measure themselves, and optional challenges. Every date, module, assignment and reading is kept in one data file, [`compneuro/course.js`](./compneuro/course.js), and the pages are built from it.

`idne702/` is the course site for IDNE 702 Topics in Neuroengineering II (UAB, Spring 2027), a separate graduate class that works through the same models once a week, with its own dates in [`idne702/course.js`](./idne702/course.js).

`desktop_widget/` holds native macOS apps rather than web pages: an analog clock and a word clock that float on the desktop, Soma Player (a SomaFM radio), Dial Timer (a round, drag-to-set timer and stopwatch), Server List (a menu bar item that opens Screen Sharing or SSH to your servers), Dock Clock (an analog clock in its Dock icon), Dock Load (CPU load and memory pressure in its Dock icon), Map Browser (an OpenStreetMap browser with ordinary windows and menus), Text Extractor (shows the plain text of a PDF or Word document dropped on it), Manicule (a plain text editor for Markdown files with light syntax colouring), Tagline (a text editor and shell after Plan 9's Acme), DICOM Viewer (a native viewer for DICOM images, series and tags), Stipple (redraws a picture in stipple dots or one continuous line, saved as SVG or PNG), Polyhedra (the Platonic solids, each morphing into its dual through the truncations between), Gopher Browser (a browser for gopherspace and Gemini, with bookmarks and searches), Offsite (a Finder-like window on an rsync.net account, with its snapshots), Magpie (a small game for a game controller or the keyboard), Rushlight (a tiny dungeon for an Xbox controller, other pads or the keyboard), Copperhead (a demoscene space shooter), Pocket Change (five one-minute games), Tall Order (walkers and tanks, from the cockpit), Thin Air (a space fighter game), Star Turret (a seated space gunner for a Windows Mixed Reality headset, built on its own), Raster Time (a demoscene screen saver), and Widget Bar (a toolbar for opening the rest). They build with one script and need an Apple Silicon Mac on macOS 14 or newer; see [`desktop_widget/README.md`](./desktop_widget/README.md) for install steps.

`plate/` is a separate, standalone installable PWA (a QR code generator) hosted alongside the clocks but unrelated to the collection — it isn't part of the gallery.

## Viewing it

Open `index.html` directly in a browser for the full gallery, or open any clock file under `clocks/<category>/` directly — every clock works standalone.

```bash
xdg-open clocks/retro/binary_clock.html   # Linux
open clocks/retro/binary_clock.html       # macOS

# Or serve locally (needed for clocks that fetch/import cross-origin modules):
python3 -m http.server 8000
# then visit http://localhost:8000/
```

There's no build, lint, or test command — everything runs directly in the browser.

## Adding a clock

Pick the category directory that fits (or a new one, if it genuinely doesn't fit an existing category), name the file `descriptive_clock.html`, keep it fully self-contained, and add a card to `index.html`'s gallery grid. See [`CLAUDE.md`](./CLAUDE.md) for the full conventions — responsive sizing, dark mode, date formatting, and the literary series backlog in [`LITERARY_CLOCK_IDEAS.md`](./LITERARY_CLOCK_IDEAS.md).

## Deployment

Deploys as static assets via Cloudflare Workers (see `wrangler.jsonc`) — the repo root is served as-is, with no build step.

## For AI coding assistants

This repo includes [`CLAUDE.md`](./CLAUDE.md) and [`GEMINI.md`](./GEMINI.md), which document the architecture and conventions for Claude Code and the Gemini CLI respectively. Keep them in sync when project structure or conventions change.

## License

[MIT](./LICENSE)
