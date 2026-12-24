extends SceneTree
## 自動截圖工具：以 `--script` 掛載，載入主場景、等待指定幀數、截圖後退出。
##
## 完全不修改 project.godot。正常執行遊戲（F5 或直接啟動）不會載入本檔。
##
## 用法：
##   godot --path game --fixed-fps 60 -- \
##       --screenshot --out res://screenshots/auto/shot.png --delay 120
##
## 參數（皆位於 `--` 之後，由 OS.get_cmdline_user_args() 讀取）：
##   --screenshot        啟用本工具；缺少時立即退出，避免誤觸
##   --out <path>        PNG 輸出路徑；相對路徑以專案根目錄為基準
##                       預設 res://screenshots/auto/auto.png
##   --delay <frames>    開始截圖前等待的渲染幀數（預設 120）
##   --scene <res path>  覆寫要載入的場景；預設用 application/run/main_scene
##
## 截圖時機依官方文件：Viewport.get_texture() 明言太早取用會得到全黑或
## 過期畫面，必須 await RenderingServer.frame_post_draw 之後再讀。

const DEFAULT_OUT := "res://screenshots/auto/auto.png"
const DEFAULT_DELAY := 120

var _finished := false


func _initialize() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if not user_args.has("--screenshot"):
		quit(0)
		return
	_run(user_args)


func _run(user_args: PackedStringArray) -> void:
	# headless 使用 dummy renderer，永遠不會發出 frame_post_draw，
	# await 會永久掛住。先擋掉，讓失敗快速且訊息明確。
	if DisplayServer.get_name() == "headless":
		_fail("headless mode cannot capture a rendered frame; run without --headless")
		return

	var out_path: String = _arg_value(user_args, "--out", DEFAULT_OUT)
	var delay: int = int(_arg_value(user_args, "--delay", str(DEFAULT_DELAY)))
	var scene_path: String = _arg_value(user_args, "--scene", "")
	if delay < 1:
		delay = 1

	if scene_path.is_empty():
		scene_path = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		_fail("main scene not found: %s" % scene_path)
		return

	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		_fail("cannot load scene: %s" % scene_path)
		return

	var instance: Node = packed.instantiate()
	if instance == null:
		_fail("cannot instantiate scene: %s" % scene_path)
		return
	root.add_child(instance)
	current_scene = instance

	var abs_path: String = _to_absolute(out_path)
	print("[auto_screenshot] scene=%s target=%s delay=%d" % [scene_path, abs_path, delay])

	# 看門狗：若渲染迴圈意外停擺，最多等 120 秒就報錯退出，
	# 不讓批次腳本永久卡住。
	_watchdog(120.0)

	# 先讓場景完成 _ready 與第一次版面配置。
	await process_frame
	await process_frame

	for i in range(delay):
		await process_frame

	# 關鍵：等這一幀真正繪製完成，否則 viewport 貼圖可能是全黑或舊畫面。
	await RenderingServer.frame_post_draw

	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("viewport texture is empty")
		return

	var dir: String = abs_path.get_base_dir()
	if not dir.is_empty():
		var mk_err: int = DirAccess.make_dir_recursive_absolute(dir)
		if mk_err != OK:
			_fail("cannot create directory %s (err %d)" % [dir, mk_err])
			return

	var save_err: int = image.save_png(abs_path)
	if save_err != OK:
		_fail("save_png failed for %s (err %d)" % [abs_path, save_err])
		return

	var size_bytes: int = 0
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f != null:
		size_bytes = f.get_length()
		f.close()

	var verdict: Dictionary = _inspect(image)
	print("[auto_screenshot] SCREENSHOT_OK path=%s size=%dx%d bytes=%d" % [
		abs_path, image.get_width(), image.get_height(), size_bytes,
	])
	print("[auto_screenshot] pixels distinct=%d mean_luma=%.1f verdict=%s" % [
		verdict["distinct"], verdict["mean_luma"], verdict["verdict"],
	])

	if verdict["verdict"] == "blank":
		printerr("[auto_screenshot] SCREENSHOT_BLANK 畫面近乎單色，可能沒有 GPU 渲染")
		_finished = true
		quit(2)
		return
	_finished = true
	quit(0)


## 取樣判斷畫面是否全黑或近乎單色，讓工作員不必肉眼確認。
func _inspect(image: Image) -> Dictionary:
	var w: int = image.get_width()
	var h: int = image.get_height()
	var step_x: int = maxi(1, int(w / 32.0))
	var step_y: int = maxi(1, int(h / 32.0))
	var seen: Dictionary = {}
	var luma_sum: float = 0.0
	var samples: int = 0
	var x: int = 0
	while x < w:
		var y: int = 0
		while y < h:
			var c: Color = image.get_pixel(x, y)
			seen[c.to_rgba32()] = true
			luma_sum += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			samples += 1
			y += step_y
		x += step_x
	var mean_luma: float = 0.0
	if samples > 0:
		mean_luma = (luma_sum / float(samples)) * 100.0
	var verdict: String = "ok"
	if seen.size() <= 1 or mean_luma < 1.0:
		verdict = "blank"
	return {"distinct": seen.size(), "mean_luma": mean_luma, "verdict": verdict}


func _fail(reason: String) -> void:
	_finished = true
	printerr("[auto_screenshot] SCREENSHOT_FAIL %s" % reason)
	quit(1)


## 若渲染迴圈卡住（例如誤加 --headless），在時限後強制結束並回報，
## 避免批次腳本無限等待。
func _watchdog(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	if _finished:
		return
	printerr("[auto_screenshot] SCREENSHOT_FAIL timed out after %.0f s - the render loop produced no frame" % seconds)
	quit(3)


## 取 `--key value` 或 `--key=value` 形式的值；找不到時回傳 fallback。
func _arg_value(user_args: PackedStringArray, key: String, fallback: String) -> String:
	for i in range(user_args.size()):
		var a: String = user_args[i]
		if a == key:
			if i + 1 < user_args.size():
				return user_args[i + 1]
			return fallback
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return fallback


## res:// 與 user:// 交給 Godot 解析；其餘視為相對專案根目錄。
func _to_absolute(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path.simplify_path()
	return ProjectSettings.globalize_path("res://").path_join(path).simplify_path()
