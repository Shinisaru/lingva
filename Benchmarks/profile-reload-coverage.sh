#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
root="$PWD/.build/i02-reload-profile"
fixtures="$root/measurements"
out="$root/coverage"
mkdir -p "$out"/{tmp,clang,modules,cache,config,security}
export TMPDIR="$out/tmp"
export CLANG_MODULE_CACHE_PATH="$out/clang"
export SWIFTPM_MODULECACHE_OVERRIDE="$out/modules"
swift build -c release --disable-sandbox --jobs 6 --scratch-path "$out/build" --cache-path "$out/cache" \
    --config-path "$out/config" --security-path "$out/security" \
    -Xswiftc -profile-generate -Xswiftc -profile-coverage-mapping
products="$out/build/out/Products/Release"
swiftc -swift-version 6 -O -g -profile-generate -parse-as-library -module-cache-path "$out/modules" \
    -I "$products" -L "$products" -lLingvaKit Benchmarks/ReloadProfile.swift Benchmarks/MemoryFixture.swift \
    -o "$out/ReloadCoverage"
profdata="$(xcrun --find llvm-profdata)"
cov="$(xcrun --find llvm-cov)"
validation="$PWD/LingvaKit/Models/Grammar/WordStructure+Validation.swift"
features="$PWD/LingvaKit/Models/Grammar/WordStructure+FeatureChecks.swift"
for workload in 128-2048 2048-2048
do
    LLVM_PROFILE_FILE="$out/$workload.profraw" "$out/ReloadCoverage" load "$fixtures/v33-$workload.json" \
        > "$out/$workload.instrumented.tsv"
    "$profdata" merge -sparse "$out/$workload.profraw" -o "$out/$workload.profdata"
    "$cov" export "$out/ReloadCoverage" -instr-profile "$out/$workload.profdata" --sources "$validation" "$features" \
        > "$out/$workload.coverage.json"
done
