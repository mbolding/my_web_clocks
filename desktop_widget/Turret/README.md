# Star Turret

A seated space gunner for a Windows Mixed Reality headset (Acer) on an Apple silicon Mac, played with an 8BitDo Pro 2. You look to aim.

**Needs:** an Apple silicon Mac with macOS 26, the Swift and C++ command-line tools, and `brew install hidapi libusb`. Then `make install` puts it in `~/Applications`. Without a headset it offers to play in a window instead: the right stick or the mouse looks.

**Start:** quit any other app that uses the headset, such as WMR Desk, plug in the headset's USB, wait 10 seconds, plug in HDMI, then open **Star Turret**.
**Quit:** hold `+` for two seconds, press `Q`, or Control-Option-Command-Q from any app. Unplug the headset's HDMI before the Mac sleeps.
It was made for an Acer AH101. A Lenovo Explorer should work too, but has not been tried. macOS hides some headsets' screens from apps, and then the headset stays gray: a display override with `is-hmd` set to false for it, in `/Library/Displays`, was needed for the Acer.

| Pro 2 | Keyboard | |
|---|---|---|
| look | | aim; the sight helps a little |
| R2 (or A, B, X, Y) | Space | fire, hold it; the guns overheat |
| L2 | L | missiles: hold, look at up to eight ships, let go |
| L | P | pulse: clears all shots and hits everything near |
| R | V | center the view |
| D-pad, left stick | arrows | turn the seat 30 degrees; choose in a menu |
| + (or −) | Esc | pause |

For rumble, set the Pro 2's switch to X and connect it over Bluetooth. Plugged in by USB as a generic controller, macOS offers no rumble for it.

Around the sight: shield on the left, heat of the guns on the right, arrows to what is out of view (red: urgent). A carrier comes every fifth wave: its four pods first, then the core. The menu has three difficulties, and "Enemies: in front only" for a sofa.

## Build and check
```
make app
make test                                   # rules, 72 games by a bot, sounds, controller, lens: all offline
build/star-turret --shot out.png --play 9 --wave 5 --seed 3        # a picture
build/star-turret --bench --play 20 --wave 9 --calib tests/data/made_up_headset.json
build/star-turret --preview --quiet --demo   # a silent window in which the bot plays
```
`src/game.cpp` has the rules, `src/render.mm` and `src/shaders.h` the picture, `src/synth.h` every sound. `tests/data/made_up_headset.json` stands in for the calibration a headset hands out; its numbers belong to no real one.

Camera pictures are only compared in memory against drift, never saved. The app does not use the network.

## Credits

The headset runtime in `runtime/`, the lens maths, the vector helpers in `src/geometry.h` and the frame pacing come from [wmr-explorer-macos](https://github.com/qjoly/wmr-explorer-macos) by Quentin Joly, under the MIT license (`runtime/LICENSE-wmr-explorer`), changed here to know the Acer, to turn down damaged data from a headset and to survive a restart of its clock. Its `wmr_config_key.h` is from [Monado](https://gitlab.freedesktop.org/monado/monado), Copyright 2021 Jan Schmidt, under the Boost license (`runtime/THIRD_PARTY_NOTICES.md`). A built app carries hidapi (BSD 3-Clause) and libusb (LGPL 2.1 or later) as separate libraries, with their licenses. The pictures, sounds and music are all worked out by the game's own code.
