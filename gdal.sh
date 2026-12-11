#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ! ${3:-0} =~ ^[01]$ ]]; then
    echo "Usage: $0 INSTALL_DIR WORK_DIR [MEMORY64=0|1]" >&2
    exit 2
fi

GDAL_VERSION=3.11.5
MEMORY64_VALUE=${3:-0}
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
mkdir -p "$1" "$2"
INSTALL_DIR=$(cd "$1" && pwd -P)
WORK_DIR=$(cd "$2" && pwd -P)

bash "$SCRIPT_DIR/proj.sh" "$INSTALL_DIR" "$WORK_DIR" "$MEMORY64_VALUE"

# Make the bundled zlib use off_t, as GDAL does when it includes zlib.h.
C_FLAGS="-pthread -sSUPPORT_LONGJMP=wasm -DHAVE_UNISTD_H=1"
if [[ $MEMORY64_VALUE == 1 ]]; then
    C_FLAGS+=" -sMEMORY64=1"
fi

cd "$WORK_DIR"
GDAL_ARCHIVE="gdal-${GDAL_VERSION}.tar.gz"
if [[ ! -f $GDAL_ARCHIVE ]]; then
    curl --fail --location --retry 3 --output "$GDAL_ARCHIVE.part" \
        "https://download.osgeo.org/gdal/${GDAL_VERSION}/$GDAL_ARCHIVE"
    mv "$GDAL_ARCHIVE.part" "$GDAL_ARCHIVE"
fi
if [[ ! -d gdal-${GDAL_VERSION} ]]; then
    cmake -E tar xf "$GDAL_ARCHIVE"
fi

GDAL_BUILD="build-gdal-${GDAL_VERSION}-memory64-${MEMORY64_VALUE}"
emcmake cmake -G Ninja -S "gdal-${GDAL_VERSION}" -B "$GDAL_BUILD" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_FIND_ROOT_PATH="$INSTALL_DIR" -DCMAKE_PREFIX_PATH="$INSTALL_DIR" \
    -DCMAKE_C_FLAGS="$C_FLAGS" -DCMAKE_CXX_FLAGS="$C_FLAGS -fwasm-exceptions" \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_APPS=OFF -DBUILD_TESTING=OFF \
    -DBUILD_PYTHON_BINDINGS=OFF -DEMBED_RESOURCE_FILES=OFF \
    -DGDAL_FIND_PACKAGE_PROJ_MODE=CONFIG -DPROJ_DIR="$INSTALL_DIR/lib/cmake/proj" \
    -DSQLite3_INCLUDE_DIR="$INSTALL_DIR/include" \
    -DSQLite3_LIBRARY="$INSTALL_DIR/lib/libsqlite3.a" \
    -DGDAL_USE_EXTERNAL_LIBS=OFF -DGDAL_USE_INTERNAL_LIBS=ON \
    -DGDAL_BUILD_OPTIONAL_DRIVERS=OFF -DOGR_BUILD_OPTIONAL_DRIVERS=OFF
cmake --build "$GDAL_BUILD"
cmake --install "$GDAL_BUILD"
