#!/bin/sh

set -x
git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica

# cargo links cannot resolve -lblas/-llapack from the conda host prefix
export LIBRARY_PATH="${PREFIX}/lib${LIBRARY_PATH:+:${LIBRARY_PATH}}"

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DOM_USE_SYSTEM_MINIZIP=ON \
  -DOM_USE_SYSTEM_EXPAT=ON \
  -DOM_USE_SYSTEM_LIBFFI=ON \
  -DOM_USE_SYSTEM_ZMQ=ON \
  -DOM_USE_SYSTEM_QWT=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DASIO_ROOT=${SRC_DIR}/OMSimulator/3rdParty/asio \
  -B build -S .
cmake --build build --target install --parallel ${CPU_COUNT}

# cleanup conflicting bundled 3rdParty leftovers
rm -r "${PREFIX}/share/cminpack" "${PREFIX}/include/cminpack-1"
