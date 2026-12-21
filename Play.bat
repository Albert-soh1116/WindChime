@echo off
rem Starts the carnival game fullscreen. Esc = title, R = restart round, F11 = window/fullscreen.
rem Uses the Godot.exe in this folder if there is one, or else the installed Godot.
set "G=%~dp0Godot.exe"
if not exist "%G%" set "G=C:\Program Files\Godot\Godot.exe.exe"
if not exist "%G%" (
  echo Godot 4.7 is missing. Only want to play? Download the finished game, it needs no Godot:
  echo https://github.com/Albert-soh1116/WindChime/releases/latest
  echo Want to change the game? Put Godot.exe into this folder and start Play.bat again.
  pause
  exit /b 1
)
rem A fresh download has no prepared pictures and sounds yet (grey screen): prepare them once.
if not exist "%~dp0.godot\imported\" (
  echo First start: preparing pictures and sounds. This takes a few minutes, please wait...
  "%G%" --headless --path "%~dp0." --import
)
start "" "%G%" --path "%~dp0." --fullscreen
