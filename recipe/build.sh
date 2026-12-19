#!/bin/sh

set -x

# The omc Rust workspace needs the pinned nightly toolchain
export RUSTUP_HOME="$PWD/rustup-home"
export CARGO_HOME="$PWD/cargo-home"
export RUSTUP_AUTO_SELF_UPDATE=disable
export RUSTUP_INIT_SKIP_PATH_CHECK=yes
export PATH="$CARGO_HOME/bin:$PATH"
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal --default-toolchain none
# the proxy needs a default stable to run because rust-toolchain.toml is absent
rustup default stable

# rust needs cc
ln -s $BUILD_PREFIX/bin/${CC} $BUILD_PREFIX/bin/cc
export RUSTFLAGS="${RUSTFLAGS-} -L native=${PREFIX}/lib"
if [ "$(uname -s)" = "Linux" ]; then
  # ld does not search -L dirs for transitive DT_NEEDED, and conda's --sysroot
  # rewrites the .so's absolute RUNPATH. LD_LIBRARY_PATH is searched as-is.
  # (A CARGO_TARGET_<host>_RUSTFLAGS rpath-link would be shadowed by RUSTFLAGS
  # above, which cargo prefers, and a global one would break wasm32 links.)
  export LD_LIBRARY_PATH="${PREFIX}/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi

git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica
cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DRUST_OMC_DOWNLOAD_WASI_BUILTINS=ON \
  -DRUST_OMC_PROFILE=release \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DOM_UNITY_BUILD=ON \
  -B build -S .
cmake --build build --target install --parallel ${CPU_COUNT}

