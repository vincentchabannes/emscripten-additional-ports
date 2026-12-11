#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ! ${3:-0} =~ ^[01]$ ]]; then
    echo "Usage: $0 INSTALL_DIR WORK_DIR [MEMORY64=0|1]" >&2
    exit 2
fi

ASSIMP_VERSION=6.0.6
MEMORY64_VALUE=${3:-0}
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
mkdir -p "$1" "$2"
INSTALL_DIR=$(cd "$1" && pwd -P)
WORK_DIR=$(cd "$2" && pwd -P)

# Z_PREFIX leaves z_errmsg unchanged in this zlib release.
WASM_FLAGS="-pthread -sSUPPORT_LONGJMP=wasm -DZ_PREFIX -Dz_errmsg=assimp_z_errmsg"
if [[ $MEMORY64_VALUE == 1 ]]; then
    WASM_FLAGS+=" -sMEMORY64=1"
fi

cd "$WORK_DIR"
ASSIMP_SOURCE="assimp-${ASSIMP_VERSION}"
ASSIMP_ARCHIVE="${ASSIMP_SOURCE}.tar.gz"
if [[ ! -f $ASSIMP_ARCHIVE ]]; then
    curl --fail --location --retry 3 --output "$ASSIMP_ARCHIVE.part" \
        "https://codeload.github.com/assimp/assimp/tar.gz/refs/tags/v${ASSIMP_VERSION}"
    mv "$ASSIMP_ARCHIVE.part" "$ASSIMP_ARCHIVE"
fi
if [[ ! -d $ASSIMP_SOURCE ]]; then
    cmake -E tar xf "$ASSIMP_ARCHIVE"
fi

ASSIMP_BUILD="build-assimp-${ASSIMP_VERSION}-memory64-${MEMORY64_VALUE}"
emcmake cmake -G Ninja -S "$ASSIMP_SOURCE" -B "$ASSIMP_BUILD" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_C_FLAGS="$WASM_FLAGS" -DCMAKE_CXX_FLAGS="$WASM_FLAGS -fwasm-exceptions" \
    -DCMAKE_PROJECT_Assimp_INCLUDE="$SCRIPT_DIR/assimpCMake.cmake" \
    -DBUILD_SHARED_LIBS=OFF -DASSIMP_INSTALL=ON \
    -DASSIMP_BUILD_ZLIB=ON -DASSIMP_NO_EXPORT=ON \
    -DASSIMP_BUILD_TESTS=OFF -DASSIMP_BUILD_ASSIMP_TOOLS=OFF \
    -DASSIMP_WARNINGS_AS_ERRORS=OFF
cmake --build "$ASSIMP_BUILD"
cmake --install "$ASSIMP_BUILD"

# Retire the earlier archive only when its symbols identify it as ours.
LEGACY_ZLIB="$INSTALL_DIR/lib/libzlibstatic.a"
if [[ -f $LEGACY_ZLIB ]] &&
    "$(em-config LLVM_ROOT)/llvm-nm" --defined-only --extern-only "$LEGACY_ZLIB" |
        awk '$NF == "assimp_z_errmsg" { found = 1 } END { exit !found }'; then
    backup_dir=$(mktemp -d "$INSTALL_DIR/lib/assimp-legacy.XXXXXX")
    mv "$LEGACY_ZLIB" "$backup_dir/"
    printf 'Moved the old Assimp zlib archive to %s\n' "$backup_dir"
fi
