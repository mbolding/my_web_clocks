#!/bin/bash
# Copies painted art from a folder (default ~/Downloads) into Resources/Art, shrunk to the size
# the game draws it at. Only files named as ART.md lists them are taken: city-*, dish-*, glass-*,
# vehicle-*, view-*, map-world.
set -euo pipefail
src=${1:-$HOME/Downloads}
dest=$(cd "$(dirname "$0")" && pwd)/Resources/Art
mkdir -p "$dest"
shopt -s nullglob
n=0
for f in "$src"/city-*.png "$src"/dish-*.png "$src"/glass-*.png "$src"/vehicle-*.png "$src"/view-*.png "$src"/map-world*.png; do
    name=$(basename "$f")
    [[ $name == *-sheet-* ]] && continue
    case $name in map-*) w=2000 ;; city-*) w=1800 ;; dish-*) w=640 ;; glass-*) w=360 ;; vehicle-*) w=400 ;; view-*) w=1200 ;; esac
    # Scenes have no transparency, so they go in as JPEG, a tenth of the size.
    out=$dest/$name; fmt=(-s format png)
    [[ $name == city-* || $name == map-* || $name == view-* ]] && out=$dest/${name%.png}.jpg && fmt=(-s format jpeg -s formatOptions 82)
    if [[ ! -f $out || $f -nt $out ]]; then
        in=$f
        if [[ $name == view-* ]]; then
            # The paint fades to paper at the sides, which shows as a pale line where the mirrored copies meet.
            in=$(mktemp -d)/$name
            W=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ { print $2 }'); H=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ { print $2 }')
            sips -c $H $((W * 92 / 100)) "$f" --out "$in" >/dev/null
        fi
        sips "${fmt[@]}" --resampleWidth $w "$in" --out "$out" >/dev/null
        # Dishes and glasses should come with a transparent background; cut out paper white if not.
        [[ $name == dish-* || $name == glass-* || $name == vehicle-* ]] && swift "$(dirname "$0")/tools/cutout.swift" "$out" >/dev/null
        echo "  $(basename "$out")"; n=$((n + 1))
    fi
done
# Sheets: four dishes or glasses to a picture, in a 2 by 2 grid, named in sheet-manifest.md
# (a "## dish-sheet-01.png" heading, then top left, top right, bottom left, bottom right;
# a last sheet may name fewer, filled in that order).
manifest=$src/sheet-manifest.md
cities=(london paris rome istanbul marrakech cairo mumbai bangkok tokyo kyoto sydney newyork mexicocity lima delhi seoul atlanta bordeaux mendoza)
for f in "$src"/dish-sheet-*.png "$src"/glass-sheet-*.png "$src"/sticker-sheet-*.png "$src"/cat-sheet-*.png; do
    [[ -f $manifest ]] || break
    sheet=$(basename "$f")
    names=($(awk -v s="## $sheet" '$0 ~ /^## / { on = (index($0, s) == 1); next } on { if (match($0, /`[^`]+`/)) print substr($0, RSTART + 1, RLENGTH - 2) }' "$manifest"))
    # Stickers and cats come in city order, so a sheet the manifest doesn't list yet still has its names.
    if (( ${#names[@]} == 0 )) && [[ $sheet =~ ^(sticker|cat)-sheet-0*([0-9]+)\.png$ ]]; then
        kind=${BASH_REMATCH[1]}; first=$(( (BASH_REMATCH[2] - 1) * 4 ))
        names=(); for c in "${cities[@]:$first:4}"; do names+=("$kind-$c.png"); done
    fi
    (( ${#names[@]} >= 1 && ${#names[@]} <= 4 )) || { echo "  $sheet: the manifest names ${#names[@]} pictures, not 1 to 4; skipped"; continue; }
    [[ -f $dest/${names[0]} && ! $f -nt $dest/${names[0]} ]] && continue
    W=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ { print $2 }'); H=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ { print $2 }')
    # (sips takes an offset of 0 0 as none and crops from the middle, so the offsets start at 1.)
    w2=$((W / 2 - 1)); h2=$((H / 2 - 1))
    case $sheet in dish-*) w=640 ;; glass-*) w=360 ;; *) w=400 ;; esac
    for (( k = 0; k < ${#names[@]}; k++ )); do
        out=$dest/${names[$k]}
        sips -s format png -c $h2 $w2 --cropOffset $(( (k / 2) * h2 + 1 )) $(( (k % 2) * w2 + 1 )) "$f" --out "$out" >/dev/null
        sips --resampleWidth $w "$out" --out "$out" >/dev/null
        swift "$(dirname "$0")/tools/cutout.swift" "$out" $([[ $sheet == sticker-* ]] && echo 12) >/dev/null
        echo "  ${names[$k]} (from $sheet)"; n=$((n + 1))
    done
done
echo "$n new or changed"
