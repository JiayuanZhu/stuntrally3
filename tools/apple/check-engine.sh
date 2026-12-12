#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd "$(dirname "$0")" && pwd)
sdk=${1:?usage: check-engine.sh macosx|iphoneos|iphonesimulator engine-prefix work-directory}
prefix=$(cd "${2:?missing engine prefix}" && pwd)
mkdir -p "${3:?missing work directory}"
work=$(cd "$3" && pwd)
case "$sdk" in
    macosx) system=Darwin; deployment=13.0; platform=MACOS ;;
    iphoneos) system=iOS; deployment=15.0; platform=IOS ;;
    iphonesimulator) system=iOS; deployment=15.0; platform=IOSSIMULATOR ;;
    *) echo "Unsupported SDK: $sdk" >&2; exit 2 ;;
esac
flags=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME="$system"
       -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET="$deployment"
       -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$sdk" --show-sdk-path)")
cmake -S "$script_dir/engine-check" -B "$work/$sdk/check" "${flags[@]}" -DSR_APPLE_ENGINE_PREFIX="$prefix"
cmake --build "$work/$sdk/check"
exe="$work/$sdk/check/check-engine"
xcrun lipo "$exe" -verify_arch arm64
xcrun vtool -show-build "$exe" | tee "$work/$sdk/check/platform.txt"
grep -Eq "platform $platform$" "$work/$sdk/check/platform.txt"
if [[ "$sdk" == macosx ]]; then (cd "$work/$sdk/check" && ./check-engine); fi
