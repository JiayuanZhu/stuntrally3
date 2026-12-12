#!/usr/bin/env bash
# Run after preparing the native engine prefix and staging the real game content.
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd)
sdk=${1:?usage: build-game.sh macosx|iphoneos|iphonesimulator engine-prefix staged-content work-dir}
prefix=$(cd "${2:?missing engine prefix}" && pwd)
content=$(cd "${3:?missing staged content}" && pwd)
mkdir -p "${4:?missing work directory}"
work=$(cd "$4" && pwd)
case "$sdk" in
    macosx) platform=Darwin; deployment=13.0; editor=ON ;;
    iphoneos|iphonesimulator) platform=iOS; deployment=15.0; editor=OFF ;;
    *) echo "Unknown SDK: $sdk" >&2; exit 2 ;;
esac
vcpkg=${VCPKG_ROOT:?set VCPKG_ROOT to the checkout matching the Apple vcpkg.json baseline}
flags=(-G Xcode -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_SYSTEM_NAME="$platform"
       -DCMAKE_OSX_SYSROOT="$sdk" -DCMAKE_OSX_DEPLOYMENT_TARGET="$deployment"
       -DCMAKE_TOOLCHAIN_FILE="$vcpkg/scripts/buildsystems/vcpkg.cmake"
       -DVCPKG_MANIFEST_DIR="$repo/tools/apple/vcpkg" -DVCPKG_TARGET_TRIPLET="arm64-sr-$sdk"
       -DVCPKG_OVERLAY_TRIPLETS="$repo/tools/apple/vcpkg/triplets"
       -DVCPKG_INSTALLED_DIR="$work/packages"
       -DSR_APPLE_ENGINE_PREFIX="$prefix" -DSR_APPLE_CONTENT_DIR="$content"
       -DBUILD_EDITOR="$editor" -DBUILD_GAME_SERVER=OFF -DBUILD_TRANSL_TOOL=OFF)
if [[ -n "${SR_APPLE_BUNDLE_PREFIX:-}" ]]; then
    flags+=("-DSR_APPLE_BUNDLE_PREFIX=$SR_APPLE_BUNDLE_PREFIX")
fi
cmake -S "$repo" -B "$work/$sdk" "${flags[@]}"
# Installing on a phone uses the same generated Xcode project with the user's signing team.
args=()
if [[ "$sdk" == iphonesimulator ]]; then args+=(-sdk iphonesimulator -destination "generic/platform=iOS Simulator"); fi
if [[ -n "${SR_DEVELOPMENT_TEAM:-}" ]]; then args+=("DEVELOPMENT_TEAM=$SR_DEVELOPMENT_TEAM" -allowProvisioningUpdates)
elif [[ "$sdk" == iphoneos ]]; then args+=(CODE_SIGNING_ALLOWED=NO); fi
targets=(StuntRally3)
case "${5:-}" in
    --game-only) ;;
    "") if [[ "$editor" == ON ]]; then targets+=(SR-Editor3); fi ;;
    *) echo "Unknown option: $5" >&2; exit 2 ;;
esac
cmake --build "$work/$sdk" --config Release --target "${targets[@]}" -- ${args[@]+"${args[@]}"}
