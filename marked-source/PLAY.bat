@echo off
rem Starts MARKED on Windows. Double-click this file.
pushd "%~dp0"
start "" /wait "..\demo\tools\Godot_v4.8-stable_win64.exe" --path .
popd
