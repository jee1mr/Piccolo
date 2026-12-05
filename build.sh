#!/bin/sh
set -eu
cd "$(dirname "$0")"
contents=Piccolo.app/Contents
mkdir -p "$contents/MacOS" "$contents/Resources"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cache="${TMPDIR:-/tmp}/PiccoloModuleCache"
swiftc -module-cache-path "$cache" Artwork/Slide.swift Artwork/main.swift -o "$scratch/draw"
"$scratch/draw" "$contents/Resources/AppIcon.icns"
swiftc -module-cache-path "${TMPDIR:-/tmp}/PiccoloModuleCache" -O Artwork/Slide.swift Images.swift PhotoView.swift main.swift -o "$contents/MacOS/Piccolo"
cp Info.plist "$contents/Info.plist"
codesign --force --sign - Piccolo.app
# Let Finder notice changes to resources inside an existing bundle.
touch Piccolo.app
