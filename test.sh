#!/bin/sh
set -eu
cd "$(dirname "$0")"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
swiftc -module-cache-path "${TMPDIR:-/tmp}/PiccoloModuleCache" Diagnostics.swift Images.swift PhotoView.swift Tests/main.swift -o "$scratch/tests"
"$scratch/tests"
