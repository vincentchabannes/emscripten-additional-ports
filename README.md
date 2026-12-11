# emscripten-additional-ports

## GDAL and PROJ

Activate Emscripten 5.0.5 and put CMake, Ninja, curl and a native `sqlite3`
executable on your PATH. PROJ runs the native executable to generate
`proj.db`. The scripts also build a separate SQLite library for WebAssembly.

```sh
source /opt/emsdk/emsdk_env.sh
bash gdal.sh "$PWD/install_wasm32" "$PWD/work" 0
```

`gdal.sh` builds SQLite and PROJ first by calling `proj.sh`. To install just
SQLite and PROJ, run `bash proj.sh "$PWD/install_wasm32" "$PWD/work" 0`.
Both scripts take an installation directory, a working directory and an
optional `MEMORY64` argument. Use `0` for wasm32 (the default) or `1` for
wasm64. Use separate installation directories for the two architectures.
Set `CMAKE_BUILD_PARALLEL_LEVEL` to control the build parallelism. When
configuring a wasm64 consumer, include `-sMEMORY64=1` in both
`CMAKE_C_FLAGS` and `CMAKE_CXX_FLAGS`.

The scripts build static libraries with pthread support and WebAssembly
exceptions for C++. Use `-pthread`, `-fwasm-exceptions` and
`-sSUPPORT_LONGJMP=wasm` when linking the application. GDAL includes the built-in
drivers, including GeoJSON and GeoTIFF. PROJ uses local resources and has network access and
GeoTIFF transformation grids disabled.

Add the installation prefix to the application's `CMAKE_FIND_ROOT_PATH`
and `CMAKE_PREFIX_PATH` and link to `GDAL::GDAL` from `find_package(GDAL CONFIG REQUIRED)`. Make
`share/proj` (including `proj.db`) and `share/gdal` available in the
WebAssembly filesystem. KtirioGui embeds both automatically when they are
under the selected GDAL installation prefix.

## Assimp

With Emscripten 5.0.5, CMake, Ninja and curl available, run:

```sh
source /opt/emsdk/emsdk_env.sh
bash assimp.sh "$PWD/install_wasm32" "$PWD/work/assimp" 0
```

The script takes the same arguments as `gdal.sh`, including `1` for wasm64.
It builds static Assimp 6.0.6 with importers enabled, exporters disabled
and a bundled zlib with prefixed symbols in `libassimp_zlib.a`. The CMake
package exports `assimp::assimp`. To use it in KtirioGui, pass
`-DFEELPP_USE_SYSTEM_ASSIMP=ON` and set `assimp_DIR` to
`lib/cmake/assimp-6.0` under the Assimp installation prefix.

When upgrading from an earlier version of `assimp.sh`, rerun the script in
the same installation prefix. It backs up the old Assimp-owned
`libzlibstatic.a` out of CMake's search path. To refresh a KtirioGui build
that had cached this archive as zlib, activate its Emscripten SDK, run
`embuilder build zlib` for wasm32, and pass `-U 'ZLIB_LIBRARY*'` when
reconfiguring KtirioGui.
