git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
if errorlevel 1 exit 1
cd OpenModelica

:: The omc Rust workspace needs the pinned nightly toolchain
set "RUSTUP_HOME=%CD%\rustup-home"
set "CARGO_HOME=%CD%\cargo-home"
set "RUSTUP_AUTO_SELF_UPDATE=disable"
set "RUSTUP_INIT_SKIP_PATH_CHECK=yes"
set "PATH=%CARGO_HOME%\bin;%PATH%"
curl.exe --proto "=https" --tlsv1.2 -sSfL -o "%CD%\rustup-init.exe" https://win.rustup.rs/x86_64
if errorlevel 1 exit 1
"%CD%\rustup-init.exe" -y --no-modify-path --profile minimal --default-toolchain none
if errorlevel 1 exit 1
:: the proxy needs a default stable to run because rust-toolchain.toml is absent
rustup default stable
if errorlevel 1 exit 1

cmake %CMAKE_ARGS% -LAH -G "Ninja" ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DOM_USE_CCACHE=OFF ^
    -DOM_USE_SYSTEM_CMINPACK=ON ^
    -DOM_USE_SYSTEM_ZLIB=ON ^
    -DOM_USE_SYSTEM_MINIZIP=ON ^
    -DOM_USE_SYSTEM_EXPAT=ON ^
    -DOM_USE_SYSTEM_ZMQ=ON ^
    -DOM_USE_SYSTEM_QWT=ON ^
    -DOM_OMC_ENABLE_FORTRAN=OFF ^
    -DOM_OMC_ENABLE_MOO=OFF ^
    -DOM_OMC_ENABLE_OPTIMIZATION=OFF ^
    -DOM_OMC_ENABLE_CPP_RUNTIME=OFF ^
    -DWITH_STATIC_CRT=OFF ^
    -DCMAKE_EXE_LINKER_FLAGS=/DEFAULTLIB:kernel32.lib ^
    -DCMAKE_CXX_FLAGS="/DWIN32 /EHsc /DQWT_DLL" ^
    -DRUST_OMC_DOWNLOAD_WASI_BUILTINS=ON ^
    -DRUST_OMC_PROFILE=release ^
    -DOM_OMSHELL_ENABLE_TERMINAL=OFF ^
    -DOM_UNITY_BUILD=ON ^
    -B build .
if errorlevel 1 exit 1

cmake --build build --target install --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1
