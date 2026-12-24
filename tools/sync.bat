@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

rem ============================================================
rem  game-hudaolu · 一鍵同步 + 測試
rem  雙擊即可：先拉最新版，再自動跑測試。
rem ============================================================

cd /d "%~dp0.."
set "REPO_ROOT=%CD%"

echo ==============================================
echo  game-hudaolu · 同步最新版並測試
echo ==============================================
echo.

rem ---- 1. 檢查是否為 git repo ----
if not exist "%REPO_ROOT%\.git\" (
    echo [X] 這個資料夾不是 git 倉庫。
    echo.
    echo     如果你是用 ZIP 下載的，請改用：
    echo       git clone https://github.com/dennislkh94-beep/game-hudaolu.git
    echo.
    echo     或者直接雙擊 tools\run-tests.bat 只跑測試。
    echo.
    pause
    endlocal
    exit /b 2
)

rem ---- 2. 檢查 git 是否可用 ----
where git >nul 2>&1
if errorlevel 1 (
    echo [X] 找不到 git。
    echo.
    echo     請先安裝 Git for Windows：https://git-scm.com/download/win
    echo     或改用 GitHub Desktop。
    echo.
    pause
    endlocal
    exit /b 2
)

rem ---- 3. 檢查有無未提交的改動 ----
set "DIRTY="
for /f "delims=" %%S in ('git status --porcelain 2^>nul') do (
    set "DIRTY=1"
)

if defined DIRTY (
    echo [!] 你有尚未提交的本機改動，為了不覆蓋你的工作，這次不自動更新。
    echo.
    echo     目前改動：
    git status --short
    echo.
    echo     你可以選擇：
    echo       1. 想保留改動  → 先提交：git add -A ^&^& git commit -m "我的修改"
    echo       2. 想丟棄改動  → git checkout -- .
    echo       3. 只想跑測試  → 直接雙擊 tools\run-tests.bat
    echo.
    pause
    endlocal
    exit /b 1
)

rem ---- 4. 記下更新前的版本 ----
for /f "delims=" %%H in ('git rev-parse --short HEAD 2^>nul') do set "BEFORE=%%H"

rem ---- 5. git pull（只接受快進，避免產生合併提交）----
echo [1/2] 拉取最新版 ...
echo.
git pull --ff-only
set "PULL_RC=%errorlevel%"
echo.

if not "%PULL_RC%"=="0" (
    echo [X] 更新失敗。常見原因與解法：
    echo.
    echo     A. 本機分支與遠端分岔（需要合併）
    echo        → 進階用法，建議改用 GitHub Desktop 處理
    echo.
    echo     B. 沒有網路
    echo        → 檢查連線後再試
    echo.
    echo     C. 沒有權限（private repo 且未登入）
    echo        → 執行：git config --global credential.helper manager
    echo          再重試一次，會彈出瀏覽器登入
    echo.
    echo     你仍可直接雙擊 tools\run-tests.bat 跑現有版本。
    echo.
    pause
    endlocal
    exit /b 1
)

for /f "delims=" %%H in ('git rev-parse --short HEAD 2^>nul') do set "AFTER=%%H"

if "%BEFORE%"=="%AFTER%" (
    echo     已是最新版（%AFTER%），沒有新內容。
) else (
    echo     已更新：%BEFORE% → %AFTER%
)
echo.

rem ---- 6. 接著跑測試 ----
echo [2/2] 開始跑測試 ...
echo.
endlocal
call "%~dp0run-tests.bat"
set "TEST_RC=%errorlevel%"
exit /b %TEST_RC%
