#!/usr/bin/env bash
# Compile the GUI and link Stunt Rally's static plugin loader against the installed SDK.
set -euo pipefail
script_dir=$(cd "$(dirname "$0")" && pwd)
sdk=${1:?usage: build-mygui.sh macosx|iphoneos installed-engine work-directory}
prefix=$(cd "${2:?missing engine prefix}" && pwd)
mkdir -p "${3:?missing work directory}"
work=$(cd "$3" && pwd)
case "$sdk" in
    macosx) system=Darwin; deployment=13.0; platform=MACOS ;;
    iphoneos) system=iOS; deployment=15.0; platform=IOS ;;
    *) echo "Unknown SDK: $sdk" >&2; exit 2 ;;
esac
revision=a1490ffe01d503c31a00d8277007ffcb27a4258e
source_dir="$work/mygui-next"
if [[ ! -d "$source_dir/.git" ]]; then git init -q "$source_dir"; fi
if ! git -C "$source_dir" cat-file -e "$revision^{commit}" 2>/dev/null; then
    git -C "$source_dir" fetch --depth 1 https://github.com/cryham/mygui-next.git "$revision"
fi
git -C "$source_dir" checkout --detach "$revision"
flags=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME="$system"
       -DCMAKE_OSX_DEPLOYMENT_TARGET="$deployment" -DCMAKE_OSX_ARCHITECTURES=arm64
       -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$sdk" --show-sdk-path)")
cmake -S "$script_dir/mygui" -B "$work/$sdk/mygui" "${flags[@]}" \
    -DMYGUI_SOURCE="$source_dir" -DOGRE_PREFIX="$prefix" -DCMAKE_INSTALL_PREFIX="$prefix"
cmake --build "$work/$sdk/mygui" --target install
cmake -S "$script_dir/engine-check" -B "$work/$sdk/check" "${flags[@]}" -DSR_APPLE_ENGINE_PREFIX="$prefix"
cmake --build "$work/$sdk/check"
exe="$work/$sdk/check/check-engine"
xcrun lipo -verify_arch arm64 "$exe"
xcrun vtool -show-build "$exe" | tee "$work/$sdk/check/platform.txt"
grep -Eq "platform $platform$" "$work/$sdk/check/platform.txt"
if [[ "$sdk" == macosx ]]; then (cd "$work/$sdk/check" && ./check-engine); fi
