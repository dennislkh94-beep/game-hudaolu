@echo off
rem ============================================================
rem  game-hudaolu - one-click headless test runner
rem
rem  IMPORTANT: This file is intentionally pure ASCII.
rem  cmd.exe parses .bat files in the system ANSI codepage (GBK on
rem  Chinese Windows). Any non-ASCII byte outside of a quoted echo
rem  can be misread as a command. Chinese messages live in
rem  docs\SETUP.md and in the log file written by Godot itself.
rem
rem  Usage:  double-click, or:
rem    tools\run-tests.bat            normal
rem    tools\run-tests.bat --verbose  also print the full Godot
rem                                   command line and raw output
rem ============================================================

setlocal enabledelayedexpansion

set "VERBOSE=0"
if /i "%~1"=="--verbose" set "VERBOSE=1"

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"
set "GAME_DIR=%REPO_ROOT%\game"
set "LOG=%~dp0last-test-log.txt"

> "%LOG%" echo === game-hudaolu test log ===
>> "%LOG%" echo date: %DATE% %TIME%
>> "%LOG%" echo repo: %REPO_ROOT%
>> "%LOG%" echo game: %GAME_DIR%
>> "%LOG%" echo.

echo ==============================================
echo  game-hudaolu - headless tests
echo ==============================================
echo.

rem ---------- sanity: repo layout ----------
if not exist "%GAME_DIR%\project.godot" (
    echo [X] Cannot find game\project.godot under:
    echo     %REPO_ROOT%
    echo.
    echo     Run this script from inside the repo, or clone again:
    echo       git clone https://github.com/dennislkh94-beep/game-hudaolu.git
    echo.
    set "EXITCODE=2"
    goto :bye
)

rem ---------- 1. locate Godot ----------
echo [1/4] Looking for Godot 4.x ...
set "GODOT="

for %%G in (godot.exe godot4.exe) do call :probe_path %%G
if not defined GODOT call :probe_winget
if not defined GODOT call :probe_localappdata
if not defined GODOT goto :no_godot

echo       found: %GODOT%
>> "%LOG%" echo godot: %GODOT%
echo.

rem ---------- 2. import (REQUIRED on a fresh clone) ----------
rem  Without .godot\ the global class cache is missing, so every
rem  class_name (Combatant, SkillData, ...) fails to resolve and
rem  each test dies at parse time. --import builds that cache.
echo [2/4] Preparing project cache - first run may take a minute ...
>> "%LOG%" echo.
>> "%LOG%" echo --- import ---
pushd "%GAME_DIR%"
"%GODOT%" --headless --path . --import >> "%LOG%" 2>&1
set "IMPORT_RC=!errorlevel!"
popd

if not "%IMPORT_RC%"=="0" (
    echo.
    echo [!] Import reported exit code %IMPORT_RC%.
    echo     Continuing anyway - some Godot builds return non-zero
    echo     on import warnings. If tests fail below, check the log:
    echo       %LOG%
) else (
    echo       cache ready
)
echo.

rem ---------- 3. scan tests ----------
echo [3/4] Scanning tests ...
set "TEST_COUNT=0"
set "TEST_LIST="

for /f "delims=" %%T in ('dir /b /o:n "%GAME_DIR%\scripts\headless_*_test.gd" 2^>nul') do call :add_test %%T

if "%TEST_COUNT%"=="0" goto :no_tests

echo       found %TEST_COUNT% suites:
>> "%LOG%" echo.
>> "%LOG%" echo suites: %TEST_COUNT%
for %%T in (%TEST_LIST%) do call :echo_only "        - %%T"
echo.
echo       note: cross-process test is NOT auto-run - needs two phases.
echo             run it manually - see docs\SETUP.md
echo.

rem ---------- 4. run ----------
echo [4/4] Running ...
echo.

set "PASS_COUNT=0"
set "FAIL_COUNT=0"
set "FAILED_NAMES="

for %%T in (%TEST_LIST%) do call :run_one %%T

rem ---------- summary ----------
echo.
echo ==============================================
>> "%LOG%" echo.
>> "%LOG%" echo ==============================================
if "%FAIL_COUNT%"=="0" goto :summary_ok

echo   FAILED: %FAIL_COUNT% of %TEST_COUNT% suites
echo   failed: %FAILED_NAMES%
>> "%LOG%" echo FAILED: %FAIL_COUNT% of %TEST_COUNT% suites
>> "%LOG%" echo failed: %FAILED_NAMES%
echo ==============================================
echo.
echo   full log: %LOG%
echo   re-run with  tools\run-tests.bat --verbose  for raw output
echo.
>> "%LOG%" echo ==============================================
goto :exit_fail

:summary_ok
echo   ALL PASSED: %PASS_COUNT% of %TEST_COUNT% suites
>> "%LOG%" echo ALL PASSED: %PASS_COUNT% of %TEST_COUNT% suites
echo ==============================================
echo.
echo   full log: %LOG%
echo.
>> "%LOG%" echo ==============================================
goto :exit_ok


rem ============================================================
rem  subroutines
rem ============================================================

:probe_path
where %~1 >nul 2>&1
if errorlevel 1 exit /b 0
for /f "delims=" %%P in ('where %~1 2^>nul') do if not defined GODOT set "GODOT=%%P"
exit /b 0

:probe_winget
set "CAND=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
if exist "%CAND%" set "GODOT=%CAND%"
exit /b 0

:probe_localappdata
set "DIR=%LOCALAPPDATA%\Programs\Godot"
if not exist "%DIR%\" exit /b 0
for /f "delims=" %%F in ('dir /b /o-n "%DIR%\Godot_v4*_console.exe" 2^>nul') do if not defined GODOT set "GODOT=%DIR%\%%F"
exit /b 0

:add_test
set /a TEST_COUNT+=1
set "TEST_LIST=!TEST_LIST! %~1"
exit /b 0

:echo_only
echo %~1
>> "%LOG%" echo %~1
exit /b 0

:run_one
set "TEST_NAME=%~n1"
set "OUT=%~dp0_last_run.txt"
set "T0=%TIME%"

echo ----------------------------------------------
echo   running: %TEST_NAME%
>> "%LOG%" echo.
>> "%LOG%" echo ----------------------------------------------
>> "%LOG%" echo running: %TEST_NAME%

rem  --path . is relative to GAME_DIR (we pushd there).
rem  --script takes a res:// path, forward slashes.
pushd "%GAME_DIR%"
"%GODOT%" --headless --path . --script "res://scripts/%~1" > "%OUT%" 2>&1
set "RC=!errorlevel!"
popd

set "T1=%TIME%"

rem  append this suite's raw output to the main log
type "%OUT%" >> "%LOG%"

if "%VERBOSE%"=="1" (
    echo   cmd: "%GODOT%" --headless --path . --script "res://scripts/%~1"
    echo   --- raw output ---
    type "%OUT%"
    echo   --- end raw output ---
)

if "%RC%"=="0" goto :run_one_pass

set /a FAIL_COUNT+=1
set "FAILED_NAMES=%FAILED_NAMES% %TEST_NAME%"
echo   result: FAIL  exit=%RC%  time=%T0% -^> %T1%
>> "%LOG%" echo result: FAIL exit=%RC%
echo   --- output - also in log ---
type "%OUT%"
echo   --- end output ---
goto :run_one_cleanup

:run_one_pass
set /a PASS_COUNT+=1
echo   result: PASS  time=%T0% -^> %T1%
>> "%LOG%" echo result: PASS

:run_one_cleanup
del "%OUT%" >nul 2>&1
exit /b 0


rem ============================================================
rem  exits
rem ============================================================

:no_godot
echo.
echo [X] Godot 4.x console build not found.
echo.
echo     Install it with one of these, then double-click again:
echo.
echo       A. PowerShell:
echo            winget install GodotEngine.GodotEngine
echo.
echo       B. Download from https://godotengine.org/download
echo          and add the folder to your PATH.
echo.
echo     Looking for: godot.exe / godot4.exe on PATH, or the WinGet
echo     install path, or ^%LOCALAPPDATA^%\Programs\Godot
echo.
>> "%LOG%" echo [X] Godot not found
set "EXITCODE=3"
goto :bye

:no_tests
echo.
echo [X] No test files found: game\scripts\headless_*_test.gd
echo.
echo     Check the folder layout, or update with:  git pull
echo.
>> "%LOG%" echo [X] no tests found
set "EXITCODE=4"
goto :bye

:exit_fail
set "EXITCODE=1"
goto :bye

:exit_ok
set "EXITCODE=0"
goto :bye

:bye
echo Press any key to close ...
pause >nul
endlocal & exit /b %EXITCODE%
