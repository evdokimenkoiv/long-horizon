@echo off
setlocal
set "TASK_GODOT=%~dp0.local\godot\Godot_v4.7.2-stable_win64.exe"
set "TASK_CONSOLE=%~dp0.local\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%TASK_GODOT%" (
    echo Godot 4.7.2 is missing. See README.md or run tools/setup.ps1.
    pause
    exit /b 1
)
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
    "%TASK_CONSOLE%" --headless --editor --import --path "%~dp0."
    if errorlevel 1 (
        pause
        exit /b 1
    )
)
start "Long Horizon" "%TASK_GODOT%" --path "%~dp0." --audio-driver Dummy
