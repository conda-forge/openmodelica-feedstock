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
  # rewrites the .so's absolute RUNPATH; rpath-link is not sysroot-prefixed.
  # Scoped to the host target so wasm32 links (rust-lld) never see it.
  _rust_host=$(rustc -vV | sed -n 's/^host: //p')
  _rust_host_env=$(printf '%s' "$_rust_host" | tr '-' '_' | tr '[:lower:]' '[:upper:]')
  eval "CARGO_TARGET_${_rust_host_env}_RUSTFLAGS=\"\${CARGO_TARGET_${_rust_host_env}_RUSTFLAGS-} -C link-arg=-Wl,-rpath-link,${PREFIX}/lib\""
  eval "export CARGO_TARGET_${_rust_host_env}_RUSTFLAGS"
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

