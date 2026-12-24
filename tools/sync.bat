@echo off
rem ============================================================
rem  game-hudaolu - sync to latest, then run tests
rem
rem  IMPORTANT: This file is intentionally pure ASCII.
rem  cmd.exe parses .bat in the system ANSI codepage. Any non-ASCII
rem  byte outside a quoted echo can be read as a command.
rem  See docs\SETUP.md for the Chinese explanation.
rem
rem  IMPORTANT 2: inside an "if ( ... )" or "for ( ... )" block,
rem  a literal ")" in an echo closes the block early, and every line
rem  after it runs unconditionally. Never put a bare "(" or ")" in
rem  an echo that lives inside a block. Use "-" or ":" instead.
rem ============================================================

setlocal enabledelayedexpansion

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"

echo ==============================================
echo  game-hudaolu - sync and test
echo ==============================================
echo.

rem ---------- 1. is this a git repo? ----------
if not exist "%REPO_ROOT%\.git\" goto :not_a_repo

rem ---------- 2. is git available? ----------
where git >nul 2>&1
if errorlevel 1 goto :no_git

rem ---------- 3. uncommitted changes? ----------
rem  Checked BEFORE pulling. git pull --ff-only also refuses when
rem  local files would be overwritten, but detecting it up front
rem  lets us give a precise message instead of guessing.
set "DIRTY="
for /f "delims=" %%S in ('git status --porcelain 2^>nul') do set "DIRTY=1"
if defined DIRTY goto :dirty_tree

rem ---------- 4. remember current revision ----------
set "BEFORE="
for /f "delims=" %%H in ('git rev-parse --short HEAD 2^>nul') do set "BEFORE=%%H"

rem ---------- 5. pull ----------
rem  Redirect to a log file, then read errorlevel on its OWN line,
rem  outside every if/for block. Inside a block, %errorlevel% is
rem  expanded when the block is parsed, so it holds a stale value.
echo [1/2] Pulling latest ...
echo.
set "PULL_LOG=%TEMP%\gh_pull.log"
git pull --ff-only > "%PULL_LOG%" 2>&1
set "PULL_RC=%errorlevel%"

type "%PULL_LOG%"
echo.

if not "%PULL_RC%"=="0" goto :pull_failed

set "AFTER="
for /f "delims=" %%H in ('git rev-parse --short HEAD 2^>nul') do set "AFTER=%%H"

if "%BEFORE%"=="%AFTER%" goto :pull_same
echo       updated: %BEFORE% -^> %AFTER%
goto :pull_done

:pull_same
echo       already up to date - %AFTER%

:pull_done
echo.

rem ---------- 6. run tests ----------
echo [2/2] Running tests ...
echo.
endlocal
call "%~dp0run-tests.bat"
set "TEST_RC=%errorlevel%"
exit /b %TEST_RC%


rem ============================================================
rem  exits - every message block is a label, never an if-block,
rem  so no echo can accidentally close a block with a ")".
rem ============================================================

:not_a_repo
echo [X] This folder is not a git repository.
echo.
echo     If you downloaded a ZIP, clone instead:
echo       git clone https://github.com/dennislkh94-beep/game-hudaolu.git
echo.
echo     Or run tests without syncing:
echo       tools\run-tests.bat
echo.
goto :bye_fail

:no_git
echo [X] git not found.
echo.
echo     Install Git for Windows: https://git-scm.com/download/win
echo     or use GitHub Desktop.
echo.
goto :bye_fail

:dirty_tree
echo [!] You have uncommitted local changes, so this script will not
echo     pull - that would risk overwriting your work.
echo.
echo     Current changes:
git status --short
echo.
echo     Pick one:
echo       1. keep them  -  git add -A ^&^& git commit -m "my work"
echo       2. discard    -  git checkout -- .
echo       3. just test  -  tools\run-tests.bat
echo.
goto :bye_fail

:pull_failed
rem  Distinguish the predictable case from real trouble.
rem  git pull --ff-only also fails when local changes would be
rem  overwritten; we checked for that above, but a file could have
rem  appeared between the check and the pull.
findstr /i /c:"local changes" /c:"would be overwritten" /c:"Please commit" /c:"Please stash" "%PULL_LOG%" >nul 2>&1
if not errorlevel 1 goto :pull_blocked_by_local

echo [X] git pull failed - exit %PULL_RC%
echo.
echo     Raw output is above. Diagnosing:

rem  Is a remote configured at all?
set "HAS_REMOTE="
for /f "delims=" %%R in ('git remote 2^>nul') do set "HAS_REMOTE=1"

if not defined HAS_REMOTE goto :diag_no_remote

rem  Can we reach it?
echo       checking remote reachability ...
git ls-remote --exit-code origin >nul 2>&1
if errorlevel 1 goto :diag_unreachable

goto :diag_diverged

:diag_no_remote
echo       cause: no git remote is configured.
echo.
echo     Fix:
echo       git remote add origin https://github.com/dennislkh94-beep/game-hudaolu.git
echo.
goto :bye_fail

:diag_unreachable
echo       cause: the remote is configured but cannot be reached.
echo              Usually a network problem, or you are not signed in
echo              to a private repository.
echo.
echo     Fix:
echo       - check your internet connection
echo       - for a private repo, sign in once:
echo           git config --global credential.helper manager
echo         then run this script again; a browser login appears
echo.
goto :bye_fail

:diag_diverged
echo       cause: the remote is reachable, so this is a branch problem
echo              - local and remote history have diverged.
echo.
echo     Fix:
echo       - use GitHub Desktop to resolve it, or
echo       - ask for help before running any git command that rewrites
echo         history
echo.
echo     You can still run the current version:
echo       tools\run-tests.bat
echo.
goto :bye_fail

:pull_blocked_by_local
echo [!] Pull blocked: your local changes would be overwritten.
echo.
echo     Pick one:
echo       1. keep them  -  git add -A ^&^& git commit -m "my work"
echo       2. discard    -  git checkout -- .
echo       3. just test  -  tools\run-tests.bat
echo.
goto :bye_fail

:bye_fail
echo Press any key to close ...
pause >nul
endlocal & exit /b 1
