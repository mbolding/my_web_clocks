#!/bin/bash
# Copies painted art from a folder (default ~/Downloads) into Resources/Art, shrunk to the size
# the game draws it at. Only files named as ART.md lists them are taken: city-*, dish-*, glass-*.
set -euo pipefail
src=${1:-$HOME/Downloads}
dest=$(cd "$(dirname "$0")" && pwd)/Resources/Art
mkdir -p "$dest"
shopt -s nullglob
n=0
for f in "$src"/city-*.png "$src"/dish-*.png "$src"/glass-*.png; do
    name=$(basename "$f")
    case $name in city-*) w=1800 ;; dish-*) w=640 ;; glass-*) w=360 ;; esac
    # Scenes have no transparency, so they go in as JPEG, a tenth of the size.
    out=$dest/$name; fmt=(-s format png)
    [[ $name == city-* ]] && out=$dest/${name%.png}.jpg && fmt=(-s format jpeg -s formatOptions 82)
    if [[ ! -f $out || $f -nt $out ]]; then
        sips "${fmt[@]}" --resampleWidth $w "$f" --out "$out" >/dev/null
        # Dishes and glasses should come with a transparent background; cut out paper white if not.
        [[ $name != city-* ]] && swift "$(dirname "$0")/tools/cutout.swift" "$out" >/dev/null
        echo "  $(basename "$out")"; n=$((n + 1))
    fi
done
echo "$n new or changed"
