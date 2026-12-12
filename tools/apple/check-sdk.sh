#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
app="$scratch/Probe.app/Contents"
res="$app/Resources"
mkdir -p "$app/MacOS" "$res/config" "$res/data/sounds" "$res/data/carsim/normal/cars" "$scratch/home"
cp "$root/config/game-default.cfg" "$res/config/"
cp "$root/data/carsim/normal/cars/HI.car" "$res/data/carsim/normal/cars/"
sources=(-std=c++17 -I"$root/src/vdrift" "$root/src/vdrift/paths.cpp"
         "$root/src/vdrift/paths_apple.mm" "$root/tools/apple/check-paths.cpp" -framework Foundation)
xcrun --sdk macosx clang++ -isysroot "$(xcrun --sdk macosx --show-sdk-path)" -fobjc-arc \
    "${sources[@]}" -framework AppKit -o "$app/MacOS/Probe"
cd "$scratch"
env -u STUNTRALLY3_DATA_ROOT HOME="$scratch/home" "$app/MacOS/Probe" "$res" "$scratch/home"
test "$(cat "$scratch/home/Library/Application Support/stuntrally3/records/probe.txt")" = HI
xcrun --sdk iphoneos clang++ -target arm64-apple-ios15.0 -isysroot "$(xcrun --sdk iphoneos --show-sdk-path)" \
    -fobjc-arc "${sources[@]}" "$root/src/OgreCommon/System/iOS/DrivingControls.mm" \
    -framework UIKit -framework QuartzCore -framework CoreGraphics -o "$scratch/ios-probe"
xcrun vtool -show-build "$scratch/ios-probe" | tee "$scratch/platform.txt"
grep -Eq 'platform (IOS|2)$' "$scratch/platform.txt"
xcrun ibtool --compile "$scratch/Main.storyboardc" --minimum-deployment-target 15.0 \
    --target-device iphone --sdk "$(xcrun --sdk iphoneos --show-sdk-path)" \
    "$root/src/OgreCommon/System/iOS/Resources/Main.storyboard"
test -f "$scratch/Main.storyboardc/Info.plist"
