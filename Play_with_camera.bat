@echo off
rem Real slingshot mode: opens the camera window first. Press G there to open the game.
python "%~dp0camera_sling\sling_camera.py"
if errorlevel 1 pause
