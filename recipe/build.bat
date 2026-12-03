set "OMDEV=%LIBRARY_PREFIX%"
set "MSYSTEM_PREFIX=%LIBRARY_PREFIX%"

git clone --depth 1 --recursive https://github.com/OpenModelica/OpenModelica.git
cd OpenModelica

cmake %CMAKE_ARGS% -LAH -G "Ninja" ^
    -DOM_ENABLE_GUI_CLIENTS=ON -DOM_OMEDIT_ENABLE_QTWEBENGINE=ON ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DOM_USE_CCACHE=OFF ^
    -DOM_USE_SYSTEM_LIBFFI=ON ^
    -DOM_USE_SYSTEM_ZLIB=ON \
    -B build .
if errorlevel 1 exit 1

cmake --build build --target install --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1
