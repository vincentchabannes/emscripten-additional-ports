#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ! ${3:-0} =~ ^[01]$ ]]; then
    echo "Usage: $0 INSTALL_DIR WORK_DIR [MEMORY64=0|1]" >&2
    exit 2
fi

PROJ_VERSION=9.6.2
SQLITE_VERSION=3530400
MEMORY64_VALUE=${3:-0}
mkdir -p "$1" "$2"
INSTALL_DIR=$(cd "$1" && pwd -P)
WORK_DIR=$(cd "$2" && pwd -P)

if ! SQLITE3_EXECUTABLE=$(command -v sqlite3); then
    echo "Install the native sqlite3 command to generate proj.db." >&2
    exit 1
fi

WASM_FLAGS=(-pthread -sSUPPORT_LONGJMP=wasm)
if [[ $MEMORY64_VALUE == 1 ]]; then
    WASM_FLAGS+=(-sMEMORY64=1)
fi

cd "$WORK_DIR"
for archive in "sqlite-amalgamation-${SQLITE_VERSION}.zip" "proj-${PROJ_VERSION}.tar.gz"; do
    if [[ ! -f $archive ]]; then
        case "$archive" in
            sqlite-*) url="https://www.sqlite.org/2026/$archive" ;;
            proj-*)   url="https://download.osgeo.org/proj/$archive" ;;
        esac
        curl --fail --location --retry 3 --output "$archive.part" "$url"
        mv "$archive.part" "$archive"
    fi
    source_dir=${archive%.tar.gz}
    source_dir=${source_dir%.zip}
    if [[ ! -d $source_dir ]]; then
        cmake -E tar xf "$archive"
    fi
done

SQLITE_SOURCE="sqlite-amalgamation-${SQLITE_VERSION}"
SQLITE_BUILD="build-sqlite-${SQLITE_VERSION}-memory64-${MEMORY64_VALUE}"
mkdir -p "$SQLITE_BUILD" "$INSTALL_DIR/include" "$INSTALL_DIR/lib"
# Keep SQLite's mutexes and build the features also needed by GDAL's GeoPackage driver.
emcc "${WASM_FLAGS[@]}" -O2 -DSQLITE_THREADSAFE=1 -DSQLITE_ENABLE_RTREE \
    -DSQLITE_ENABLE_COLUMN_METADATA -DSQLITE_OMIT_LOAD_EXTENSION \
    -c "$SQLITE_SOURCE/sqlite3.c" -o "$SQLITE_BUILD/sqlite3.o"
emar rcs "$INSTALL_DIR/lib/libsqlite3.a" "$SQLITE_BUILD/sqlite3.o"
cp "$SQLITE_SOURCE/sqlite3.h" "$SQLITE_SOURCE/sqlite3ext.h" "$INSTALL_DIR/include/"

PROJ_BUILD="build-proj-${PROJ_VERSION}-memory64-${MEMORY64_VALUE}"
emcmake cmake -G Ninja -S "proj-${PROJ_VERSION}" -B "$PROJ_BUILD" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_C_FLAGS="${WASM_FLAGS[*]}" -DCMAKE_CXX_FLAGS="${WASM_FLAGS[*]} -fwasm-exceptions" \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_APPS=OFF -DBUILD_TESTING=OFF \
    -DNLOHMANN_JSON_ORIGIN=internal \
    -DENABLE_TIFF=OFF -DENABLE_CURL=OFF -DEMBED_RESOURCE_FILES=OFF \
    -DEXE_SQLITE3="$SQLITE3_EXECUTABLE" \
    -DSQLite3_INCLUDE_DIR="$INSTALL_DIR/include" \
    -DSQLite3_LIBRARY="$INSTALL_DIR/lib/libsqlite3.a"
cmake --build "$PROJ_BUILD"
cmake --install "$PROJ_BUILD"
