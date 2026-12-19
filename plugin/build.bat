@echo off
rem Build libs\_limbusledger.dll with MSYS2's 32-bit MinGW (pacman -S mingw-w64-i686-gcc).
rem Unload the addon first (//lua unload limbusledger): the game locks a loaded DLL.
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "MINGW="
for %%d in (C:\msys64\mingw32\bin D:\msys64\mingw32\bin "%MSYS2_ROOT%\mingw32\bin") do (
    if not defined MINGW if exist "%%~d\g++.exe" set "MINGW=%%~d"
)
if not defined MINGW (
    echo Could not find MSYS2's 32-bit g++ ^(C:\msys64\mingw32\bin\g++.exe^).
    echo Install MSYS2 from msys2.org, open "MSYS2 MINGW32" and run:  pacman -S mingw-w64-i686-gcc
    pause
    exit /b 1
)
set "PATH=%MINGW%;%PATH%"

set "SRCS="
for %%f in (nui\*.cpp) do set "SRCS=!SRCS! %%f"
if not exist ..\libs mkdir ..\libs

echo Building libs\_limbusledger.dll with %MINGW%\g++.exe ...
g++ -std=c++17 -O2 -m32 -shared -Wall -Wextra -Inui LimbusLedgerModule.cpp %SRCS% exports.def -o ..\libs\_limbusledger.dll -s -static -static-libgcc -static-libstdc++
if errorlevel 1 (
    echo.
    echo The build failed: see the messages above.
    pause
    exit /b 1
)
echo built libs\_limbusledger.dll
pause
