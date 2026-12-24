@echo off
rem ============================================================
rem  game-hudaolu - one-click auto screenshot
rem
rem  IMPORTANT: This file is intentionally pure ASCII.
rem  cmd.exe parses .bat files in the system ANSI codepage (GBK on
rem  Chinese Windows). Any non-ASCII byte outside of a quoted echo
rem  can be misread as a command. Chinese notes live in
rem  docs\SETUP.md and in the report under internal\.
rem
rem  IMPORTANT 2: never use a multi-line "if ( ... )" block and
rem  never put a bare ")" inside an echo. Every branch is a goto
rem  label. See docs\SETUP.md for the full rule.
rem
rem  Usage:  double-click, or:
rem    tools\screenshot.bat              main scene, 120 frames
rem    tools\screenshot.bat 240          wait 240 frames first
rem    tools\screenshot.bat 120 town     named hint in file name
rem    tools\screenshot.bat 120 battle res://scenes/battle.tscn
rem                                     3rd arg overrides the scene
rem
rem  Output: game\screenshots\auto\<hint>_<timestamp>.png
rem ============================================================

setlocal enabledelayedexpansion

set "DELAY=%~1"
if "%DELAY%"=="" set "DELAY=120"
set "HINT=%~2"
if "%HINT%"=="" set "HINT=shot"
set "SCENE=%~3"

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"
set "GAME_DIR=%REPO_ROOT%\game"
set "SHOT_DIR=%GAME_DIR%\screenshots\auto"
set "SCRIPT=res://tools/auto_screenshot.gd"

echo ==============================================
echo  game-hudaolu - auto screenshot
echo ==============================================
echo.

rem ---------- sanity: repo layout ----------
if not exist "%GAME_DIR%\project.godot" goto :no_project

rem ---------- build output file name ----------
rem  %DATE% is locale dependent: on this machine it reads
rem  "Thu 24/12/2026", and the weekday is localised, so token
rem  parsing breaks. Ask PowerShell for a sortable stamp instead
rem  and fall back to %RANDOM% if PowerShell is unavailable.
set "STAMP="
for /f "delims=" %%D in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss" 2^>nul') do set "STAMP=%%D"
if not defined STAMP set "STAMP=unknown_%RANDOM%"
set "OUT_NAME=%HINT%_%STAMP%.png"
set "OUT_ABS=%SHOT_DIR%\%OUT_NAME%"

rem ---------- 1. locate Godot ----------
echo [1/4] Looking for Godot 4.x ...
set "GODOT="

for %%G in (godot.exe godot4.exe) do call :probe_path %%G
if not defined GODOT call :probe_winget
if not defined GODOT call :probe_localappdata
if not defined GODOT goto :no_godot

echo       found: %GODOT%
echo.

rem ---------- 2. prepare cache (required on a fresh clone) ----------
echo [2/4] Preparing project cache - first run may take a minute ...
if exist "%GAME_DIR%\.godot\global_script_class_cache.cfg" goto :cache_ready
echo       cache missing, importing ...
pushd "%GAME_DIR%"
"%GODOT%" --headless --path . --import > "%TEMP%\gh_shot_import.log" 2>&1
set "IMPORT_RC=!errorlevel!"
popd
if not "%IMPORT_RC%"=="0" goto :import_warn
echo       cache ready
goto :after_cache

:cache_ready
echo       cache already present

:after_cache
echo.

rem ---------- 3. make output folder ----------
echo [3/4] Preparing output folder ...
if exist "%SHOT_DIR%\" goto :dir_ready
mkdir "%SHOT_DIR%" >nul 2>&1
if not exist "%SHOT_DIR%\" goto :no_dir
echo       created: %SHOT_DIR%
goto :dir_done

:dir_ready
echo       exists: %SHOT_DIR%

:dir_done
echo.

rem ---------- 4. capture ----------
rem  --fixed-fps keeps frame pacing deterministic; the script itself
rem  decides when to save and calls quit(). No --quit-after here so
rem  the script owns the lifetime and can report a real exit code.
echo [4/4] Capturing ...
echo       delay : %DELAY% frames
echo       output: %OUT_ABS%
if not "%SCENE%"=="" echo       scene : %SCENE%
echo.

set "SCENE_ARG="
if not "%SCENE%"=="" set "SCENE_ARG=--scene %SCENE%"

pushd "%GAME_DIR%"
"%GODOT%" --path . --fixed-fps 60 --script "%SCRIPT%" -- --screenshot --out "%OUT_ABS%" --delay %DELAY% %SCENE_ARG% > "%TEMP%\gh_shot_run.log" 2>&1
set "RUN_RC=!errorlevel!"
popd

echo --- godot output ---
type "%TEMP%\gh_shot_run.log"
echo --- end output ---
echo.

if not "%RUN_RC%"=="0" goto :run_failed
if not exist "%OUT_ABS%" goto :no_file

rem  Echo the size so the operator can judge it without opening it.
for %%S in ("%OUT_ABS%") do set "SHOT_BYTES=%%~zS"
echo [OK] screenshot saved
echo      path : %OUT_ABS%
echo      bytes: %SHOT_BYTES%
echo.

findstr /c:"SCREENSHOT_BLANK" "%TEMP%\gh_shot_run.log" >nul 2>&1
if not errorlevel 1 goto :blank_warn
echo      verdict: not blank
echo.
goto :ok_done

:blank_warn
echo [!] The image looks blank or single-colour. The viewport may not
echo     have been rendered on the GPU. See the log above.
echo.

:ok_done
set "EXITCODE=0"
goto :bye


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

:no_godot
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
echo     install path, or %%LOCALAPPDATA%%\Programs\Godot
echo.
set "EXITCODE=3"
goto :bye

:import_warn
echo [!] Import reported exit code %IMPORT_RC%.
echo     Continuing anyway - some builds return non-zero on import
echo     warnings. If the capture fails, check:
echo       %TEMP%\gh_shot_import.log
echo.
goto :after_cache

:no_dir
echo [X] Cannot create the output folder:
echo     %SHOT_DIR%
echo.
echo     Check permissions on the repo folder.
echo.
set "EXITCODE=4"
goto :bye

:run_failed
echo [X] Godot exited with code %RUN_RC%.
echo.
echo     Full stdout and stderr are printed above. Common causes:
echo       - the script has a parse error  (open it in the editor)
echo       - the project cache is stale    (delete game\.godot\)
echo       - no GPU is available to the process
echo.
set "EXITCODE=1"
goto :bye

:no_file
echo [X] Godot exited with code 0 but no PNG was written:
echo     %OUT_ABS%
echo.
echo     The script may not have been reached. Check the output
echo     printed above for SCREENSHOT_OK or SCREENSHOT_FAIL.
echo.
set "EXITCODE=5"
goto :bye

:bye
echo Press any key to close ...
pause >nul
endlocal & exit /b %EXITCODE%
