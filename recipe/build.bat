set "OMDEV=%LIBRARY_PREFIX%"
set "MSYSTEM_PREFIX=%LIBRARY_PREFIX%"

git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
if errorlevel 1 exit 1
cd OpenModelica

cmake %CMAKE_ARGS% -LAH -G "Ninja" ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DOM_USE_CCACHE=OFF ^
    -DOM_USE_SYSTEM_ZLIB=ON ^
    -DRUST_OMC_DOWNLOAD_WASI_BUILTINS=ON ^
    -DOM_OMSHELL_ENABLE_TERMINAL=OFF ^
    -DOM_UNITY_BUILD=ON ^
    -B build .
if errorlevel 1 exit 1

cmake --build build --target install --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1
