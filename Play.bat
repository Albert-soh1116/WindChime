@echo off
rem Starts the carnival game fullscreen. Esc = title, R = restart round, F11 = window/fullscreen.
rem Uses the Godot.exe in this folder if there is one, or else the installed Godot.
set "G=%~dp0Godot.exe"
if not exist "%G%" set "G=C:\Program Files\Godot\Godot.exe.exe"
if not exist "%G%" (
  echo Godot is missing. Put Godot.exe into this folder, or use the zip "WindChimeGame_with_Godot".
  pause
  exit /b 1
)
start "" "%G%" --path "%~dp0." --fullscreen
