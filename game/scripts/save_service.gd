class_name SaveService
extends RefCounted
## 存檔／讀檔（JSON，版本化，原子寫入）。
## 設計原則：只存 id 與數字，不存物件；roster 直接存 entry 的純資料副本。

const VERSION: int = 1
const PATH: String = "user://save_0.json"
const TMP: String = "user://save_0.json.tmp"
const BAK: String = "user://save_0.json.bak"


## 從 GameSession 取出可序列化的快照。
static func snapshot(session: Node) -> Dictionary:
	return {
		"version": VERSION,
		"spirit_stones": int(session.spirit_stones),
		"dao_seeds": _deep(session.dao_seeds),
		"unlocked_dao_bases": _deep(session.unlocked_dao_bases),
		"dao_base_unlock_log": _deep(session.dao_base_unlock_log),
		"rumor": int(session.rumor),
		"expedition_index": int(session.expedition_index),
		"last_return_summary": str(session.last_return_summary),
		"roster": _deep(session.roster),
		"memorial": _deep(session.memorial),
		"heavy_blow_log": _deep(session.heavy_blow_log),
		"duoji_count_total": int(session.duoji_count_total),
		"seen_duoji_prologue": bool(session.seen_duoji_prologue),
		"seen_gaiming_prologue": bool(session.seen_gaiming_prologue),
		"outbound": _deep(session.outbound),
		"inbound": _deep(session.inbound),
		"_recruit_serial": int(session._recruit_serial),
		"recruit_offers": _deep(session.recruit_offers),
		"recruit_seeks_used": int(session.recruit_seeks_used),
	}


## 套用快照到 GameSession（不清空、逐欄覆寫）。
static func restore(session: Node, data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if int(data.get("version", 0)) > VERSION:
		push_error("存檔版本 %d 高於程式 %d，拒絕載入。" % [int(data.get("version", 0)), VERSION])
		return false
	session.spirit_stones = int(data.get("spirit_stones", 40))
	session.dao_seeds = _coerce_seeds(_deep(data.get("dao_seeds", [])))
	session.unlocked_dao_bases = _deep(data.get("unlocked_dao_bases", []))
	session.dao_base_unlock_log = _deep(data.get("dao_base_unlock_log", []))
	session.rumor = int(data.get("rumor", 0))
	session.expedition_index = int(data.get("expedition_index", 0))
	session.last_return_summary = str(data.get("last_return_summary", ""))
	session.roster = _coerce_roster(_deep(data.get("roster", [])))
	session.memorial = _coerce_memorial(_deep(data.get("memorial", [])))
	session.heavy_blow_log = _deep(data.get("heavy_blow_log", []))
	session.duoji_count_total = int(data.get("duoji_count_total", 0))
	session.seen_duoji_prologue = bool(data.get("seen_duoji_prologue", false))
	session.seen_gaiming_prologue = bool(data.get("seen_gaiming_prologue", false))
	session.outbound = _coerce_outbound(_deep(data.get("outbound", {})))
	session.inbound = _coerce_inbound(_deep(data.get("inbound", {})))
	session._recruit_serial = int(data.get("_recruit_serial", 0))
	session.recruit_offers = _coerce_roster(_deep(data.get("recruit_offers", [])))
	session.recruit_seeks_used = int(data.get("recruit_seeks_used", 0))
	return true


## JSON 把所有數字讀成 float。名冊條目逐欄轉回 int／float／bool，
## 否則 `hp == 21` 會變成 `21.0 == 21` 的隱性型別錯誤，且 `==` 比較會失敗。
static func _coerce_roster(rows: Variant) -> Array:
	var out: Array = []
	if not (rows is Array):
		return out
	for r_v in (rows as Array):
		if not (r_v is Dictionary):
			continue
		var r: Dictionary = r_v
		for k in ["col", "row", "max_hp", "hp", "heart_demon", "max_heart_demon",
				"attack_power", "defense", "speed", "expeditions", "battles"]:
			if r.has(k):
				r[k] = int(r[k])
		for k in ["dodge_chance", "crit_chance", "crit_multiplier", "heal_taken_mult"]:
			if r.has(k):
				r[k] = float(r[k])
		for k in ["severely_wounded", "possessed_return", "is_anchor"]:
			if r.has(k):
				r[k] = bool(r[k])
		if r.has("skill_alterations") and not (r["skill_alterations"] is Dictionary):
			r["skill_alterations"] = {}
		out.append(r)
	return out


static func _coerce_memorial(rows: Variant) -> Array:
	var out: Array = []
	if not (rows is Array):
		return out
	for r_v in (rows as Array):
		if not (r_v is Dictionary):
			continue
		var r: Dictionary = r_v
		for k in ["expeditions", "battles"]:
			if r.has(k):
				r[k] = int(r[k])
		if r.has("is_anchor"):
			r["is_anchor"] = bool(r["is_anchor"])
		out.append(r)
	return out


static func _coerce_seeds(rows: Variant) -> Array:
	var out: Array = []
	if not (rows is Array):
		return out
	for r_v in (rows as Array):
		if r_v is Dictionary:
			out.append(r_v)
	return out


## outbound.member_ids 原是 PackedStringArray，JSON 會變成 Array；placements 的 col/row 會變 float。
static func _coerce_outbound(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	var ids: Array = []
	if d.has("member_ids"):
		for v in (d["member_ids"] as Array):
			ids.append(str(v))
	d["member_ids"] = ids
	var placements: Dictionary = {}
	if d.has("placements") and d["placements"] is Dictionary:
		for id_k in (d["placements"] as Dictionary).keys():
			var p_v: Variant = (d["placements"] as Dictionary)[id_k]
			if p_v is Dictionary:
				var p: Dictionary = p_v
				placements[str(id_k)] = {
					"col": int(p.get("col", 0)),
					"row": int(p.get("row", 0)),
				}
	d["placements"] = placements
	return d


## inbound.party_carry 內含每員快照（hp/心魔等）＋ __expedition__。
static func _coerce_inbound(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	if d.has("spirit_stones_run"):
		d["spirit_stones_run"] = int(d["spirit_stones_run"])
	if d.has("party_carry") and d["party_carry"] is Dictionary:
		var carry: Dictionary = d["party_carry"]
		for id_k in carry.keys():
			if str(id_k) == "__expedition__":
				continue
			var s_v: Variant = carry[id_k]
			if s_v is Dictionary:
				var s: Dictionary = s_v
				for k in ["hp", "max_hp", "heart_demon", "max_heart_demon",
						"attack_power", "defense", "speed", "stage_index"]:
					if s.has(k):
						s[k] = int(s[k])
				for k in ["crit_chance"]:
					if s.has(k):
						s[k] = float(s[k])
				for k in ["sacrificed", "voluntary", "was_dead", "possessed"]:
					if s.has(k):
						s[k] = bool(s[k])
		var exp_v: Variant = carry.get("__expedition__", null)
		if exp_v is Dictionary:
			var exp: Dictionary = exp_v
			for k in ["end_turn_hp_regen", "blood_pill_charges_per_battle"]:
				if exp.has(k):
					exp[k] = int(exp[k])
			for k in ["sacrifice_done", "voluntary_offer_used", "voluntary_sacrifice"]:
				if exp.has(k):
					exp[k] = bool(exp[k])
			if exp.has("spirit_stone_mult"):
				exp["spirit_stone_mult"] = float(exp["spirit_stone_mult"])
	return d


## 寫檔：tmp → 舊檔轉 .bak → rename（原子替換）。
static func save(session: Node) -> Error:
	var data := snapshot(session)
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		push_error("存檔開啟失敗：%s" % error_string(FileAccess.get_open_error()))
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if FileAccess.file_exists(PATH):
		var da := DirAccess.open("user://")
		if da != null:
			da.remove(BAK)
			da.rename("save_0.json", "save_0.json.bak")
	var da2 := DirAccess.open("user://")
	if da2 == null:
		return ERR_CANT_OPEN
	return da2.rename("save_0.json.tmp", "save_0.json")


## 讀檔：解析 → 版本檢查 → 遷移 → 驗證；壞檔 fallback 到 .bak。
static func load_save() -> Dictionary:
	var data := _read_json(PATH)
	if data.is_empty():
		data = _read_json(BAK)
		if not data.is_empty():
			push_warning("主存檔損毀，已回退 .bak。")
	if data.is_empty():
		return {}
	var v := int(data.get("version", 0))
	if v > VERSION:
		push_error("存檔版本過新（%d），拒絕載入。" % v)
		return {}
	while v < VERSION:
		data = _migrate(data, v)
		v += 1
	if not _validate(data):
		return {}
	return data


static func has_save() -> bool:
	return FileAccess.file_exists(PATH) or FileAccess.file_exists(BAK)


static func delete_save() -> void:
	var da := DirAccess.open("user://")
	if da != null:
		da.remove("save_0.json")
		da.remove("save_0.json.bak")


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.strip_edges() == "":
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


## 版本遷移；目前只有 v1，預留。
static func _migrate(data: Dictionary, from_version: int) -> Dictionary:
	match from_version:
		_:
			data["version"] = from_version + 1
	return data


## 基本驗證：必要鍵存在且型別合理。
static func _validate(data: Dictionary) -> bool:
	if not data.has("roster") or not (data["roster"] is Array):
		push_error("存檔驗證失敗：roster 缺失。")
		return false
	for e_v in (data["roster"] as Array):
		if not (e_v is Dictionary):
			push_error("存檔驗證失敗：roster 條目非字典。")
			return false
		var e: Dictionary = e_v
		if str(e.get("id", "")) == "":
			push_error("存檔驗證失敗：roster 條目缺 id。")
			return false
	return true


## 深拷貝（JSON 只認 Array/Dictionary/基本型別；此處確保不共用參考）。
static func _deep(v: Variant) -> Variant:
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	return v
