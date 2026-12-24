# 心魔錄 · 本機建設與執行

## 你已具備

- **Godot 4.7.2**（WinGet 安裝）  
  - 編輯器：`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe`  
  - 主控台版（跑測試較方便）：同目錄下的 `Godot_v4.7.2-stable_win64_console.exe`  
- 專案路徑：`C:\Users\user\Projects\xinmolu\game`  
- 專案標註相容 Godot **4.3+**（4.7 可直接開啟）

> PATH 裡目前**沒有** `godot` 指令別名；下列指令請用完整路徑，或先自行加入 PATH／捷徑。

為方便複製，可先設變數（PowerShell）：

```powershell
$Godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
$GodotConsole = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
$Project = "C:\Users\user\Projects\xinmolu\game"
```

---

## 用編輯器玩（小鎮 → 戰鬥閉環）

1. 執行 `$Godot`（或開始功能表搜尋 Godot）。
2. **Import** → 選 `C:\Users\user\Projects\xinmolu\game\project.godot`。
3. 開啟後按右上角 **Play（F5）**；主場景為 `scenes/town.tscn`（小鎮 hub）。
4. 小鎮：名冊／鎮魔窟（祭壇）／藥廬／招賢棧／啟程。啟程編隊後進入既有三關戰鬥；結算確認後回城。
5. 戰鬥操作：選技能（注意射程高亮）→「使用」→ 點合法目標；「調息」減心魔；心魔滿會走火（可傷友）。

**道基 F5 捷徑（僅編輯器 debug）**：小鎮標題列右側「試玩捷徑」→ 解鎖銳金／吞刃／厚土／苦汞，備妥靈石與道種，並放入三名重傷材料（試刃／試土／試汞）。不必先打一趟弄重傷。正式驗收仍可走完整奪基閉環。開局重傷的「斷金」也可直接奪銳金。

若要單獨開戰鬥場景：編輯器中開啟 `scenes/battle.tscn` 再 Play 該場景（無出征名單時用預設三人）。

---

## 無畫面邏輯測試

```powershell
& $GodotConsole --headless --path $Project --script res://scripts/headless_combat_test.gd
& $GodotConsole --headless --path $Project --script res://scripts/headless_town_test.gd
```

看到 `ALL_TESTS_PASSED` 即通過。

---

## 試玩抉擇紀錄（JSONL）

手玩（F5）時，Autoload `PlaytestTelemetry` 會把技能／移動／調息／獻祭／走火／關卡勝負寫入：

`user://playtest_events.jsonl`

開第一關時戰鬥日誌會印出**本機絕對路徑**。詳細假說與 KPI 見 [`PLAYTEST_ANALYTICS.md`](PLAYTEST_ANALYTICS.md)。

`--headless` 測試預設**不寫入**。熟悉度可在開打前於遠端除錯器設 `PlaytestTelemetry.familiarity` 為 `first` 或 `familiar`。

分析（收集多名玩家的 jsonl 後）：

```powershell
cd C:\Users\user\Projects\xinmolu
python tools/analyze_playtest.py path\to\playtest_events.jsonl
# 範例資料（驗證腳本用）：
python tools/analyze_playtest.py tools/sample_playtest_events.jsonl
```

腳本會印 `PASS`／`WARN`／`FAIL`。凑滿約 10+ 完整 run 再調參較穩。

---

## 「建設遊戲」建議順序

本專案是**驗證切片**，不是一次做完商業成品。階段驗收清單見 [`DEV_PROGRESS.md`](DEV_PROGRESS.md)（PHASE 0–5）。

每次大改前跑 [`style/CHECKLIST.md`](style/CHECKLIST.md)（先讀 [`STYLE_CHECK.md`](STYLE_CHECK.md) 路由）。  
**調參**：技能／獻祭／心魔／戰死懲罰等，統一看 [`COMBAT_MATH.md`](COMBAT_MATH.md) §0 調參地圖（改表內常數＋對應 `combatant.gd`／`battle_state.gd`／`encounter_data.gd`）。數字不要寫進風格分冊。  
**UI 色／字**：方案 A＋F1 見 [`style/PRESENTATION.md`](style/PRESENTATION.md)；程式入口 `game/scripts/ink_ui.gd`，字體在 `game/fonts/`。

---

## 匯出可執行檔（可選）

1. 編輯器選單 **Project → Export…**  
2. 若尚未下載範本：**Manage Export Templates** 安裝與 4.7 對應的模板。  
3. 新增 **Windows Desktop** 預設，選輸出路徑，**Export Project**。  

切片階段不必急著匯出；F5 執行即可驗證。

---

## 常見問題

- **開啟專案版本提示**：4.3 專案用 4.7 開啟通常可直接升級；若提示轉換，接受即可。  
- **找不到 Godot**：`winget install GodotEngine.GodotEngine`  
- **只改腳本**：存檔後回編輯器，場景會重載；大改可重按 F5。  
- **Cursor GameDev skills**：本機已全域安裝 Godot／router／workflows 等；清單與用法見 [`AGENTS.md`](../AGENTS.md)「全域 GameDev Agent Skills」。

---

## 一鍵測試（不必打任何指令）

**最簡單的用法：雙擊 `tools\run-tests.bat`。**

### 它會做四件事

1. **找 Godot**：依序試 PATH 的 `godot`／`godot4`、WinGet 預設路徑、`%LOCALAPPDATA%\Programs\Godot`
2. **建立專案快取**（第一次較慢，約 1 分鐘）：
   - 這步**不能省**。全新 clone 沒有 `.godot/` 資料夾，Godot 的 class 快取不存在，`Combatant`／`SkillData` 等 `class_name` 全部解析失敗，每套測試一啟動就掛。
   - 腳本會自動跑 `--headless --import` 建好快取。
3. **掃描並執行**：用 `dir /b` 抓 `game/scripts/headless_*_test.gd`，**新增測試會自動納入**
4. **印總表**：`ALL PASSED: 5 of 5 suites` 或失敗清單

### 輸出

- 螢幕：每套的測試名、PASS／FAIL、起訖時間
- **失敗時會把該套的完整 stdout／stderr 直接印在畫面上**，不只看 exit code
- 全部寫入 `tools\last-test-log.txt`（每次覆寫）

### 診斷模式

若某套失敗但看不出原因：

```bat
tools\run-tests.bat --verbose
```

會額外印出**完整的 Godot 命令列**與原始輸出，方便一眼看出是路徑錯、參數錯，還是真的斷言失敗。

### 跨進程測試要手動跑

`game/scripts/xproc_save_test.gd` 是**跨進程存檔測試**，需要兩個階段（先寫檔、再讀檔），**不會被自動掃描納入**（檔名故意不用 `headless_` 前綴）。

要跑它：

```powershell
cd game

# 階段 1：寫檔
& $GodotConsole --headless --path . --script res://scripts/xproc_save_test.gd -- phase=write

# 階段 2：讀檔（新進程）
& $GodotConsole --headless --path . --script res://scripts/xproc_save_test.gd -- phase=read
```

兩個階段都看到 `ALL_TESTS_PASSED` 才算通過。

### 若想同時更新到最新版

雙擊 **`tools\sync.bat`**：先 `git pull --ff-only` 拉最新版，再自動接著跑測試。

它會保護你的工作：
- 有未提交的改動 → **不會**硬拉，會列出改動並教你怎麼處理
- pull 有衝突或網路問題 → 印出說明與解法，不會弄壞你的檔案

### 為甚麼批次檔裡全是英文

`.bat` 檔案由 cmd.exe 用**系統 ANSI 碼頁**（中文 Windows 是 GBK）解析，不是 UTF-8。`chcp 65001` 只影響之後的**輸出**，不影響檔案本身的解析。

所以：只要 `.bat` 裡有任何中文出現在 `echo` 之外的地方（`rem`、變數賦值、`for` 參數），就會被當成指令執行，出現類似：

```
'��時寫入' is not recognized as an internal or external command
```

**解法：`.bat` 全檔只用 ASCII。** 中文說明留在本文件，測試結果由 Godot 自己輸出（Godot 支援 UTF-8，中文正常）。

### 找不到 Godot 怎麼辦

腳本會印出英文提示。最簡單的解法是開 PowerShell 貼上：

```powershell
winget install GodotEngine.GodotEngine
```

裝好後重新雙擊即可。若你用 ZIP 版，把解壓後的資料夾加入 PATH 也能被找到。

### 我還是想手動跑（進階）

```powershell
cd game
& $GodotConsole --headless --path . --import      # 第一次必做
& $GodotConsole --headless --path . --script res://scripts/headless_combat_test.gd
```

看到 `ALL_TESTS_PASSED` 即通過。


---

## 自動測試（GitHub Actions）

**不想每次手動雙擊 `.bat`？push 上 GitHub 就會自動跑。**

workflow 檔：`.github/workflows/tests.yml`，job 名稱 `headless-tests`。

### 甚麼時候會跑

| 事件 | 說明 |
| --- | --- |
| push 到 `main` | 每次 push 自動跑 |
| Pull Request | 開 PR 或往 PR 推新 commit 都跑（PR 頁會顯示綠勾／紅叉） |
| 手動 | repo → **Actions** → 左邊 `Tests` → 右上 **Run workflow** |

同一條分支連續 push 時，舊的那次會自動取消，只跑最新的。

### 它做的事

等同把 `tools\run-tests.bat` 搬到雲上跑，但多了幾層保險：

1. **裝 Godot**：Ubuntu runner 上沒有 Godot，workflow 直接下載官方 release 的 `Godot_v4.7.2-stable_linux.x86_64.zip`，並用官方 `SHA512-SUMS.txt` 的 hash 核對下載檔（防止半截檔或中間被換）。
2. **`--headless --import`**：全新 clone 沒有 `game/.godot/`，`Combatant`／`SkillData` 等 `class_name` 全部解析失敗——這步**不能省**。workflow 會檢查 `.godot/global_script_class_cache.cfg` 有沒有真的生出來，沒有就直接報錯。
3. **跑全部 `game/scripts/headless_*_test.gd`**：用 shell glob 掃描，**新增測試會自動納入，不用改 workflow**。每套分開一個 log group，印出名字、PASS／FAIL 與斷言數。
4. **跨進程存檔測試**：`xproc_save_test.gd` 檔名沒有 `headless_` 前綴，glob 掃不到，所以另外用兩個進程跑（`phase=write` → `phase=read`）。
5. **上傳 artifact**：完整輸出打包成 `test-logs`，保留 30 天。

### 判定標準（比 .bat 更嚴）

任何一套只要符合以下任一條件就算失敗，整個 job 紅叉：

- Godot 的 exit code ≠ 0
- 或者 exit code = 0 但輸出裡**沒有** `ALL_TESTS_PASSED`（防呆：避免腳本提早 `quit(0)` 也被當成通過）

目前基準：**6 套（5 套 headless + 1 套 xproc 兩段式）、113 個斷言**。

### 怎麼看結果

1. 去 repo 的 **Actions** 分頁（`https://github.com/dennislkh94-beep/game-hudaolu/actions`）。
2. 最新那次 push 那行：**綠勾 = 全過**，**紅叉 = 有套掛了**。
3. 紅叉點進去 → 左邊 **`headless-tests`** → 展開紅色的 step：
   - `Run headless test suites` 裡每個 `▶ 測試名` 是一個可折疊的 group，直接看哪個 group 出現 `FAIL`。
   - 最底下的 summary 會列出 `FAILED: <套名>` 與通過的斷言數。
4. 想下載完整原始輸出：同一頁最下面 **Artifacts** → `test-logs`（zip 內每套一個 `.log`，另有 `00-import.log` 與 `xproc_save_test.write/read.log`）。

PR 的話更直接：PR 頁最下面會出現 `headless-tests` 這一項，紅叉時按 **Details** 就跳到上面那個 log 頁。

### 常見紅叉原因

| 現象 | 原因 |
| --- | --- |
| 每套都在 parse 階段掛、說 `Could not find type "Combatant"` | import step 沒成功（`.godot/global_script_class_cache.cfg` 不存在），看 `00-import.log` |
| 只有某套 FAIL | 真的是斷言掛了，看該套的 group 輸出 |
| `xproc_save_test` 只有 phase=read 紅 | 兩段式之間存檔沒寫成功，看 `.write.log` |
| 下載 Godot 失敗／sha512 不符 | GitHub release 網路問題，或 `GODOT_SHA512` 被改錯；re-run job 通常可解 |

### 想升級 Godot 版本

改 `tests.yml` 頂部三個 `env` 值即可，其餘邏輯不用動：

```yaml
GODOT_VERSION: "4.7.2"
GODOT_ZIP: "Godot_v4.7.2-stable_linux.x86_64.zip"
GODOT_SHA512: "<該 zip 在 SHA512-SUMS.txt 裡的 hash>"
```
