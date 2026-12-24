extends SceneTree
## 存檔 round-trip 測試：建立 → 存 → 改 → 讀 → 驗證還原。

const SaveServiceScript := preload("res://scripts/save_service.gd")
const GameSessionScript := preload("res://scripts/game_session.gd")


func _init() -> void:
	var failures: int = 0
	# --script 模式下 autoload 不掛 root，直接 new 一份
	var gs: Node = GameSessionScript.new()

	# 從乾淨狀態開始
	SaveServiceScript.delete_save()
	gs.reset_new_game()

	# 造出「有進度」的狀態：解鎖圖鑑、奪基記錄、改命、紀念空位、出征信封
	gs.spirit_stones = 77
	gs.rumor = 3
	gs.expedition_index = 2
	gs.duoji_count_total = 2
	gs.seen_duoji_prologue = true
	gs.dao_seeds = [{"quality": "優"}, {"quality": "常"}, {"quality": "劣"}]
	gs.unlocked_dao_bases = ["銳金", "厚土"]
	gs.dao_base_unlock_log = [{"base": "銳金", "from": "斷金", "expedition": 1}]
	gs.roster[0]["skill_alterations"] = {
		"residual_sting": {
			"dao_base": "銳金", "negative": "自損",
			"positive": "破甲", "source_name": "斷金", "source_id": "ally_sword_wounded",
		}
	}
	gs.roster[0]["heart_demon"] = 55
	gs.roster[0]["expeditions"] = 4
	gs.push_memorial_from_entry({"id": "dead1", "display_name": "亡者", "dao_path": "劍修"}, "duoji")
	gs.outbound = {"member_ids": ["ally_sword"], "placements": {"ally_sword": {"col": 1, "row": 0}}}

	var expected_stones: int = gs.spirit_stones
	var expected_rumor: int = gs.rumor
	var expected_bases: Array = gs.unlocked_dao_bases.duplicate()
	var expected_roster_n: int = gs.roster.size()
	var expected_hd: int = int(gs.roster[0]["heart_demon"])
	var expected_alter: Dictionary = (gs.roster[0]["skill_alterations"] as Dictionary).duplicate(true)
	var expected_memorial_n: int = gs.memorial.size()
	var expected_outbound: Dictionary = gs.outbound.duplicate(true)
	var expected_seeds_n: int = gs.dao_seeds.size()

	# 存
	var err: int = SaveServiceScript.save(gs)
	failures += _expect(err == OK, "save_returns_ok")
	failures += _expect(FileAccess.file_exists("user://save_0.json"), "save_file_exists")

	# 破壞記憶體狀態（模擬重開遊戲）
	gs.reset_new_game()
	failures += _expect(gs.spirit_stones != expected_stones, "state_was_reset")

	# 讀回
	var loaded: Dictionary = SaveServiceScript.load_save()
	failures += _expect(not loaded.is_empty(), "load_returns_data")
	failures += _expect(SaveServiceScript.restore(gs, loaded), "restore_ok")

	# 驗證還原
	failures += _expect(gs.spirit_stones == expected_stones, "stones_restored")
	failures += _expect(gs.rumor == expected_rumor, "rumor_restored")
	failures += _expect(gs.unlocked_dao_bases == expected_bases, "dao_bases_restored")
	failures += _expect(gs.roster.size() == expected_roster_n, "roster_size_restored")
	failures += _expect(int(gs.roster[0]["heart_demon"]) == expected_hd, "heart_demon_restored")
	failures += _expect(gs.memorial.size() == expected_memorial_n, "memorial_restored")
	failures += _expect(gs.dao_seeds.size() == expected_seeds_n, "seeds_restored")
	failures += _expect(gs.outbound == expected_outbound, "outbound_restored")
	failures += _expect(
		(gs.roster[0]["skill_alterations"] as Dictionary) == expected_alter,
		"alterations_restored_deep"
	)

	# 型別檢查：JSON 會把 int 變 float，確認關鍵欄位仍是可用的 int
	failures += _expect(typeof(gs.spirit_stones) == TYPE_INT, "stones_is_int")
	failures += _expect(typeof(gs.roster[0]["heart_demon"]) == TYPE_INT, "heart_demon_is_int")

	# 深拷貝獨立性：改還原後的名冊不應影響 loaded 原資料
	gs.roster[0]["heart_demon"] = 99
	failures += _expect(
		int((loaded["roster"] as Array)[0]["heart_demon"]) == expected_hd,
		"restore_is_deep_copy"
	)

	# 壞檔 fallback：寫入垃圾後應回退 .bak
	SaveServiceScript.save(gs)
	var f := FileAccess.open("user://save_0.json", FileAccess.WRITE)
	if f != null:
		f.store_string("{ this is not json")
		f.close()
	var fallback: Dictionary = SaveServiceScript.load_save()
	failures += _expect(not fallback.is_empty(), "corrupt_falls_back_to_bak")

	# 版本過新：拒絕
	var future := SaveServiceScript.snapshot(gs)
	future["version"] = 999
	var fr := FileAccess.open("user://save_0.json", FileAccess.WRITE)
	if fr != null:
		fr.store_string(JSON.stringify(future))
		fr.close()
	failures += _expect(SaveServiceScript.load_save().is_empty(), "rejects_future_version")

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
