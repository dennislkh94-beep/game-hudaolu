extends SceneTree
## 跨進程存檔測試：phase=write 存檔後退出；phase=read 新進程讀回驗證。
## 用 OS.get_cmdline_user_args() 傳 phase。

const SaveServiceScript := preload("res://scripts/save_service.gd")
const GameSessionScript := preload("res://scripts/game_session.gd")

const EXPECTED_STONES := 137
const EXPECTED_RUMOR := 5
const EXPECTED_HD := 63


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var phase: String = "write"
	for a in args:
		if a.begins_with("phase="):
			phase = a.substr(6)

	if phase == "write":
		_do_write()
	else:
		_do_read()


func _do_write() -> void:
	var gs: Node = GameSessionScript.new()
	SaveServiceScript.delete_save()
	gs.reset_new_game()
	gs.spirit_stones = EXPECTED_STONES
	gs.rumor = EXPECTED_RUMOR
	gs.unlocked_dao_bases = ["銳金", "吞刃", "厚土", "苦汞"]
	gs.dao_seeds = [{"quality": "優"}, {"quality": "常"}]
	gs.roster[0]["heart_demon"] = EXPECTED_HD
	gs.roster[0]["skill_alterations"] = {
		"residual_sting": {"dao_base": "銳金", "negative": "自損", "positive": "破甲",
			"source_name": "斷金", "source_id": "ally_sword_wounded"}
	}
	gs.push_memorial_from_entry({"id": "m1", "display_name": "亡者甲", "dao_path": "劍修"}, "sacrifice")
	var err: int = SaveServiceScript.save(gs)
	print("WRITE_ERR=%d" % err)
	print("WRITE_ROSTER=%d" % gs.roster.size())
	quit(0 if err == OK else 1)


func _do_read() -> void:
	var failures: int = 0
	var gs: Node = GameSessionScript.new()
	# 不呼叫 reset_new_game：模擬「新進程，記憶體是空的」
	var loaded: Dictionary = SaveServiceScript.load_save()
	failures += _expect(not loaded.is_empty(), "cross_process_load")
	if loaded.is_empty():
		print("TESTS_FAILED count=%d" % failures)
		quit(1)
		return
	failures += _expect(SaveServiceScript.restore(gs, loaded), "cross_process_restore")
	failures += _expect(gs.spirit_stones == EXPECTED_STONES, "cross_stones")
	failures += _expect(gs.rumor == EXPECTED_RUMOR, "cross_rumor")
	failures += _expect(gs.unlocked_dao_bases.size() == 4, "cross_dao_bases")
	failures += _expect(int(gs.roster[0]["heart_demon"]) == EXPECTED_HD, "cross_heart_demon")
	failures += _expect(gs.memorial.size() == 1, "cross_memorial")
	failures += _expect(
		str((gs.roster[0]["skill_alterations"] as Dictionary).get("residual_sting", {}).get("source_name", "")) == "斷金",
		"cross_alteration_source"
	)
	# 名冊仍可正常操作（存檔還原後遊戲能繼續）
	var idx: int = gs.roster_index("ally_sword")
	failures += _expect(idx >= 0, "cross_roster_usable")
	var entry: Dictionary = gs.roster[idx]
	failures += _expect(int(entry["hp"]) > 0, "cross_entry_hp_valid")

	SaveServiceScript.delete_save()
	if failures == 0:
		print("ALL_TESTS_PASSED")
		quit(0)
	else:
		print("TESTS_FAILED count=%d" % failures)
		quit(1)


func _expect(cond: bool, name: String) -> int:
	if cond:
		print("PASS %s" % name)
		return 0
	print("FAIL %s" % name)
	return 1
