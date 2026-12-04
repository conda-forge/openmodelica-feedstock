#!/bin/bash

set -ex

# ---------------------------------------------------------------------------
# wasi-compiler-rt (vendored from staged-recipes/recipes/wasi-compiler-rt)
# OpenModelica master needs wasm32-wasip1 compiler-rt builtins at build time.
# The toolchain is unpinned on purpose: the default compilers per platform
# (e.g. clang 22 on osx-arm64) constrain the clang/llvm major version via
# compiler-rt, so we detect the build clang's version and fetch matching
# llvm-project sources.
# ---------------------------------------------------------------------------
CLANG_VERSION=$(clang --version | head -n1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1)
CLANG_MAJOR=$(echo ${CLANG_VERSION} | cut -d. -f1)
echo "build clang version: ${CLANG_VERSION} (major ${CLANG_MAJOR})"
test -n "${CLANG_MAJOR}"

RESOURCE_DIR_HOST=${PREFIX}/lib/clang/${CLANG_MAJOR}
RESOURCE_DIR_BUILD=${BUILD_PREFIX}/lib/clang/${CLANG_MAJOR}

WASI_WORK_DIR=${SRC_DIR}/wasi-compiler-rt-work
mkdir -p "${WASI_WORK_DIR}"
cd "${WASI_WORK_DIR}"

if [[ ! -f llvm-project-${CLANG_VERSION}.tar.gz ]]; then
  curl -L -o llvm-project-${CLANG_VERSION}.tar.gz "https://github.com/llvm/llvm-project/archive/refs/tags/llvmorg-${CLANG_VERSION}.tar.gz"
fi
tar xzf llvm-project-${CLANG_VERSION}.tar.gz

CLANG=$(which clang)
CLANGXX=$(which clang++ || which clangxx || echo ${BUILD_PREFIX}/bin/clang++)
LLVM_AR=$(which llvm-ar || ls ${BUILD_PREFIX}/bin/llvm-ar* | head -n1)
LLVM_RANLIB=$(which llvm-ranlib || ls ${BUILD_PREFIX}/bin/llvm-ranlib* | head -n1)

"${CLANG}" --version
"${LLVM_AR}" --version

# find source root (contains compiler-rt/)
if [[ -d compiler-rt ]]; then
  SRC_RT=compiler-rt
else
  SRC_RT=$(find . -maxdepth 3 -type d -name compiler-rt | head -n1)
fi
echo "compiler-rt source: ${SRC_RT}"
test -d "${SRC_RT}"

COMMON_ARGS=(
  -G Ninja
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX=${PREFIX}
  -DCMAKE_PREFIX_PATH=${PREFIX}
  -DCMAKE_AR=${LLVM_AR}
  -DCMAKE_RANLIB=${LLVM_RANLIB}
  -DCMAKE_ASM_COMPILER=${CLANG}
  -DCMAKE_C_COMPILER=${CLANG}
  -DCMAKE_CXX_COMPILER=${CLANGXX}
  -DCMAKE_C_COMPILER_WORKS=ON
  -DCMAKE_CXX_COMPILER_WORKS=ON
  -DCMAKE_C_LINKER_DEPFILE_SUPPORTED=OFF
  -DCMAKE_CXX_LINKER_DEPFILE_SUPPORTED=OFF
  -DCMAKE_SYSTEM_NAME=WASI
  -DCMAKE_SYSTEM_PROCESSOR=wasm32
  -DCMAKE_SYSTEM_VERSION=1
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY
  -DCMAKE_C_FLAGS=-fno-exceptions
  -DCMAKE_CXX_FLAGS=-fno-exceptions
  -DCOMPILER_RT_BAREMETAL_BUILD=ON
  -DCOMPILER_RT_STANDALONE_BUILD=ON
  -DLLVM_DIR=${PREFIX}/lib/cmake/llvm
  -DLLVM_CONFIG_PATH=${PREFIX}/bin/llvm-config
  -DCMAKE_MODULE_PATH=${PREFIX}/lib/cmake
  -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF
  -DCOMPILER_RT_BUILD_GWP_ASAN=OFF
  -DCOMPILER_RT_BUILD_LIBFUZZER=OFF
  -DCOMPILER_RT_BUILD_MEMPROF=OFF
  -DCOMPILER_RT_BUILD_ORC=OFF
  -DCOMPILER_RT_BUILD_PROFILE=OFF
  -DCOMPILER_RT_BUILD_SANITIZERS=OFF
  -DCOMPILER_RT_BUILD_XRAY=OFF
  -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON
  -DCOMPILER_RT_HAS_FPIC_FLAG=OFF
  -DCOMPILER_RT_INCLUDE_TESTS=OFF
  -DCOMPILER_RT_INSTALL_PATH=${RESOURCE_DIR_HOST}
  -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON
)

# wasip1 (base only for now; threads variant can be re-added like Arch if needed)
cmake -S ${SRC_RT} -B build-wasip1 "${COMMON_ARGS[@]}" \
  -DCMAKE_C_COMPILER_TARGET=wasm32-wasip1 \
  -DCMAKE_CXX_COMPILER_TARGET=wasm32-wasip1 \
  -DCMAKE_ASM_COMPILER_TARGET=wasm32-wasip1
cmake --build build-wasip1 --parallel ${CPU_COUNT}
cmake --install build-wasip1

# compat symlinks like Arch (wasi, wasip2, without unknown-)
for _RDIR in "${RESOURCE_DIR_HOST}" "${RESOURCE_DIR_BUILD}"; do
  if [[ "${_RDIR}" != "${RESOURCE_DIR_HOST}" ]]; then
    mkdir -p "${_RDIR}"
    cp -r "${RESOURCE_DIR_HOST}/lib/." "${_RDIR}/lib/" 2>/dev/null || cp -r "${RESOURCE_DIR_HOST}/." "${_RDIR}/" 2>/dev/null || true
  fi
  if [[ -d "${_RDIR}/lib" ]]; then
    cd "${_RDIR}/lib"
    for d in wasm32-unknown-wasip1 wasm32-wasip1; do
      if [[ -d ${d} ]]; then
        ln -sfn ${d} wasm32-unknown-wasi || true
        ln -sfn ${d} wasm32-wasi || true
        ln -sfn ${d} wasm32-unknown-wasip2 || true
        ln -sfn ${d} wasm32-wasip2 || true
        break
      fi
    done
  fi
done
ls -R "${RESOURCE_DIR_HOST}/lib" | head -n 100
ls -R "${RESOURCE_DIR_BUILD}/lib" | head -n 100

# make sure the build-time clang (BUILD_PREFIX) finds the builtins,
# like OMCompiler/Compiler/.cmake/rust_omc.cmake checks
"${CLANG}" --target=wasm32-wasip1 -print-libgcc-file-name
_CLANG_RESOURCEDIR=$("${CLANG}" -print-resource-dir 2>/dev/null || true)
if [[ -n "${_CLANG_RESOURCEDIR}" && "${_CLANG_RESOURCEDIR}" != "${RESOURCE_DIR_BUILD}" ]]; then
  mkdir -p "${_CLANG_RESOURCEDIR}"
  cp -r "${RESOURCE_DIR_HOST}/lib/." "${_CLANG_RESOURCEDIR}/lib/" 2>/dev/null || cp -r "${RESOURCE_DIR_HOST}/." "${_CLANG_RESOURCEDIR}/" 2>/dev/null || true
fi

# ---------------------------------------------------------------------------
# OpenModelica (master)
# ---------------------------------------------------------------------------
cd "${SRC_DIR}"

git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica

cmake ${CMAKE_ARGS} -G "Ninja" -LAH \
  -DOM_ENABLE_GUI_CLIENTS=ON -DOM_OMEDIT_ENABLE_QTWEBENGINE=ON \
  -DOM_OMC_ENABLE_FORTRAN=ON -DOM_OMC_ENABLE_OPTIMIZATION=ON -DOM_OMC_ENABLE_MOO=ON \
  -DOM_USE_CCACHE=OFF \
  -DOM_USE_SYSTEM_LIBFFI=ON \
  -DOM_USE_SYSTEM_ZLIB=ON \
  -DOM_MACOS_APP_BUNDLE=OFF \
  -DRUST_OMC_CI=ON \
  -B build -S .
# conda ships stable Rust, but the workspace manifest uses the nightly-only
# `codegen-backend` cargo feature (cranelift dev profile; release uses LLVM).
# RUSTC_BOOTSTRAP unlocks it on stable; RUST_OMC_CI=ON above selects the
# release profile so the nightly-only backend is never actually used.
export RUSTC_BOOTSTRAP=1
# The simrt build scripts link bare -lblas -llapack, which only resolve from
# a default linker path; conda's live in $PREFIX/lib. (Upstream fix: export
# the CMake-found absolute paths via OMC_LAPACK_LINK on all platforms.)
export RUSTFLAGS="${RUSTFLAGS-} -L native=${PREFIX}/lib"
# conda-forge's rustc links LLVM dynamically and requires an exact version
# match. The env can mix LLVM majors (e.g. osx: llvmdev 22 for the compilers,
# libllvm23 for rust) and rustc may then load the wrong libLLVM. Point the
# unversioned symlink at rustc's own LLVM major.
_RUST_LLVM_MAJOR=$(rustc --version --verbose 2>/dev/null | sed -n 's/^LLVM version: \([0-9][0-9]*\).*/\1/p')
if [[ -n "${_RUST_LLVM_MAJOR}" ]]; then
  _RUST_LLVM_DYLIB=$(ls -d "${BUILD_PREFIX}/lib/libLLVM.${_RUST_LLVM_MAJOR}"*.dylib 2>/dev/null | head -n1)
  if [[ -n "${_RUST_LLVM_DYLIB}" ]]; then
    ln -sfn "${_RUST_LLVM_DYLIB}" "${BUILD_PREFIX}/lib/libLLVM.dylib"
  fi
fi
ls -l "${BUILD_PREFIX}/lib"/libLLVM* 2>/dev/null || true
# Build rust_codegen first: OpenModelicaScriptingAPIQt.{cpp,h} are emitted by
# mmtorust as an unlisted side effect, so a single-shot install build fails
# Ninja's plan phase ("missing and no known rule to make it").
cmake --build build --target rust_codegen --parallel ${CPU_COUNT}
# The wasm cross-builds (wasi-libc PIC sysroot, SUNDIALS/KLU/Lis/PRIMME) are
# configured by ExternalProject at build time and inherit the environment:
# conda's GNU-ld LDFLAGS (e.g. --sort-common, --as-needed) make wasm-ld fail
# the libc.so link and CFLAGS (-march=nocona, ...) is rejected for wasm32.
# Native flags are baked into build.ninja at configure time above and cargo
# does not read these vars, so build just the wasm stack with them cleared.
# Its build dirs keep the clean flags; the final build reuses them without
# reconfiguring (env is not a configure dependency).
_SAVED_CFLAGS=${CFLAGS-__unset__}
_SAVED_CPPFLAGS=${CPPFLAGS-__unset__}
_SAVED_CXXFLAGS=${CXXFLAGS-__unset__}
_SAVED_LDFLAGS=${LDFLAGS-__unset__}
export CFLAGS="" CPPFLAGS="" CXXFLAGS="" LDFLAGS=""
cmake --build build --target rust_sundials_collect --parallel ${CPU_COUNT}
if [[ ${_SAVED_CFLAGS} == __unset__ ]]; then unset CFLAGS; else export CFLAGS=${_SAVED_CFLAGS}; fi
if [[ ${_SAVED_CPPFLAGS} == __unset__ ]]; then unset CPPFLAGS; else export CPPFLAGS=${_SAVED_CPPFLAGS}; fi
if [[ ${_SAVED_CXXFLAGS} == __unset__ ]]; then unset CXXFLAGS; else export CXXFLAGS=${_SAVED_CXXFLAGS}; fi
if [[ ${_SAVED_LDFLAGS} == __unset__ ]]; then unset LDFLAGS; else export LDFLAGS=${_SAVED_LDFLAGS}; fi
cmake --build build --target install --parallel ${CPU_COUNT}

# https://github.com/OpenModelica/OpenModelica/issues/16649
#test `uname` = "Linux" && rm ${PREFIX}/include/omc/omsicpp/Core/Modelica.h.gch
#test ! -f ${PREFIX}/include/omc/omsicpp/Core/Modelica.h.gch
