#!/bin/zsh
# Builds the floating desktop clocks with the Swift command-line tools; no Xcode needed.
# Each clock is a folder holding App.swift (the @main entry), Icon.swift (its app icon)
# and its face; Shared/ has the window, menu, accent colour and icon code they all use, and
# a folder's Sources.txt can name more source folders it shares with another app.
#   ./build.sh                  build every clock into ./build
#   ./build.sh word             build just one (folder name, any case)
#   ./build.sh analog --run     build, then (re)launch it
#   ./build.sh --install        build, copy to ~/Applications, and reopen the ones that
#                               were running (naming apps also opens those)
#   ./build.sh --update         rebuild only the apps already in ~/Applications, and
#                               reopen only the ones that were running
#   ./build.sh --update --since=REV
#                               the same, and also install the apps added to the table
#                               below since commit REV (Widget Bar's Update from GitHub
#                               runs this after a git pull, with REV the commit before it)
#
# WidgetKit widget (parked): Analog/Widget is only built and embedded when an Apple
# Development certificate exists (Xcode → Settings → Accounts → Manage Certificates),
# because the widget system ignores ad-hoc signatures.
set -e
cd "$(dirname "$0")"

TARGET=arm64-apple-macos14.0
IDENTITY=$(security find-identity -v -p codesigning | grep -m1 -o '"Apple Development[^"]*"' | tr -d '"' || true)

# folder  executable  bundle id  name
CLOCKS=(
  Analog  ClockWidget  com.mbolding.clockwidget  "Clock Widget"
  Word    WordClock    com.mbolding.wordclock    "Word Clock"
  Command CommandBar   com.mbolding.commandbar   "Command Bar"
  Soma    SomaPlayer   com.mbolding.somaplayer   "Soma Player"
  Timer   DialTimer    com.mbolding.dialtimer    "Dial Timer"
  Launcher WidgetBar   com.mbolding.widgetbar    "Widget Bar"
  Calendar MonthCalendar com.mbolding.monthcalendar "Month Calendar"
  Scratch ScratchPad    com.mbolding.scratchpad   "Scratch Pad"
  Servers ServerList    com.mbolding.serverlist   "Server List"
  Dock    DockClock     com.mbolding.dockclock    "Dock Clock"
  Load    DockLoad      com.mbolding.dockload     "Dock Load"
  Maps    MapBrowser    com.mbolding.mapbrowser   "Map Browser"
  Extractor TextExtractor com.mbolding.textextractor "Text Extractor"
  Markdown MarkdownEditor com.mbolding.markdowneditor "Markdown Editor"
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
  Codes   RevealCodes   com.mbolding.revealcodes   "Reveal Codes"
  Pilcrow Pilcrow       com.mbolding.pilcrow       "Pilcrow"
  Planner Planner       com.mbolding.planner       "Planner"
)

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

# This table as it was at --since, to tell the apps added after it. If that commit can't be
# read, no app counts as new, rather than every one.
old_table=
if [[ -n $since ]]; then
  old_table=$(git show "$since:desktop_widget/build.sh" 2>/dev/null) ||
    echo "Couldn't read build.sh at $since, so no new apps are installed." >&2
fi
is_new() { [[ -n $old_table && $old_table != *" $1 "* ]] }

# Whether this run builds an app ($1 folder, $2 executable, $3 bundle id); sets new for
# one --update installs for the first time.
selected() {
  new=
  (( ${#wanted} )) && (( ! ${wanted[(Ie)${(L)1}]} )) && return 1
  if [[ -n $update && ! -d ~/Applications/$2.app ]]; then
    is_new $3 || return 1
    new=1
  fi
  return 0
}

# Widget Bar's Update from GitHub shows each step from the file named in UPDATE_STATUS:
# "building", what's happening, and how many of the apps are done.
total=0
for dir exe id name in $CLOCKS; do
  if selected $dir $exe $id; then (( ++total )); fi
done
step() {
  [[ -n $UPDATE_STATUS ]] || return 0
  { print -rl -- building "$1" "$built/$total" > "$UPDATE_STATUS.tmp" &&
    mv -f "$UPDATE_STATUS.tmp" "$UPDATE_STATUS" } 2>/dev/null || true
}

built=0 known=()
for dir exe id name in $CLOCKS; do
  known+=(${(L)dir})
  selected $dir $exe $id || continue
  step "Building $name…"
  build_clock $dir $exe $id $name

  # Quit any running copy and wait for it to go, or open can race the exit and fail.
  running=
  if [[ -n $action ]]; then
    pgrep -qx $exe && running=1
    pkill -x $exe || true
    while pgrep -qx $exe; do sleep 0.1; done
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
  echo "None of the apps are installed in ~/Applications, so there's nothing to update."
elif (( ! built )); then
  echo "No clock named: ${wanted[*]}. Choose from: ${known[*]}" >&2
  exit 1
fi
