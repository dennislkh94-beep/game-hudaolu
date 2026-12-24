@echo off
rem ============================================================
rem  game-hudaolu - one-click Godot VCS noise cleaner
rem
rem  What this script does:
rem    1. verifies that the current folder is a git work tree
rem    2. records "git status --short" into tools\last-clean-log.txt
rem    3. restores every tracked *.import file to the repo version
rem    4. appends "git diff game\project.godot" to the same log and
rem       reminds you to review it before committing
rem    5. lists untracked *.uid files; it never deletes them
rem
rem  It never touches project.godot, never deletes files, and
rem  never commits or pushes anything.
rem
rem  Usage: double-click, or run tools\clean-godot-noise.bat
rem
rem  IMPORTANT: this file is intentionally pure ASCII. cmd.exe
rem  parses .bat files in the system ANSI codepage (GBK on
rem  Chinese Windows), so a non-ASCII byte outside a quoted echo
rem  can be misread as a command. Chinese notes live in
rem  docs\SETUP.md and in internal\godot-vcs-noise.md.
rem
rem  IMPORTANT: no multi-line parenthesised IF block, no bare
rem  closing parenthesis inside an echo, and no caret-escaped
rem  redirection. Every branch is a goto label, so a branch can
rem  never fall through by accident.
rem ============================================================

setlocal enabledelayedexpansion

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"
set "LOG=%REPO_ROOT%\tools\last-clean-log.txt"
set "GAME_DIR=%REPO_ROOT%\game"
set "PG_DIFF=%TEMP%\gh_clean_pg.diff"
set "IMPORT_TOTAL=0"
set "UID_COUNT=0"
set "PG_BYTES=0"

echo ==============================================
echo  game-hudaolu - Godot VCS noise cleaner
echo ==============================================
echo.

rem ---------- 1. sanity checks ----------
echo [1/5] Checking the repository layout ...
git rev-parse --is-inside-work-tree >nul 2>&1
if errorlevel 1 goto :no_repo
if not exist "%GAME_DIR%\project.godot" goto :no_project
echo       repo  : %REPO_ROOT%
echo       log   : %LOG%
echo.

rem ---------- 2. status before cleanup ----------
echo [2/5] Recording the current git status ...
> "%LOG%" echo === git status --short [before cleanup] ===
>> "%LOG%" echo.
git status --short >> "%LOG%" 2>&1
>> "%LOG%" echo.
echo       saved to the log.
echo.

rem ---------- 3. restore tracked .import files ----------
echo [3/5] Restoring tracked .import files ...
for /f "delims=" %%F in ('git ls-files "*.import"') do set /a IMPORT_TOTAL+=1
echo       tracked .import files: !IMPORT_TOTAL!
git checkout -- "*.import" >nul 2>&1
if errorlevel 1 goto :import_failed
echo       all .import files match the repo version again.
echo.

>> "%LOG%" echo === git status --short [after cleanup] ===
>> "%LOG%" echo.
git status --short >> "%LOG%" 2>&1
>> "%LOG%" echo.

rem ---------- 4. project.godot is reported, never edited ----------
echo [4/5] Checking project.godot ...
git diff -- game/project.godot > "%PG_DIFF%" 2>nul
for %%S in ("%PG_DIFF%") do set "PG_BYTES=%%~zS"
>> "%LOG%" echo === git diff game/project.godot ===
>> "%LOG%" echo.
type "%PG_DIFF%" >> "%LOG%" 2>nul
>> "%LOG%" echo.
if "%PG_BYTES%"=="0" goto :pg_clean
echo       [WARN] project.godot has changes, review the log before committing.
goto :pg_done

:pg_clean
echo       project.godot is unchanged.

:pg_done
echo.

rem ---------- 5. untracked .uid files ----------
echo [5/5] Listing untracked .uid files ...
>> "%LOG%" echo === untracked .uid files ===
>> "%LOG%" echo.
for /f "delims=" %%U in ('git ls-files --others --exclude-standard "*.uid"') do call :show_uid "%%U"
>> "%LOG%" echo.
if "%UID_COUNT%"=="0" goto :uid_none
echo.
echo       [WARN] %UID_COUNT% untracked .uid file(s) listed above.
echo           Nothing was deleted. Decide per file:
echo             keep and commit it  - the .gd file is real
echo             delete it           - the script was renamed
echo                                   or removed earlier
goto :summary

:uid_none
echo       none.

:summary
echo.
echo ==============================================
echo  Result - remaining git status
echo ==============================================
git status --short
echo.
echo  Full log : %LOG%
echo  Nothing was committed, pushed or deleted.
echo.
echo Press any key to close ...
pause >nul
endlocal & exit /b 0


rem ============================================================
rem  subroutine
rem ============================================================

:show_uid
set /a UID_COUNT+=1
echo       %~1
>> "%LOG%" echo %~1
exit /b 0


rem ============================================================
rem  failures
rem ============================================================

:no_repo
echo [X] This folder is not a git work tree:
echo     %REPO_ROOT%
echo.
echo     Clone the repo again, or open the folder that holds .git:
echo       git clone https://github.com/dennislkh94-beep/game-hudaolu.git
echo.
set "EXITCODE=2"
goto :bye

:no_project
echo [X] Cannot find game\project.godot under:
echo     %REPO_ROOT%
echo.
echo     Run this script from inside the repo. The tools folder must
echo     sit next to the game folder.
echo.
set "EXITCODE=3"
goto :bye

:import_failed
echo [X] git checkout failed while restoring .import files.
echo.
echo     Common causes:
echo       - a Godot editor still has the project open; close it
echo       - a file is read-only or locked by another program
echo       - the repo has no commit yet, so there is nothing to restore
echo.
echo     The log written so far is still available:
echo       %LOG%
echo.
set "EXITCODE=4"
goto :bye

:bye
echo Press any key to close ...
pause >nul
endlocal & exit /b %EXITCODE%
