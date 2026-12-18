cmake %CMAKE_ARGS% -LAH -G "Ninja" ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DOM_USE_CCACHE=OFF ^
    -DOM_OMC_ENABLE_FORTRAN=OFF ^
    -DOM_OMC_ENABLE_MOO=OFF ^
    -DOM_OMC_ENABLE_OPTIMIZATION=OFF ^
    -DOM_OMSHELL_ENABLE_TERMINAL=OFF ^
    -DOM_USE_SYSTEM_ZLIB=ON ^
    -B build .
if errorlevel 1 exit 1

cmake --build build --target install --config Release --parallel %CPU_COUNT%
if errorlevel 1 exit 1

:: Bundled 3rdParty leftovers that collide with real packages (mirrors AUR
:: package() + build.sh): the static libs stay under lib/.../omc, only the
:: top-level headers/configs/docs go. Scoped to share\cmake\ZeroMQ: the rest
:: of share\cmake belongs to cmake itself.
if exist "%LIBRARY_PREFIX%\share\zmq" rmdir /S /Q "%LIBRARY_PREFIX%\share\zmq"
if exist "%LIBRARY_PREFIX%\share\cminpack" rmdir /S /Q "%LIBRARY_PREFIX%\share\cminpack"
if exist "%LIBRARY_PREFIX%\include\cminpack-1" rmdir /S /Q "%LIBRARY_PREFIX%\include\cminpack-1"
if exist "%LIBRARY_PREFIX%\share\cmake\ZeroMQ" rmdir /S /Q "%LIBRARY_PREFIX%\share\cmake\ZeroMQ"

