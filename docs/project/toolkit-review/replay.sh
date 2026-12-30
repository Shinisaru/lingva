#!/bin/bash
# From the package root, pass the directory that holds LingvaKit.swiftmodule and libLingvaKit.a.
set -euo pipefail
product="${1:?Supply the Swift build product directory}"
src="$PWD/docs/project/toolkit-review"
guide="$PWD/docs/lingvakit"
mkdir -p .build
work=$(mktemp -d "$PWD/.build/toolkit-review.XXXXXXXX")
export TMPDIR="$work/tmp" CLANG_MODULE_CACHE_PATH="$work/clang" XDG_CACHE_HOME="$work/cache"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" "$XDG_CACHE_HOME" "$work"/{saved,original,coverage}
echo "Writing review evidence in $work"
for file in "$guide/examples/IntegratedSavedUsage.swift" "$src"/{Collection,Holdout,Acceptance,Bundles,Coordinates}.swift; do
    name=$(basename "$file" .swift)
    swiftc -swift-version 6 -parse-as-library -O -I "$product" -L "$product" -lLingvaKit \
        "$file" -o "$work/$name"
done
(
    cd "$work/saved"
    ../IntegratedSavedUsage "$PWD/usage.json"
    ../Collection
    cmp english-varieties.json "$guide/samples/english-varieties.json"
)
(cd "$work" && ./Bundles 15 | tee bundles.log)
"$work/Coordinates" "$work" --require-rejection | tee "$work/coordinates.log"
# Preserve the original probe's fixed GAP line in the historical log only.
(cd "$work/original" && ../Holdout > ../holdout.log)
cmp "$work/original/whole-AB.json" "$guide/samples/basque-readings.json"
(cd "$work/coverage" && ../Acceptance "$work/original" | tee ../coverage.log)
echo "PASS Both published samples matched byte for byte."
