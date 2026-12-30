#!/bin/bash
# From the package root, pass the directory that holds LingvaKit.swiftmodule and libLingvaKit.a.
set -euo pipefail
product="${1:?Supply the Swift build product directory}"
src="$PWD/docs/project/toolkit-review"
mkdir -p .build
work=$(mktemp -d "$PWD/.build/toolkit-review.XXXXXXXX")
export TMPDIR="$work/tmp" CLANG_MODULE_CACHE_PATH="$work/clang" XDG_CACHE_HOME="$work/cache"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$XDG_CACHE_HOME"
echo "Writing review evidence in $work"
for name in Holdout Bundles Coordinates; do
    swiftc -swift-version 6 -parse-as-library -O -I "$product" -L "$product" -lLingvaKit \
        "$src/$name.swift" -o "$work/$name"
done
(cd "$work" && ./Holdout | tee holdout.log && ./Bundles 15 | tee bundles.log)
"$work/Coordinates" "$work" --require-rejection | tee "$work/coordinates.log"
