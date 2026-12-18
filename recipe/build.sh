#!/bin/sh

set -x

# rustc only adds -L for LIBRARY_PATH: without it the cargo links (rust-lld)
# cannot resolve -lblas/-llapack from the conda host prefix (the CMake
# OMC_LAPACK_LINK hand-off is Windows-only upstream).
export LIBRARY_PATH="${PREFIX}/lib${LIBRARY_PATH:+:${LIBRARY_PATH}}"

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_ENABLE_GUI_CLIENTS=ON -DOM_OMEDIT_ENABLE_QTWEBENGINE=ON \
  -DOM_OMC_ENABLE_FORTRAN=ON -DOM_OMC_ENABLE_OPTIMIZATION=ON -DOM_OMC_ENABLE_MOO=ON \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_LIBFFI=ON \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DASIO_ROOT=${SRC_DIR}/OMSimulator/3rdParty/asio \
  -B build -S .
cmake --build build --target install --parallel ${CPU_COUNT}

# Bundled 3rdParty leftovers that collide with real packages (mirrors AUR
# package()): the static libs stay under lib/.../omc, only the top-level
# headers/configs/docs go. Scoped to share/cmake/ZeroMQ: $PREFIX/share/cmake
# itself belongs to cmake.
rm -r "${PREFIX}/share/zmq" "${PREFIX}/share/cminpack" \
  "${PREFIX}/include/cminpack-1" "${PREFIX}/share/cmake/ZeroMQ"
