@echo on
REM ---------------------------------------------------------------------------
REM wasi-compiler-rt (vendored from staged-recipes/recipes/wasi-compiler-rt)
REM OpenModelica master needs wasm32-wasip1 compiler-rt builtins at build time.
REM The toolchain is unpinned: detect the build clang's version and fetch
REM matching llvm-project sources.
REM ---------------------------------------------------------------------------
for /f "tokens=3" %%v in ('clang --version ^| findstr /C:"version"') do set "CLANG_VERSION=%%v"
echo CLANG_VERSION=%CLANG_VERSION%
REM derive clang major from detected version (PKG_VERSION is OpenModelica's,
REM and conda's clang wrapper may not support --dump-version)
for /f "tokens=1 delims=." %%i in ("%CLANG_VERSION%") do set "MAJOR_VER=%%i"
echo CLANG_MAJOR=%MAJOR_VER%
set "LLVM_URL=https://github.com/llvm/llvm-project/archive/refs/tags/llvmorg-%CLANG_VERSION%.tar.gz"

set "WASI_WORK_DIR=%SRC_DIR%\wasi-compiler-rt-work"
if not exist "%WASI_WORK_DIR%" mkdir "%WASI_WORK_DIR%"
cd "%WASI_WORK_DIR%"

if not exist llvm-project.tar.gz (
  curl -L -o llvm-project.tar.gz "%LLVM_URL%"
  if %ERRORLEVEL% neq 0 exit 1
)
tar xzf llvm-project.tar.gz
if %ERRORLEVEL% neq 0 exit 1

:: CMake needs forward slashes even on Windows (else \b, \l escapes)
set "LIB_FWD=%LIBRARY_PREFIX:\=/%"
set "RESOURCE_DIR_FWD=%LIB_FWD%/lib/clang/%MAJOR_VER%"
set "RESOURCE_DIR=%LIBRARY_PREFIX%\lib\clang\%MAJOR_VER%"

where clang
where llvm-ar
clang --version
llvm-ar --version

:: resolve absolute tool paths (CMake/Ninja need full paths, not PATH lookup)
for /f "delims=" %%i in ('where clang') do set "CLANG_BIN=%%i" & goto :got_clang
:got_clang
for /f "delims=" %%i in ('where clang++') do set "CLANGXX_BIN=%%i" & goto :got_clangxx
:got_clangxx
for /f "delims=" %%i in ('where llvm-ar') do set "LLVM_AR_BIN=%%i" & goto :got_ar
:got_ar
for /f "delims=" %%i in ('where llvm-ranlib') do set "LLVM_RANLIB_BIN=%%i" & goto :got_ranlib
:got_ranlib
set "CLANG_FWD=%CLANG_BIN:\=/%"
set "CLANGXX_FWD=%CLANGXX_BIN:\=/%"
set "LLVM_AR_FWD=%LLVM_AR_BIN:\=/%"
set "LLVM_RANLIB_FWD=%LLVM_RANLIB_BIN:\=/%"
echo CLANG=%CLANG_FWD%
echo AR=%LLVM_AR_FWD%

if exist compiler-rt (
  set "SRC_RT=compiler-rt"
) else (
  for /d %%d in (llvm-project-*) do if exist "%%d\compiler-rt" set "SRC_RT=%%d\compiler-rt"
)
if not defined SRC_RT (
  echo "compiler-rt dir not found"
  dir
  exit 1
)
echo SRC_RT=%SRC_RT%

cmake -S %SRC_RT% -B build-wasip1 -G Ninja ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DCMAKE_INSTALL_PREFIX="%LIB_FWD%" ^
  -DCMAKE_PREFIX_PATH="%LIB_FWD%" ^
  -DCMAKE_AR="%LLVM_AR_FWD%" ^
  -DCMAKE_RANLIB="%LLVM_RANLIB_FWD%" ^
  -DCMAKE_ASM_COMPILER="%CLANG_FWD%" ^
  -DCMAKE_C_COMPILER="%CLANG_FWD%" ^
  -DCMAKE_CXX_COMPILER="%CLANGXX_FWD%" ^
  -DCMAKE_C_COMPILER_WORKS=ON ^
  -DCMAKE_CXX_COMPILER_WORKS=ON ^
  -DCMAKE_C_LINKER_DEPFILE_SUPPORTED=OFF ^
  -DCMAKE_CXX_LINKER_DEPFILE_SUPPORTED=OFF ^
  -DCMAKE_SYSTEM_NAME=WASI ^
  -DCMAKE_SYSTEM_PROCESSOR=wasm32 ^
  -DCMAKE_SYSTEM_VERSION=1 ^
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY ^
  -DCMAKE_C_FLAGS=-fno-exceptions ^
  -DCMAKE_CXX_FLAGS=-fno-exceptions ^
  -DCOMPILER_RT_BAREMETAL_BUILD=ON ^
  -DCOMPILER_RT_STANDALONE_BUILD=ON ^
  -DLLVM_DIR="%LIB_FWD%/lib/cmake/llvm" ^
  -DLLVM_CONFIG_PATH="%LIB_FWD%/bin/llvm-config.exe" ^
  -DCMAKE_MODULE_PATH="%LIB_FWD%/lib/cmake" ^
  -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF ^
  -DCOMPILER_RT_BUILD_GWP_ASAN=OFF ^
  -DCOMPILER_RT_BUILD_LIBFUZZER=OFF ^
  -DCOMPILER_RT_BUILD_MEMPROF=OFF ^
  -DCOMPILER_RT_BUILD_ORC=OFF ^
  -DCOMPILER_RT_BUILD_PROFILE=OFF ^
  -DCOMPILER_RT_BUILD_SANITIZERS=OFF ^
  -DCOMPILER_RT_BUILD_XRAY=OFF ^
  -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON ^
  -DCOMPILER_RT_HAS_FPIC_FLAG=OFF ^
  -DCOMPILER_RT_INCLUDE_TESTS=OFF ^
  -DCOMPILER_RT_INSTALL_PATH="%RESOURCE_DIR_FWD%" ^
  -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON ^
  -DCMAKE_C_COMPILER_TARGET=wasm32-wasip1 ^
  -DCMAKE_CXX_COMPILER_TARGET=wasm32-wasip1 ^
  -DCMAKE_ASM_COMPILER_TARGET=wasm32-wasip1
if %ERRORLEVEL% neq 0 exit 1
cmake --build build-wasip1
if %ERRORLEVEL% neq 0 exit 1
cmake --install build-wasip1
if %ERRORLEVEL% neq 0 exit 1

dir "%RESOURCE_DIR%\lib"

REM mirror builtins to the build-time clang prefix so
REM OMCompiler/Compiler/.cmake/rust_omc.cmake finds them
if not exist "%BUILD_PREFIX%\Library\lib\clang\%MAJOR_VER%\lib" mkdir "%BUILD_PREFIX%\Library\lib\clang\%MAJOR_VER%\lib"
xcopy /E /I /Y "%RESOURCE_DIR%\lib" "%BUILD_PREFIX%\Library\lib\clang\%MAJOR_VER%\lib"
if %ERRORLEVEL% neq 0 exit 1
clang --target=wasm32-wasip1 -print-libgcc-file-name
if %ERRORLEVEL% neq 0 exit 1

REM ---------------------------------------------------------------------------
REM OpenModelica (master)
REM ---------------------------------------------------------------------------
cd "%SRC_DIR%"

REM conda's rust ships no rust-src component or wasm targets; the wasm_jit build
REM script cross-builds via -Zbuild-std, which needs the library sources in the
REM sysroot (exact toolchain version required).
for /f "tokens=2" %%v in ('rustc --version') do set "RUSTC_VER=%%v"
set "RUST_SRC_DST=%BUILD_PREFIX%\lib\rustlib\src\rust"
if not exist "%RUST_SRC_DST%\library\Cargo.toml" (
  curl -L --retry 3 -o rust-src.tar.gz "https://static.rust-lang.org/dist/rust-src-%RUSTC_VER%.tar.gz"
  if %ERRORLEVEL% neq 0 exit 1
  if exist rust-src-tmp rmdir /s /q rust-src-tmp
  mkdir rust-src-tmp
  tar xzf rust-src.tar.gz -C rust-src-tmp
  if %ERRORLEVEL% neq 0 exit 1
  for /d %%d in (rust-src-tmp\*) do if exist "%%d\lib\rustlib\src\rust\library\Cargo.toml" (
    if not exist "%RUST_SRC_DST%" mkdir "%RUST_SRC_DST%"
    xcopy /E /I /Y "%%d\lib\rustlib\src\rust" "%RUST_SRC_DST%"
    if %ERRORLEVEL% neq 0 exit 1
  )
)
if not exist "%RUST_SRC_DST%\library\Cargo.toml" (
  echo "rust-src not installed"
  exit 1
)

set "OMDEV=%LIBRARY_PREFIX%"
set "MSYSTEM_PREFIX=%LIBRARY_PREFIX%"

git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica

cmake %CMAKE_ARGS% -LAH -G "Ninja" ^
    -DOM_ENABLE_GUI_CLIENTS=ON -DOM_OMEDIT_ENABLE_QTWEBENGINE=ON ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DOM_USE_CCACHE=OFF ^
    -DOM_OMC_ENABLE_FORTRAN=OFF ^
    -DOM_OMC_ENABLE_MOO=OFF ^
    -DOM_OMC_ENABLE_OPTIMIZATION=OFF ^
    -DOM_OMSHELL_ENABLE_TERMINAL=OFF ^
    -DOM_USE_SYSTEM_LIBFFI=ON ^
    -DOM_USE_SYSTEM_ZLIB=ON ^
    -DRUST_OMC_CI=ON ^
    -B build .
if errorlevel 1 exit 1

REM conda ships stable Rust, but the workspace manifest uses the nightly-only
REM `codegen-backend` cargo feature (cranelift dev profile; release uses LLVM).
REM RUSTC_BOOTSTRAP unlocks it on stable; RUST_OMC_CI=ON above selects the
REM release profile so the nightly-only backend is never actually used.
set "RUSTC_BOOTSTRAP=1"
REM The simrt build scripts link bare -lblas -llapack, which only resolve from
REM a default linker path; conda's live in %LIBRARY_PREFIX%/lib.
set "RUSTFLAGS=%RUSTFLAGS% -L native=%LIB_FWD%/lib"

REM Workaround (no patch): OpenModelicaScriptingAPIQt.{cpp,h} are emitted by
REM mmtorust as an unlisted side effect of rust_codegen, so a single-shot
REM install build fails Ninja's plan phase ("missing and no known rule to
REM make it"). Build rust_codegen first; the files then exist for install.
REM (Upstream fix: declare them as BYPRODUCTS of the codegen rule.)
cmake --build build --target rust_codegen --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1

REM The wasm cross-builds (wasi-libc PIC sysroot, SUNDIALS/KLU/Lis/PRIMME) are
REM configured by ExternalProject at build time and inherit the environment:
REM conda's flags make the wasm toolchain fail. Native flags are baked in at
REM configure time above and cargo does not read these vars, so build just the
REM wasm stack with them cleared. Its build dirs keep the clean flags; the
REM final build reuses them without reconfiguring.
set "SAVED_CFLAGS=%CFLAGS%"
set "SAVED_CPPFLAGS=%CPPFLAGS%"
set "SAVED_CXXFLAGS=%CXXFLAGS%"
set "SAVED_LDFLAGS=%LDFLAGS%"
set "CFLAGS="
set "CPPFLAGS="
set "CXXFLAGS="
set "LDFLAGS="
cmake --build build --target rust_sundials_collect --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1
set "CFLAGS=%SAVED_CFLAGS%"
set "CPPFLAGS=%SAVED_CPPFLAGS%"
set "CXXFLAGS=%SAVED_CXXFLAGS%"
set "LDFLAGS=%SAVED_LDFLAGS%"

cmake --build build --target install --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1
