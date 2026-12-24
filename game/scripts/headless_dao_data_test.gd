extends SceneTree
## 驗收測試：新增一個道基只需新增資料檔，不必改程式。
## 作法：執行期寫一個臨時 .tres → reload registry → 驗證全鏈路生效 → 清除。

const GS := preload("res://scripts/game_session.gd")
const TMP_PATH := "res://data/dao_bases/_tmp_accept.tres"

const TMP_TRES := """[gd_resource type="Resource" script_class="DaoBaseResource" format=3]

[ext_resource type="Script" path="res://scripts/data/dao_base_resource.gd" id="1_dao"]

[resource]
script = ExtResource("1_dao")
id = &"tmpaccept"
display_name = "臨時驗收基"
one_liner = "只靠資料檔誕生。"
profession = &"劍修"
innate_deltas = {
"attack_power": 3,
"max_hp": -4
}
innate_hp_policy = "clamp"
innate_title = "臨時·驗收"
innate_summary = "驗收用。"
innate_numbers = "攻擊+3 · 最大生命−4"
innate_growth = "—"
negative_id = &"自損"
positive_pools = {
"attack": ["破甲"]
}
"""


func _init() -> void:
	var fails: int = 0
	# 寫臨時資料檔
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		print("FAIL cannot_write_tmp_tres")
		quit(1)
		return
	f.store_string(TMP_TRES)
	f.close()

	DaoBaseRegistry.reload()

	var gs: Node = GS.new()
	SaveService.delete_save()
	gs.reset_new_game()

	# 1) registry 認得（顯示名與 id 兩種查法）
	fails += _e(DaoBaseRegistry.get_base("臨時驗收基") != null, "new_base_by_display_name")
	fails += _e(DaoBaseRegistry.get_base("tmpaccept") != null, "new_base_by_id")

	# 2) 進入該職業招賢池，且不污染其他職業
	fails += _e("臨時驗收基" in gs.dao_pool_for_path("劍修"), "in_sword_pool")
	fails += _e(not ("臨時驗收基" in gs.dao_pool_for_path("體修")), "not_in_body_pool")

	# 3) 天生被動生效
	var entry := {"attack_power": 5, "max_hp": 20, "hp": 20, "innate_dao_base": "臨時驗收基"}
	gs.apply_innate_passive(entry)
	fails += _e(int(entry["attack_power"]) == 8, "innate_atk")
	fails += _e(int(entry["max_hp"]) == 16, "innate_hp")
	fails += _e(int(entry["hp"]) == 16, "innate_hp_clamped")

	# 4) 改命表可讀
	fails += _e(gs.gaiming_negative("臨時驗收基") == "自損", "negative_from_data")
	fails += _e(gs.gaiming_positives("臨時驗收基", "attack") == ["破甲"], "positives_from_data")
	fails += _e(gs.gaiming_positives("臨時驗收基", "defense").is_empty(), "empty_pool_when_absent")
	fails += _e(gs.has_gaiming_table("臨時驗收基"), "has_gaiming_table")

	# 5) 說明文字來自資料檔
	var info: Dictionary = gs.innate_passive_info("臨時驗收基")
	fails += _e(str(info.get("title", "")) == "臨時·驗收", "innate_info_from_data")

	# 6) 原有 5 基仍然正常（零回歸）
	fails += _e(DaoBaseRegistry.all().size() >= 6, "existing_bases_still_loaded")
	fails += _e(gs.gaiming_negative("銳金") == "自損", "ruijin_unchanged")
	fails += _e(gs.gaiming_positives("苦汞", "heal").size() == 4, "kugong_unchanged")

	# 清理
	DirAccess.remove_absolute(TMP_PATH)
	DaoBaseRegistry.reload()
	SaveService.delete_save()

	if fails == 0:
		print("ALL_TESTS_PASSED")
		quit(0)
	else:
		print("TESTS_FAILED count=%d" % fails)
		quit(1)


func _e(c: bool, n: String) -> int:
	if c:
		print("PASS %s" % n)
		return 0
	print("FAIL %s" % n)
	return 1
