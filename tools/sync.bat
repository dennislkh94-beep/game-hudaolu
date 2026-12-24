@echo off
rem ============================================================
rem  game-hudaolu - sync to latest, then run tests
rem
rem  IMPORTANT: This file is intentionally pure ASCII.
rem  cmd.exe parses .bat files in the system ANSI codepage. Any
rem  non-ASCII byte outside a quoted echo can be read as a command.
rem  See docs\SETUP.md for the Chinese explanation.
rem ============================================================

setlocal enabledelayedexpansion

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"

echo ==============================================
echo  game-hudaolu - sync and test
echo ==============================================
echo.

rem ---------- 1. is this a git repo? ----------
if not exist "%REPO_ROOT%\.git\" (
    echo [X] This folder is not a git repository.
    echo.
    echo     If you downloaded a ZIP, clone instead:
    echo       git clone https://github.com/dennislkh94-beep/game-hudaolu.git
    echo.
    echo     Or just run tests without syncing:
    echo       tools\run-tests.bat
    echo.
    pause
    endlocal & exit /b 2
)

rem ---------- 2. is git available? ----------
where git >nul 2>&1
if errorlevel 1 (
    echo [X] git not found.
    echo.
    echo     Install Git for Windows: https://git-scm.com/download/win
    echo     or use GitHub Desktop.
    echo.
    pause
    endlocal & exit /b 2
)

rem ---------- 3. uncommitted changes? do not clobber ----------
set "DIRTY="
for /f "delims=" %%S in ('git status --porcelain 2^>nul') do set "DIRTY=1"

if defined DIRTY (
    echo [!] You have uncommitted local changes. Not syncing, so your
    echo     work is not overwritten.
    echo.
    echo     Current changes:
    git status --short
    echo.
    echo     Options:
    echo       1. keep them   -^> git add -A ^&^& git commit -m "my work"
    echo       2. discard     -^> git checkout -- .
    echo       3. just test   -^> tools\run-tests.bat
    echo.
    pause
    endlocal & exit /b 1
)

rem ---------- 4. remember current revision ----------
for /f "delims=" %%H in ('git rev-parse --short HEAD 2^>nul') do set "BEFORE=%%H"

rem ---------- 5. pull (fast-forward only) ----------
echo [1/2] Pulling latest ...
echo.
git pull --ff-only
set "PULL_RC=%errorlevel%"
echo.

if not "%PULL_RC%"=="0" (
    echo [X] Update failed. Common causes:
    echo.
    echo     A. Local branch diverged from remote (needs a merge)
    echo        -^> use GitHub Desktop, or ask for help
    echo.
    echo     B. No network
    echo        -^> check your connection and retry
    echo.
    echo     C. No permission (private repo, not signed in)
    echo        -^> run: git config --global credential.helper manager
    echo           then retry; a browser login window appears
    echo.
    echo     You can still run the current version:
    echo       tools\run-tests.bat
    echo.
    pause
    endlocal & exit /b 1
)

for /f "delims=" %%H in ('git rev-parse --short HEAD 2^>nul') do set "AFTER=%%H"

if "%BEFORE%"=="%AFTER%" (
    echo       already up to date (%AFTER%)
) else (
    echo       updated: %BEFORE% -^> %AFTER%
)
echo.

rem ---------- 6. run tests ----------
echo [2/2] Running tests ...
echo.
endlocal
call "%~dp0run-tests.bat"
set "TEST_RC=%errorlevel%"
exit /b %TEST_RC%
