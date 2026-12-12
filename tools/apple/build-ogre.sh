#!/usr/bin/env bash
# Run on a Mac with Xcode, CMake 3.31 and Ninja on PATH.
set -euo pipefail
script_dir=$(cd "$(dirname "$0")" && pwd)
sdk=${1:?usage: build-ogre.sh macosx|iphoneos|iphonesimulator work-directory}
work=${2:?missing work directory}
case "$sdk" in
    macosx) ios=OFF; deployment=13.0; system=Darwin ;;
    iphoneos|iphonesimulator) ios=ON; deployment=15.0; system=iOS ;;
    *) echo "Unsupported SDK: $sdk" >&2; exit 2 ;;
esac
mkdir -p "$work"
work=$(cd "$work" && pwd)
prefix="$work/$sdk/install"
mkdir -p "$prefix/include"
fetch_source() {
    local name=$1 repo=$2 revision=$3
    local dest="$work/src/$name"
    if [[ ! -d "$dest/.git" ]]; then git init -q "$dest"; fi
    if ! git -C "$dest" cat-file -e "$revision^{commit}" 2>/dev/null; then
        git -C "$dest" fetch --depth 1 "https://github.com/$repo.git" "$revision"
    fi
    git -C "$dest" checkout -q --detach "$revision"
}
fetch_source ogre OGRECave/ogre-next 4c97d03a2c2b94281013d5ba6124dbd7ec375ebd
fetch_source ogre-deps OGRECave/ogre-next-deps 20dd36410a81a2b05214cf37f99e58e00810a291
fetch_source freetype freetype/freetype 42608f77f20749dd6ddc9e0536788eaad70ea4b5
fetch_source rapidjson Tencent/rapidjson f9d53419e912910fd8fa57d5705fa41425428c35
for patch in "$script_dir"/patches/ogre-*.patch; do
    if ! git -C "$work/src/ogre" apply --reverse --check "$patch" 2>/dev/null; then
        git -C "$work/src/ogre" apply "$patch"
    fi
done
common=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_PROCESSOR=arm64 -DCMAKE_OSX_ARCHITECTURES=arm64
        -DCMAKE_SYSTEM_NAME="$system" -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$sdk" --show-sdk-path)"
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$deployment" -DCMAKE_INSTALL_PREFIX="$prefix")
if command -v ccache >/dev/null; then
    common+=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi
cp -R "$work/src/rapidjson/include/rapidjson" "$prefix/include/"
cmake -S "$work/src/freetype" -B "$work/$sdk/freetype" "${common[@]}" \
    -DBUILD_SHARED_LIBS=OFF -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_BROTLI=ON \
    -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_PNG=ON -DFT_DISABLE_ZLIB=ON
cmake --build "$work/$sdk/freetype" --target install

cmake -S "$script_dir/freeimage" -B "$work/$sdk/freeimage" "${common[@]}" \
    -DOGRE_DEPS_SOURCE="$work/src/ogre-deps"
cmake --build "$work/$sdk/freeimage" --target install

build="$work/$sdk/ogre"
cmake -S "$work/src/ogre" -B "$build" "${common[@]}" \
    -DOGRE_BUILD_PLATFORM_APPLE_IOS="$ios" -DOGRE_STATIC=ON -DOGRE_USE_NEW_PROJECT_NAME=OFF \
    -DOGRE_BUILD_LIBS_AS_FRAMEWORKS=OFF -DOGRE_BUILD_RENDERSYSTEM_METAL=ON \
    -DOGRE_BUILD_RENDERSYSTEM_GL3PLUS=OFF -DOGRE_BUILD_RENDERSYSTEM_VULKAN=OFF \
    -DOGRE_BUILD_TOOLS=OFF -DOGRE_BUILD_SAMPLES2=OFF -DOGRE_BUILD_TESTS=OFF \
    -DOGRE_CONFIG_THREAD_PROVIDER=0 -DOGRE_CONFIG_THREADS=0 \
    -DOGRE_DEPENDENCIES_DIR="$prefix" -DCMAKE_FIND_ROOT_PATH="$prefix" -DOGRE_CONFIG_ENABLE_JSON=ON \
    -DFREETYPE_INCLUDE_DIR="$prefix/include/freetype2" \
    -DFREETYPE_FT2BUILD_INCLUDE_DIR="$prefix/include/freetype2" \
    -DFREETYPE_LIBRARY_REL="$prefix/lib/libfreetype.a" \
    -DOGRE_CONFIG_ENABLE_STBI=OFF -DOGRE_CONFIG_ENABLE_FREEIMAGE=ON -DOGRE_CONFIG_ENABLE_ZIP=OFF \
    -DOGRE_BUILD_COMPONENT_PLANAR_REFLECTIONS=ON -DOGRE_BUILD_COMPONENT_OVERLAY=ON \
    -DOGRE_BUILD_COMPONENT_HLMS_PBS=ON -DOGRE_BUILD_COMPONENT_HLMS_UNLIT=ON
# Materials require JSON even when Ogre would otherwise treat it as optional.
grep -Eq '^#define OGRE_NO_JSON +0' "$build/include/OgreBuildSettings.h"
grep -Eq '^#define OGRE_NO_FREEIMAGE +0' "$build/include/OgreBuildSettings.h"
cmake --build "$build" --target install
