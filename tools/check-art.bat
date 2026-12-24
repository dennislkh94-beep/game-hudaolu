@echo off
rem ============================================================
rem  game-hudaolu - one-click art asset check
rem
rem  IMPORTANT: This file is intentionally pure ASCII.
rem  cmd.exe parses .bat files in the system ANSI codepage (GBK on
rem  Chinese Windows). Any non-ASCII byte outside of a quoted echo
rem  can be misread as a command. Chinese notes live in
rem  docs\SETUP.md and in the art style card.
rem
rem  IMPORTANT 2: never use a multi-line "if ( ... )" block and
rem  never put a bare ")" inside an echo. Every branch is a goto
rem  label. See docs\SETUP.md for the full rule.
rem
rem  Usage:  double-click, or:
rem    tools\check-art.bat                     scan game\assets\art
rem    tools\check-art.bat path\to\dir         scan one folder
rem    tools\check-art.bat path\to\file.png    scan one file
rem    tools\check-art.bat --verbose           also list passing checks
rem    tools\check-art.bat --json              machine readable output
rem
rem  Exit code mirrors the Python tool:
rem    0 = PASS or WARN only, 1 = at least one FAIL, 2 = bad usage
rem ============================================================

setlocal enabledelayedexpansion

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"
set "GAME_DIR=%REPO_ROOT%\game"
set "ART_DIR=%GAME_DIR%\assets\art"
set "CHECKER=%REPO_ROOT%\tools\check_art_asset.py"

echo ==============================================
echo  game-hudaolu - art asset check
echo ==============================================
echo.

rem ---------- sanity: repo layout ----------
if not exist "%GAME_DIR%\project.godot" goto :no_project
if not exist "%CHECKER%" goto :no_checker

rem ---------- 1. locate Python ----------
echo [1/3] Looking for Python 3 ...
set "PY="

call :probe_py py
if not defined PY call :probe_py python
if not defined PY call :probe_py python3
if not defined PY goto :no_python

echo       found: %PY%
echo.

rem ---------- 2. check Pillow ----------
echo [2/3] Checking Pillow ...
"%PY%" -c "import PIL" >nul 2>&1
if errorlevel 1 goto :no_pillow
echo       Pillow present
echo.

rem ---------- 3. run the checker ----------
echo [3/3] Checking art assets ...
if "%~1"=="" echo       target: %ART_DIR%
if not "%~1"=="" echo       target: %~1
echo.

if "%~1"=="" goto :run_default
"%PY%" "%CHECKER%" %* 2>&1
set "CHECK_RC=!errorlevel!"
goto :after_run

:run_default
"%PY%" "%CHECKER%" "%ART_DIR%" 2>&1
set "CHECK_RC=!errorlevel!"

:after_run
echo.
echo ==============================================
if "%CHECK_RC%"=="0" goto :verdict_ok
if "%CHECK_RC%"=="1" goto :verdict_fail
goto :verdict_usage

:verdict_ok
echo  RESULT: PASS or WARN only - safe to import
echo ==============================================
echo.
echo  WARN items are worth a quick look but do not block.
echo.
set "EXITCODE=0"
goto :bye

:verdict_fail
echo  RESULT: at least one FAIL - do NOT import yet
echo ==============================================
echo.
echo  Each FAIL line names the rule and the measured value.
echo  Regenerate the image, or fix the post-process step.
echo  Spec lives in game\assets\art\battle\STYLE_CARD.md
echo.
set "EXITCODE=1"
goto :bye

:verdict_usage
echo  RESULT: checker could not run (exit %CHECK_RC%)
echo ==============================================
echo.
echo  Exit 2 means bad arguments or no image files found.
echo  Check the target path printed above.
echo.
set "EXITCODE=%CHECK_RC%"
goto :bye


rem ============================================================
rem  subroutines
rem ============================================================

:probe_py
where %~1 >nul 2>&1
if errorlevel 1 exit /b 0
for /f "delims=" %%P in ('where %~1 2^>nul') do if not defined PY set "PY=%%P"
exit /b 0


rem ============================================================
rem  failures
rem ============================================================

:no_project
echo [X] Cannot find game\project.godot under:
echo     %REPO_ROOT%
echo.
echo     Run this script from inside the repo, or clone again:
echo       git clone https://github.com/dennislkh94-beep/game-hudaolu.git
echo.
set "EXITCODE=2"
goto :bye

:no_checker
echo [X] Cannot find the checker script:
echo     %CHECKER%
echo.
echo     Update with:  git pull
echo.
set "EXITCODE=2"
goto :bye

:no_python
echo [X] Python 3 not found on PATH.
echo.
echo     Install it with one of these, then double-click again:
echo.
echo       A. PowerShell:
echo            winget install Python.Python.3.12
echo.
echo       B. Download from https://www.python.org/downloads/
echo          and tick "Add python.exe to PATH" during setup.
echo.
set "EXITCODE=3"
goto :bye

:no_pillow
echo [X] Python was found but Pillow is missing:
echo     %PY%
echo.
echo     Install it with:
echo       "%PY%" -m pip install pillow
echo.
set "EXITCODE=4"
goto :bye

:bye
echo Press any key to close ...
pause >nul
endlocal & exit /b %EXITCODE%
