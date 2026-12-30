#!/bin/zsh
set -eu

cd "${0:A:h}/.."
root="$PWD/.build/i02-performance"
package="$root/release"
client="$root/client"
sizes="${1:-128,1024,4096}"
samples="${2:-9}"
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
    -I "$products" -L "$products" -lLingvaKit Benchmarks/Performance.swift Benchmarks/PerformanceFixture.swift \
    -o "$client/Performance"
"$client/Performance" "$root" "$sizes" "$samples"
