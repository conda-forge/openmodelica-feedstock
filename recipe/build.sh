#!/bin/sh

set -x

export LDFLAGS=`echo "${LDFLAGS}" | sed "s|-Wl,-dead_strip_dylibs||g"`

# rustc only adds -L for LIBRARY_PATH: without it the cargo links (rust-lld)
# cannot resolve -lblas/-llapack from the conda host prefix (the CMake
# OMC_LAPACK_LINK hand-off is Windows-only upstream).
export LIBRARY_PATH="${PREFIX}/lib${LIBRARY_PATH:+:${LIBRARY_PATH}}"

# FMIL
#cmake ${CMAKE_ARGS} -G "Ninja" -DCMAKE_C_FLAGS_RELEASE="-O3" -DCMAKE_CXX_FLAGS_RELEASE="-O3" -LAH -DFMILIB_GENERATE_DOXYGEN_DOC=OFF -DFMILIB_BUILD_TESTS=OFF -DFMILIB_BUILD_SHARED_LIB=OFF -DFMILIB_SYSTEM_EXPAT=OFF -DFMILIB_SYSTEM_MINIZIP=OFF -DFMILIB_EXPAT_AS_SUBPROJECT=ON -B build_fmil -S OMCompiler/3rdParty/fmi-library/
#cmake --build build_fmil --parallel 1 --verbose

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_LIBFFI=ON \
  -DOM_USE_SYSTEM_QWT=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DASIO_ROOT=${SRC_DIR}/OMSimulator/3rdParty/asio \
  -B build -S .
cmake --build build --target fmilib --parallel ${CPU_COUNT}
cmake --build build --target ColPack_static --parallel ${CPU_COUNT}
cmake --build build --target primme --parallel ${CPU_COUNT}
cmake --build build --target simdjson --parallel ${CPU_COUNT}
cmake --build build --target cminpack --parallel ${CPU_COUNT}
cmake --build build --target ipopt --parallel ${CPU_COUNT}
cmake --build build --target moo --parallel ${CPU_COUNT}
cmake --build build --target libzmq-static --parallel ${CPU_COUNT}
cmake --build build --target antlr4_static --parallel ${CPU_COUNT}
cmake --build build --target omcruntime --parallel ${CPU_COUNT}
cmake --build build --target install --parallel ${CPU_COUNT}

# Bundled 3rdParty leftovers that collide with real packages (mirrors AUR
# package()): the static libs stay under lib/.../omc, only the top-level
# headers/configs/docs go. Scoped to share/cmake/ZeroMQ: $PREFIX/share/cmake
# itself belongs to cmake.
rm -r "${PREFIX}/share/zmq" "${PREFIX}/share/cminpack" \
  "${PREFIX}/include/cminpack-1" "${PREFIX}/share/cmake/ZeroMQ"
