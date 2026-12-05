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
compile_app() {
    swiftc -module-cache-path "$cache" -O "$@" Artwork/Slide.swift Diagnostics.swift Images.swift PhotoView.swift main.swift
}
case ${1:-} in
    --universal)
        for arch in arm64 x86_64; do
            compile_app -target "$arch-apple-macosx13.0" -o "$scratch/Piccolo-$arch"
        done
        lipo -create "$scratch/Piccolo-arm64" "$scratch/Piccolo-x86_64" -output "$contents/MacOS/Piccolo"
        ;;
    "") compile_app -o "$contents/MacOS/Piccolo" ;;
    *) echo "Usage: $0 [--universal]" >&2; exit 2 ;;
esac
cp Info.plist "$contents/Info.plist"
codesign --force --sign - Piccolo.app
# Let Finder notice changes to resources inside an existing bundle.
touch Piccolo.app
