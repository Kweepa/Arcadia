@echo off
rem Builds arcadia-plus.prg from arcadia-plus.asm and sprites.json.
rem Options are passed on, for example: build.bat --level 10
cd /d "%~dp0"
python build.py %*
if errorlevel 1 (
  pause
  exit /b 1
)
