BREW := /opt/homebrew
MIN  := -mmacosx-version-min=26.0
INC  := -Isrc -Iruntime -I$(BREW)/include/hidapi -I$(BREW)/include/libusb-1.0
CF   := -O2 -Wall $(MIN) $(INC)
RT   := $(patsubst runtime/%.c,build/rt_%.o,$(wildcard runtime/*.c))
OBJ  := build/game.o build/render.o build/sound.o build/pads.o build/main.o $(RT)
APP  := build/Star Turret.app
LIBS := -L$(BREW)/lib -lhidapi -lusb-1.0 $(addprefix -framework ,AppKit Metal QuartzCore Carbon IOKit ImageIO GameController CoreHaptics AVFoundation)
HDR  := $(wildcard src/*.h runtime/*.h)

all: app
build/star-turret: $(OBJ)
	clang++ $(MIN) $^ $(LIBS) -o $@
build/rt_%.o: runtime/%.c $(HDR) | build
	clang $(CF) -c $< -o $@
build/%.o: src/%.cpp $(HDR) | build
	clang++ -std=c++17 $(CF) -c $< -o $@
build/%.o: src/%.mm $(HDR) | build
	clang++ -std=c++17 -fobjc-arc $(CF) -c $< -o $@
build:
	mkdir -p build
build/gamecheck: tests/gamecheck.cpp build/game.o $(HDR)
	clang++ -std=c++17 $(CF) tests/gamecheck.cpp build/game.o -o $@
build/soundcheck: tests/soundcheck.cpp $(HDR) | build
	clang++ -std=c++17 $(CF) $< -o $@

# The icon is a picture of the game, drawn by the game.
build/AppIcon.icns: build/star-turret tools/icon.swift
	./build/star-turret --shot build/icon.png --play 8 --wave 5 --seed 3 --width 1640 --fov 62
	swift tools/icon.swift build/icon.png build/AppIcon.iconset
	iconutil -c icns build/AppIcon.iconset -o $@

# Offline: no headset, no window.
test: build/gamecheck build/soundcheck build/star-turret
	$(MAKE) -j4 test-game test-sound test-pad test-lens
test-game:
	./build/gamecheck
test-sound:
	./build/soundcheck
test-pad:
	./build/star-turret --pad
test-lens:
	python3 -I tests/check_pixels.py tests/data/made_up_headset.json build

# The two Homebrew libraries travel inside the app, so a Homebrew update cannot break it.
app: build/star-turret build/AppIcon.icns
	rm -rf "$(APP)"
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Frameworks" "$(APP)/Contents/Resources/licenses"
	cp Info.plist "$(APP)/Contents/"
	cp build/star-turret "$(APP)/Contents/MacOS/"
	cp build/AppIcon.icns "$(APP)/Contents/Resources/"
	cp runtime/LICENSE-wmr-explorer runtime/THIRD_PARTY_NOTICES.md "$(APP)/Contents/Resources/licenses/"
	cp $(BREW)/opt/hidapi/LICENSE-bsd.txt "$(APP)/Contents/Resources/licenses/hidapi-LICENSE-bsd.txt"
	cp $(BREW)/opt/libusb/COPYING "$(APP)/Contents/Resources/licenses/libusb-COPYING.txt"
	for l in hidapi/lib/libhidapi.0.dylib libusb/lib/libusb-1.0.0.dylib; do n=$$(basename $$l); f="$(APP)/Contents/Frameworks/$$n"; \
		cp $(BREW)/opt/$$l "$$f" && chmod u+w "$$f" && install_name_tool -id @executable_path/../Frameworks/$$n "$$f" && \
		install_name_tool -change $(BREW)/opt/$$l @executable_path/../Frameworks/$$n "$(APP)/Contents/MacOS/star-turret" && codesign --force --sign - "$$f" || exit 1; done
	codesign --force --sign - "$(APP)"
install: app
	mkdir -p ~/Applications
	rm -rf ~/Applications/"Star Turret.app"
	cp -R "$(APP)" ~/Applications/
.PHONY: all app install test test-game test-sound test-pad test-lens
