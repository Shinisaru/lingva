#!/bin/zsh
set -eu
set -o pipefail

cd "${0:A:h}/.."
root="$PWD/.build/i02-memory"
package="$root/release"
client="$root/client"
trials="${1:-5}"
repeats="${2:-8}"
cases="${3:-128:16:1,1024:16:1,128:512:1,128:512:4}"
if [[ "$trials" != <1-> || "$repeats" != <1-> ]]; then
    print -u2 "Both trial and repeat counts must be positive integers."
    exit 2
fi
mkdir -p "$package"/{tmp,clang,modules,cache} "$client"/{tmp,clang,modules}
export TMPDIR="$package/tmp"
export CLANG_MODULE_CACHE_PATH="$package/clang"
export SWIFTPM_MODULECACHE_OVERRIDE="$package/modules"

swift build -c release --disable-sandbox --jobs 6 --scratch-path "$package/build" --cache-path "$package/cache" \
    --config-path "$package/config" --security-path "$package/security" >&2
products="$package/build/out/Products/Release"
export TMPDIR="$client/tmp"
export CLANG_MODULE_CACHE_PATH="$client/clang"
swiftc -swift-version 6 -O -parse-as-library -module-cache-path "$client/modules" \
    -I "$products" -L "$products" -lLingvaKit Benchmarks/MemoryPerformance.swift Benchmarks/MemoryFixture.swift \
    -o "$client/MemoryPerformance"
zsh Benchmarks/sample-memory.sh "$client/MemoryPerformance" "$root" "$trials" "$repeats" "$cases"
