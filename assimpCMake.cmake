# Keep Assimp's private archive out of CMake's FindZLIB search.
cmake_language(DEFER CALL set_target_properties zlibstatic PROPERTIES OUTPUT_NAME assimp_zlib)
