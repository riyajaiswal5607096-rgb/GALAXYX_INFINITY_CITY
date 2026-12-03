@echo off
title GALAXYX: INFINITY CITY
setlocal
set "DIR=%~dp0"
if exist "%DIR%GALAXYX_INFINITY_CITY.exe" (
    start "" "%DIR%GALAXYX_INFINITY_CITY.exe"
    exit /b 0
)
set "GODOT_SYS=C:\Godot\Godot_v4.7.2-stable_win64.exe"
if exist "%GODOT_SYS%" (
    start "" "%GODOT_SYS%" --main-pack "%DIR%GALAXYX_INFINITY_CITY.pck"
    exit /b 0
)
set "GODOT_EXE=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
if exist "%GODOT_EXE%" (
    start "" "%GODOT_EXE%" --main-pack "%DIR%GALAXYX_INFINITY_CITY.pck"
    exit /b 0
)
echo Could not find GALAXYX_INFINITY_CITY.exe or Godot 4.7.2 runtime.
echo See README.txt for Windows Desktop export template instructions.
pause
