@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

rem ============================================================
rem  game-hudaolu · 一鍵跑完 headless 測試
rem  用法：雙擊本檔即可，不必打任何指令。
rem  輸出同時寫入 tools\last-test-log.txt
rem ============================================================

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"
set "GAME_DIR=%REPO_ROOT%\game"
set "LOG=%~dp0last-test-log.txt"

> "%LOG%" echo === game-hudaolu 測試紀錄 ===
>> "%LOG%" echo 時間：%DATE% %TIME%
>> "%LOG%" echo 專案：%GAME_DIR%
>> "%LOG%" echo.

echo ==============================================
echo  game-hudaolu · 一鍵測試
echo ==============================================
echo.

rem ---------- 1. 找 Godot ----------
echo [1/3] 尋找 Godot 4.7.2 ...
set "GODOT="

rem 1a. PATH 裡的 godot / godot4
for %%G in (godot.exe godot4.exe) do call :probe_path %%G

rem 1b. WinGet 預設路徑
if not defined GODOT call :probe_winget

rem 1c. %LOCALAPPDATA%\Programs\Godot\
if not defined GODOT call :probe_localappdata

if not defined GODOT goto :no_godot

echo       找到：!GODOT!
>> "%LOG%" echo Godot: !GODOT!
echo.

rem ---------- 2. 掃描測試檔 ----------
echo [2/3] 掃描測試 ...
set "TEST_COUNT=0"
set "TEST_LIST="

for /f "delims=" %%T in ('dir /b /o:n "%GAME_DIR%\scripts\headless_*_test.gd" 2^>nul') do call :add_test %%T

if "%TEST_COUNT%"=="0" goto :no_tests

echo       找到 %TEST_COUNT% 套測試：
>> "%LOG%" echo 測試套數：%TEST_COUNT%
for %%T in (%TEST_LIST%) do call :echo_only "        - %%T"
echo.

rem ---------- 3. 逐套執行 ----------
echo [3/3] 開始執行 ...
echo.

set "PASS_COUNT=0"
set "FAIL_COUNT=0"
set "FAILED_NAMES="

for %%T in (%TEST_LIST%) do call :run_one %%T

rem ---------- 總表 ----------
echo.
echo ==============================================
>> "%LOG%" echo.
>> "%LOG%" echo ==============================================
if "%FAIL_COUNT%"=="0" goto :summary_ok

echo   %FAIL_COUNT% 套失敗（共 %TEST_COUNT% 套）
echo   失敗清單：%FAILED_NAMES%
>> "%LOG%" echo %FAIL_COUNT% 套失敗（共 %TEST_COUNT% 套）
>> "%LOG%" echo 失敗清單：%FAILED_NAMES%
echo ==============================================
echo.
echo   完整紀錄：%LOG%
echo.
>> "%LOG%" echo ==============================================
goto :exit_fail

:summary_ok
echo   全部通過：%PASS_COUNT% 套全過
>> "%LOG%" echo 全部通過：%PASS_COUNT% 套全過
echo ==============================================
echo.
echo   完整紀錄：%LOG%
echo.
>> "%LOG%" echo ==============================================
goto :exit_ok


rem ============================================================
rem  子程序
rem ============================================================

:probe_path
rem %1 = 執行檔名；找到就設 GODOT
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
set "T0=%TIME%"
echo ----------------------------------------------
echo   執行：%TEST_NAME%
>> "%LOG%" echo.
>> "%LOG%" echo ----------------------------------------------
>> "%LOG%" echo 執行：%TEST_NAME%

pushd "%GAME_DIR%"
"!GODOT!" --headless --path . --script "res://scripts/%~1" >> "%LOG%" 2>&1
set "RC=!errorlevel!"
popd

set "T1=%TIME%"

if "%RC%"=="0" goto :run_one_pass
set /a FAIL_COUNT+=1
set "FAILED_NAMES=%FAILED_NAMES% %TEST_NAME%"
echo   結果：FAIL（exit %RC%）
>> "%LOG%" echo 結果：FAIL（exit %RC%）
goto :run_one_time

:run_one_pass
set /a PASS_COUNT+=1
echo   結果：PASS
>> "%LOG%" echo 結果：PASS

:run_one_time
echo   起訖：%T0% → %T1%
>> "%LOG%" echo 起訖：%T0% → %T1%
exit /b 0


rem ============================================================
rem  離開點
rem ============================================================

:no_godot
echo.
echo [X] 找不到 Godot 4.7.2（console 版）。
echo.
echo     請用以下任一方式安裝後再試：
echo.
echo      方法一（推薦）— 開啟 PowerShell 貼上：
echo         winget install GodotEngine.GodotEngine
echo.
echo      方法二 — 到 https://godotengine.org/download
echo              下載 Godot 4.7.2 Windows 版，解壓後把資料夾加入 PATH。
echo.
echo     裝好後重新雙擊本檔即可。
echo.
>> "%LOG%" echo [X] 找不到 Godot
set "EXITCODE=2"
goto :bye

:no_tests
echo.
echo [X] 找不到任何測試檔（scripts\headless_*_test.gd）。
echo.
echo     請確認資料夾結構正確，或先更新到最新版。
echo.
>> "%LOG%" echo [X] 找不到測試檔
set "EXITCODE=3"
goto :bye

:exit_fail
set "EXITCODE=1"
goto :bye

:exit_ok
set "EXITCODE=0"
goto :bye

:bye
echo 按任意鍵關閉視窗 ...
pause >nul
endlocal & exit /b %EXITCODE%
