#!/bin/sh

set -x
git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica

# cargo links cannot resolve -lblas/-llapack from the conda host prefix;
# LD_LIBRARY_PATH is also needed for transitive deps of libOpenModelicaCompiler.so
# (libLLVM/libstdc++/libgfortran/libz), which ld does not search via LIBRARY_PATH
export LIBRARY_PATH="${PREFIX}/lib${LIBRARY_PATH:+:${LIBRARY_PATH}}"
export LD_LIBRARY_PATH="${PREFIX}/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"


# The omc Rust workspace needs the pinned nightly toolchain
srcdir=$PWD
export RUSTUP_HOME="$srcdir/rustup-home"
export CARGO_HOME="$srcdir/cargo-home"
export RUSTUP_AUTO_SELF_UPDATE=disable
export RUSTUP_INIT_SKIP_PATH_CHECK=yes
export PATH="$CARGO_HOME/bin:$PATH"
if [ ! -x "$CARGO_HOME/bin/cargo" ]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --no-modify-path --profile minimal --default-toolchain none
fi
if test `uname` = "Linux"; then
  ln -s ${BUILD_PREFIX}/bin/${CC} ${BUILD_PREFIX}/bin/cc
fi

# the proxy needs a default stable to run because rust-toolchain.toml is absent
rustup default stable

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_CMINPACK=ON \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DOM_USE_SYSTEM_MINIZIP=ON \
  -DOM_USE_SYSTEM_EXPAT=ON \
  -DOM_USE_SYSTEM_ZMQ=ON \
  -DOM_USE_SYSTEM_QWT=ON \
  -DOM_UNITY_BUILD=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DASIO_ROOT=${SRC_DIR}/OMSimulator/3rdParty/asio \
  -DRUST_OMC_DOWNLOAD_WASI_BUILTINS=ON \
  -DRUST_OMC_PROFILE=release \
  -B build -S .
cmake --build build --target install --parallel ${CPU_COUNT}

# cleanup conflicting bundled 3rdParty leftovers
rm -r "${PREFIX}/share/cminpack" "${PREFIX}/include/cminpack-1"
