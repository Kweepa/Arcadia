@echo off
rem Builds arcadia-remaster.prg from arcadia-remaster.asm and sprites.json.
rem Options are passed on, for example: build.bat --level 10
cd /d "%~dp0"
python build.py %*
if errorlevel 1 (
  pause
  exit /b 1
)
