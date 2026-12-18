#!/bin/sh

set -x

git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DRUST_OMC_DOWNLOAD_WASI_BUILTINS=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -B build -S .
cmake --build build --target install --parallel ${CPU_COUNT}

