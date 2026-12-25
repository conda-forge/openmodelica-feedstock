#!/bin/sh

set -x

export LDFLAGS=`echo "${LDFLAGS}" | sed "s|-Wl,-dead_strip_dylibs||g"`

# rustc only adds -L for LIBRARY_PATH: without it the cargo links (rust-lld)
# cannot resolve -lblas/-llapack from the conda host prefix (the CMake
# OMC_LAPACK_LINK hand-off is Windows-only upstream).
export LIBRARY_PATH="${PREFIX}/lib${LIBRARY_PATH:+:${LIBRARY_PATH}}"

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_LIBFFI=ON \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DOM_USE_SYSTEM_QWT=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DASIO_ROOT=${SRC_DIR}/OMSimulator/3rdParty/asio \
  -DCMAKE_C_FLAGS_RELEASE="-O2 -fno-tree-vectorize -DNDEBUG" \
  -DCMAKE_CXX_FLAGS_RELEASE="-O2 -fno-tree-vectorize -DNDEBUG" \
  -B build -S .
cmake --build build --target install --parallel 1 --verbose

# Bundled 3rdParty leftovers that collide with real packages (mirrors AUR
# package()): the static libs stay under lib/.../omc, only the top-level
# headers/configs/docs go. Scoped to share/cmake/ZeroMQ: $PREFIX/share/cmake
# itself belongs to cmake.
rm -r "${PREFIX}/share/zmq" "${PREFIX}/share/cminpack" \
  "${PREFIX}/include/cminpack-1" "${PREFIX}/share/cmake/ZeroMQ"
