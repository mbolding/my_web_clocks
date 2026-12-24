#!/bin/zsh
# Builds the floating desktop clocks with the Swift command-line tools; no Xcode needed.
# Each clock is a folder holding App.swift (the @main entry), Icon.swift (its app icon)
# and its face; Shared/ has the window, menu, accent colour and icon code they all use, and
# a folder's Sources.txt can name more source folders it shares with another app.
# A folder with Saver.swift instead of App.swift is a screen saver: it's built as a .saver,
# --install puts it in ~/Library/Screen Savers, and --run plays it in a window.
#   ./build.sh                  build every clock into ./build
#   ./build.sh word             build just one (folder name, any case)
#   ./build.sh analog --run     build, then (re)launch it
#   ./build.sh --install        build, copy to ~/Applications, and reopen the ones that
#                               were running (naming apps also opens those)
#   ./build.sh --update         install every app in the table below that isn't in
#                               ~/Applications yet, rebuild the installed ones whose code
#                               changed since they were built, and reopen only the ones
#                               that were running
#   ./build.sh --update --since=REV
#                               the same, taking REV as the commit an installed app was
#                               built from when its Info.plist doesn't say (Widget Bar's
#                               Update from GitHub runs this after a git pull, with REV the
#                               commit before it)
#
# Each app's Info.plist records the commit it was built from as SourceCommit, with -dirty
# on the end if desktop_widget had uncommitted changes. --update rebuilds an installed app
# when anything it's built from differs from that commit: its folder, the folders its
# Sources.txt names, the Shared/*.swift files its builder function compiles, its row in the
# table, TARGET, or that builder function itself (build_clock, or build_saver for a screen
# saver). Changes elsewhere in this script, such as how apps are installed or reopened, or
# to a Shared file only the other kind uses, rebuild nothing.
# An app with no commit to compare against, or a dirty one, is always rebuilt.
#
# WidgetKit widget (parked): Analog/Widget is only built and embedded when an Apple
# Development certificate exists (Xcode → Settings → Accounts → Manage Certificates),
# because the widget system ignores ad-hoc signatures.
set -e
cd "$(dirname "$0")"

TARGET=arm64-apple-macos14.0
IDENTITY=$(security find-identity -v -p codesigning | grep -m1 -o '"Apple Development[^"]*"' | tr -d '"' || true)

# The commit these apps are built from, for --update to tell later which changed.
COMMIT=$(git rev-parse HEAD 2>/dev/null || true)
[[ -n $COMMIT && -n $(git status --porcelain -- . 2>/dev/null) ]] && COMMIT+=-dirty

# folder  executable  bundle id  name
CLOCKS=(
  Analog  ClockWidget  com.mbolding.clockwidget  "Clock Widget"
  Word    WordClock    com.mbolding.wordclock    "Word Clock"
  Soma    SomaPlayer   com.mbolding.somaplayer   "Soma Player"
  Timer   DialTimer    com.mbolding.dialtimer    "Dial Timer"
  Launcher WidgetBar   com.mbolding.widgetbar    "Widget Bar"
  Calendar MonthCalendar com.mbolding.monthcalendar "Month Calendar"
  Servers ServerList    com.mbolding.serverlist   "Server List"
  Dock    DockClock     com.mbolding.dockclock    "Dock Clock"
  Load    DockLoad      com.mbolding.dockload     "Dock Load"
  Maps    MapBrowser    com.mbolding.mapbrowser   "Map Browser"
  Extractor TextExtractor com.mbolding.textextractor "Text Extractor"
  Manicule Manicule     com.mbolding.markdowneditor "Manicule"
  Dicom   DicomViewer   com.mbolding.dicomviewer   "DICOM Viewer"
  Stipple Stipple       com.mbolding.stipple       "Stipple"
  Polyhedra Polyhedra   com.mbolding.polyhedra     "Polyhedra"
  Gopher  GopherBrowser com.mbolding.gopherbrowser "Gopher Browser"
  News    NewsReader    com.mbolding.newsreader    "News Reader"
  Relay   RelayChat     com.mbolding.relaychat     "Relay Chat"
  Post    SDFPost       com.mbolding.sdfpost       "SDF Post"
  Drawer  TextDrawer    com.mbolding.textdrawer    "Text Drawer"
  Offsite Offsite       com.mbolding.offsite       "Offsite"
  Panorama Panorama     com.mbolding.panorama      "Panorama"
  Planner Planner       com.mbolding.planner       "Planner"
  Airwaves Airwaves     com.mbolding.airwaves      "Airwaves"
  Magpie  Magpie        com.mbolding.magpie        "Magpie"
  Rushlight Rushlight   com.mbolding.rushlight     "Rushlight"
  Rails   CatOnTheRails com.mbolding.catontherails "Cat on the Rails"
  Copperhead Copperhead com.mbolding.copperhead   "Copperhead"
  Pocket  PocketChange  com.mbolding.pocketchange  "Pocket Change"
  Tall    TallOrder     com.mbolding.tallorder     "Tall Order"
  Thin    ThinAir       com.mbolding.thinair       "Thin Air"
  Tagline Tagline       com.mbolding.tagline       "Tagline"
  Raster  RasterTime    com.mbolding.rastertime    "Raster Time"
)

# Renamed apps, by folder, with the executable they had before. The bundle id stays as it
# was, which keeps an app's settings and what's chosen to open in it.
typeset -A FORMER=(
  Manicule MarkdownEditor
)

is_saver() { [[ -f $1/Saver.swift ]] }

# Where the app or screen saver in folder $1, called $2, is installed.
installed() {
  if is_saver $1; then print -r -- "$HOME/Library/Screen Savers/$2.saver"; else print -r -- "$HOME/Applications/$2.app"; fi
}

# A screen saver is a plug-in, not an app: a library with a principal class, which macOS
# loads into a process of its own. System Settings shows its thumbnail.png.
build_saver() {
  local dir=$1 exe=$2 id=$3 name=$4
  local saver=build/$exe.saver
  rm -rf $saver
  mkdir -p $saver/Contents/MacOS $saver/Contents/Resources

  swiftc -O -parse-as-library -module-name $exe -target $TARGET -emit-library $dir/*.swift \
      -o $saver/Contents/MacOS/$exe
  [[ -d $dir/Resources ]] && cp -R $dir/Resources/ $saver/Contents/Resources/

  cat > $saver/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundleDisplayName</key><string>$name</string>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleExecutable</key><string>$exe</string>
    <key>CFBundlePackageType</key><string>BNDL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSPrincipalClass</key><string>${exe}View</string>
$([[ -n $COMMIT ]] && echo "    <key>SourceCommit</key><string>$COMMIT</string>")
$([[ -f $dir/InfoPlistExtras.xml ]] && cat $dir/InfoPlistExtras.xml)
</dict>
</plist>
PLIST
  plutil -lint -s $saver/Contents/Info.plist

  swiftc -O -parse-as-library -target $TARGET Shared/SaverHost.swift -o build/SaverHost
  build/SaverHost $saver --thumbnails $saver/Contents/Resources

  codesign --force --sign "${IDENTITY:--}" $saver >/dev/null
  echo "Built $saver"
}

build_clock() {
  local dir=$1 exe=$2 id=$3 name=$4
  local app=build/$exe.app
  local sources=($dir/*.swift)
  # Source folders an app shares with another (Reveal Codes and Pilcrow share Shared/Markup),
  # one to a line in its Sources.txt, rather than compiled into every app.
  if [[ -f $dir/Sources.txt ]]; then
    local extra
    for extra in ${(f)"$(<$dir/Sources.txt)"}; do sources+=($extra/*.swift); done
  fi

  rm -rf $app
  mkdir -p $app/Contents/MacOS $app/Contents/Resources

  swiftc -O -parse-as-library -target $TARGET Shared/DesktopClock.swift Shared/Accent.swift Shared/EdgeDrawer.swift ${sources:#*/Icon.swift} \
      -o $app/Contents/MacOS/$exe

  # App icon: draw the clock's own face, then pack the sizes into an .icns. The shared
  # window code comes along for views that use its pieces, like FloatPin.
  swiftc -O -parse-as-library -target $TARGET Shared/MakeIcon.swift Shared/DesktopClock.swift Shared/Accent.swift Shared/EdgeDrawer.swift \
      ${sources:#*/App.swift} -o build/MakeIcon-$exe
  rm -rf build/$exe.iconset
  build/MakeIcon-$exe build/$exe.iconset
  iconutil -c icns build/$exe.iconset -o $app/Contents/Resources/AppIcon.icns
  # Pictures and other files an app keeps in its own Resources folder.
  [[ -d $dir/Resources ]] && cp -R $dir/Resources/ $app/Contents/Resources/

  cat > $app/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleExecutable</key><string>$exe</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <!-- The checkout it was built from, for Widget Bar's Update from GitHub. -->
    <key>SourceFolder</key><string>${PWD:h}</string>
$([[ -n $COMMIT ]] && echo "    <!-- The commit it was built from, for build.sh --update to tell if it changed. -->
    <key>SourceCommit</key><string>$COMMIT</string>")
$(grep -qs "<key>LSUIElement</key>" $dir/InfoPlistExtras.xml || echo '    <key>LSUIElement</key><true/>')
$(grep -qs "<key>DesktopWidget</key>" $dir/InfoPlistExtras.xml || echo '    <!-- Marks it as one of these widgets, for Widget Bar to find. -->
    <key>DesktopWidget</key><true/>')
$([[ -f $dir/InfoPlistExtras.xml ]] && cat $dir/InfoPlistExtras.xml)
</dict>
</plist>
PLIST
  plutil -lint -s $app/Contents/Info.plist

  if [[ -d $dir/Widget && -n "$IDENTITY" ]]; then
    local ext=$app/Contents/PlugIns/${exe}Extension.appex
    mkdir -p $ext/Contents/MacOS
    swiftc -O -parse-as-library -application-extension -target $TARGET \
        Shared/Accent.swift ${sources:#*/(App|Icon).swift} $dir/Widget/*.swift -o $ext/Contents/MacOS/${exe}Extension

    cat > $ext/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundleDisplayName</key><string>$name</string>
    <key>CFBundleIdentifier</key><string>$id.widget</string>
    <key>CFBundleExecutable</key><string>${exe}Extension</string>
    <key>CFBundlePackageType</key><string>XPC!</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
    <key>DTPlatformName</key><string>macosx</string>
    <key>DTSDKName</key><string>macosx26.4</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSExtension</key>
    <dict>
        <key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string>
    </dict>
</dict>
</plist>
PLIST

    # Sign inside-out; the widget must be sandboxed or macOS won't load it.
    codesign --force --sign "$IDENTITY" --entitlements $dir/Widget/*.entitlements $ext >/dev/null
  fi

  codesign --force --sign "${IDENTITY:--}" $app >/dev/null
  echo "Built $app${IDENTITY:+ (with WidgetKit widget)}"
}

wanted=() action= update= since=
for arg in "$@"; do
  case $arg in
    --run|--install) action=$arg ;;
    --update) action=--install update=1 ;;
    --since=*) since=${arg#--since=} ;;
    *) wanted+=(${(L)arg}) ;;
  esac
done

# The part of this script that decides what an app is built into: TARGET and its builder
# function ($1, build_clock or build_saver). The table and the install steps can change
# without rebuilding anything.
recipe() { sed -n -e '/^TARGET=/p' -e "/^$1() {/,/^}/p" }

# Whether an installed app ($1 folder, $2 bundle id) was built from code that differs from
# what's here now, with $3 the commit it was built from. Compares against the working tree,
# so uncommitted edits count too. Anything it can't tell counts as changed.
changed() {
  local dir=$1 id=$2 base=$3 extra
  [[ -n $base && $base != *-dirty ]] || return 0
  git cat-file -e "$base^{commit}" 2>/dev/null || return 0
  local builder=build_clock
  is_saver $dir && builder=build_saver
  # The Shared files that builder compiles, read from its swiftc lines.
  local paths=($dir ${(u)${(f)"$(recipe $builder < build.sh | grep -o 'Shared/[A-Za-z0-9_]*\.swift')"}})
  if [[ -f $dir/Sources.txt ]]; then
    for extra in ${(f)"$(<$dir/Sources.txt)"}; do paths+=($extra); done
  fi
  if git diff --quiet $base -- $paths 2>/dev/null; then :; else return 0; fi
  local old
  old=$(git show "$base:desktop_widget/build.sh" 2>/dev/null) || return 0
  [[ $(print -r -- $old | recipe $builder) == $(recipe $builder < build.sh) ]] || return 0
  [[ $(print -r -- $old | grep -m1 " $id " || true) == $(grep -m1 " $id " build.sh || true) ]] || return 0
  return 1
}

# What this run does with each app, by folder: "build", "new" for one --update installs
# for the first time, or "current" for an installed one --update leaves alone.
typeset -A plan
total=0
for dir exe id name in $CLOCKS; do
  (( ${#wanted} )) && (( ! ${wanted[(Ie)${(L)dir}]} )) && continue
  if [[ -z $update ]]; then
    plan[$dir]=build
  elif [[ ! -d $(installed $dir $exe) ]]; then
    plan[$dir]=new
  else
    base=$(/usr/libexec/PlistBuddy -c "Print :SourceCommit" "$(installed $dir $exe)/Contents/Info.plist" 2>/dev/null || true)
    if changed $dir $id ${base:-$since}; then plan[$dir]=build; else plan[$dir]=current; fi
  fi
  [[ ${plan[$dir]} == current ]] || (( ++total ))
done

# Widget Bar's Update from GitHub shows each step from the file named in UPDATE_STATUS:
# "building", what's happening, and how many of the apps are done.
step() {
  [[ -n $UPDATE_STATUS ]] || return 0
  { print -rl -- building "$1" "$built/$total" > "$UPDATE_STATUS.tmp" &&
    mv -f "$UPDATE_STATUS.tmp" "$UPDATE_STATUS" } 2>/dev/null || true
}

built=0 known=()
for dir exe id name in $CLOCKS; do
  known+=(${(L)dir})
  [[ -n ${plan[$dir]} ]] || continue
  if [[ ${plan[$dir]} == current ]]; then
    echo "Unchanged app: $name"
    continue
  fi
  new=
  [[ ${plan[$dir]} == new ]] && new=1
  step "Building $name…"
  if is_saver $dir; then
    build_saver $dir $exe $id $name
    case $action in
      --run)
        pkill -f "^build/SaverHost " || true
        build/SaverHost build/$exe.saver &>/dev/null &! ;;
      --install)
        step "Installing $name…"
        saver=$(installed $dir $exe)
        rm -rf "$saver"
        mkdir -p "${saver:h}"
        cp -R build/$exe.saver "$saver"
        # The process macOS runs savers in keeps the copy it loaded; it starts again by itself.
        pkill -f /legacyScreenSaver.appex/ || true
        echo "Installed to $saver"
        echo "Choose it in System Settings, under Screen Saver (on macOS 26, Wallpaper → Screen Saver)."
        if [[ -n $new ]]; then echo "New screen saver: $name"; else echo "Updated app: $name"; fi ;;
    esac
    (( ++built ))
    continue
  fi
  build_clock $dir $exe $id $name

  # Quit any running copy and wait for it to go, or open can race the exit and fail.
  running=
  if [[ -n $action ]]; then
    # -a, because pgrep and pkill otherwise skip their own ancestors: Widget Bar, when its
    # Update from GitHub is what started this, would be replaced on disk but never restarted.
    pgrep -aqx $exe && running=1
    pkill -ax $exe || true
    while pgrep -aqx $exe; do sleep 0.1; done
  fi
  # An app that has been renamed: quit the one with its old name too, and put this in its place.
  old=${FORMER[$dir]}
  if [[ $action == --install && -n $old && -d ~/Applications/$old.app ]]; then
    pgrep -aqx $old && running=1
    pkill -ax $old || true
    while pgrep -aqx $old; do sleep 0.1; done
  fi

  [[ -n $running ]] && step "Reopening $name…" || step "Installing $name…"
  case $action in
    --run)
      open build/$exe.app ;;
    --install)
      rm -rf ~/Applications/$exe.app
      mkdir -p ~/Applications
      cp -R build/$exe.app ~/Applications/
      # Tell Launch Services and the Services menu about it now, for Open With and
      # any Finder service the app declares.
      lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
      $lsregister -f ~/Applications/$exe.app
      # Forget the copy left in build/, which Launch Services may have seen, so links and
      # Open With go to the installed one rather than a stale build.
      $lsregister -u build/$exe.app 2>/dev/null || true
      if [[ -n $old && -d ~/Applications/$old.app ]]; then
        $lsregister -u ~/Applications/$old.app 2>/dev/null || true
        rm -rf ~/Applications/$old.app
      fi
      /System/Library/CoreServices/pbs -update
      # Reopen what was running, and open what was asked for by name; installing them
      # all doesn't launch them all.
      [[ -n $running || ( -z $update && ${#wanted} -gt 0 ) ]] && open ~/Applications/$exe.app
      echo "Installed to ~/Applications/$exe.app"
      if [[ -n $new ]]; then echo "New app: $name"; else echo "Updated app: $name"; fi ;;
  esac
  (( ++built ))
done

if (( ! built )) && [[ -n $update ]]; then
  echo "Every app is installed and none of their code changed, so nothing was rebuilt."
elif (( ! built )); then
  echo "No clock named: ${wanted[*]}. Choose from: ${known[*]}" >&2
  exit 1
fi
