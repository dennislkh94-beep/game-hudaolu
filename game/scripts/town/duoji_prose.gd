extends RefCounted
class_name DuojiProse
## 奪基「三拍」（其人／落墨／合卷）文案。
## 純函式：只依賴傳入的角色資料，不碰 UI 狀態。
## 自 town_hub.gd 抽出（R1 拆檔）；行為與原文逐字相同。


static func beat_heading(beat: int) -> String:
	match beat:
		1:
			return "其人"
		2:
			return "落墨"
		_:
			return "合卷"


static func is_anchor_special(e: Dictionary) -> bool:
	## 有專稿的錨點（目前：斷金）；其餘錨點／寄居者走模板
	return GameSession.anchor_key_of(e) == "duanjin"


static func is_duanjin(e: Dictionary) -> bool:
	return is_anchor_special(e)


static func prose_for_beat(beat: int, e: Dictionary, prev: Dictionary) -> String:
	if is_anchor_special(e):
		match beat:
			1:
				return prose_duanjin_person(e, prev)
			2:
				return prose_duanjin_ink(e, prev)
			_:
				return prose_duanjin_seal(e, prev)
	match beat:
		1:
			return prose_generic_person(e, prev)
		2:
			return prose_generic_ink(e, prev)
		_:
			return prose_generic_seal(e, prev)


static func prose_generic_person(e: Dictionary, prev: Dictionary) -> String:
	var name_v := str(prev.get("name", e.get("display_name", "")))
	var dao := str(e.get("dao_path", ""))
	var innate := str(e.get("innate_dao_base", prev.get("dao_base", "？")))
	var origin := str(e.get("origin_line", "")).strip_edges()
	if origin.is_empty():
		if str(e.get("origin", "")) == "recruit" or str(e.get("id", "")).begins_with("recruit_"):
			origin = "求訪那日進棧，簽下名冊。"
		else:
			origin = "編入名冊已久，來由未詳。"
	return (
		"%s，%s修士。\n"
		+ "身內天生一枚「%s」。\n"
		+ "%s"
	) % [name_v, dao, innate, origin]


static func prose_generic_ink(e: Dictionary, prev: Dictionary) -> String:
	var name_v := str(prev.get("name", e.get("display_name", "")))
	var trips := int(e.get("expeditions", 0))
	var battles := int(e.get("battles", 0))
	var marks: PackedStringArray = PackedStringArray()
	if bool(e.get("severely_wounded", false)):
		marks.append("體殘")
	if bool(e.get("possessed_return", false)):
		marks.append("入魔未淨")
	var mark_s := "、".join(marks) if not marks.is_empty() else "尚可站立"
	var body := ""
	if trips <= 0 and battles <= 0:
		body = "名冊上有名，卻幾乎未出過鎮門。壇上記他：%s。" % mark_s
	elif trips <= 0:
		body = "未隨隊出征，卻已歷 %d 場爭鬥。壇上記他：%s。" % [battles, mark_s]
	else:
		body = "隨隊出征 %d 次，歷 %d 場。壇上記他：%s。" % [trips, battles, mark_s]
	return "落墨記往。\n%s\n護道錄要的不是姓名，是這枚尚未被抽離的道。\n（「%s」靜立。）" % [
		body,
		name_v,
	]


static func prose_generic_seal(e: Dictionary, prev: Dictionary) -> String:
	var name_v := str(prev.get("name", e.get("display_name", "")))
	var dao_base := str(prev.get("dao_base", e.get("innate_dao_base", "")))
	var already := not bool(prev.get("gain_unlock", false))
	var quality := str(prev.get("quality", ""))
	var outcome := (
		"卷上早已有「%s」。再奪只餘道種（%s），道基不再新錄。"
		% [dao_base, quality]
		if already
		else "護道錄將新錄「%s」，並結成道種（%s）。" % [dao_base, quality]
	)
	return (
		"合卷。\n"
		+ "肉身記作飛升，元靈稱作解脫——實際上是抽空。\n"
		+ "%s\n"
		+ "「%s」再不歸鎮。流言會漲。\n"
		+ "他喉間似有未散的掙扎。你聽得見，也可以當沒聽見。"
	) % [outcome, name_v]


static func prose_duanjin_person(e: Dictionary, prev: Dictionary) -> String:
	var innate := str(e.get("innate_dao_base", prev.get("dao_base", "劍心")))
	return (
		"斷金，劍修。\n"
		+ "身內天生一枚「%s」。\n"
		+ "魔窟救回，與棄徒同住於鎮。"
	) % innate


static func prose_duanjin_ink(_e: Dictionary, _prev: Dictionary) -> String:
	return (
		"落墨記往。\n"
		+ "同出魔窟一場；鎮內共處數日。\n"
		+ "他傷未癒，卻仍肯立於你側。\n"
		+ "（斷金未言，目光卻始終落在祭壇上。）"
	)


static func prose_duanjin_seal(e: Dictionary, prev: Dictionary) -> String:
	var dao_base := str(prev.get("dao_base", e.get("innate_dao_base", "劍心")))
	var already := not bool(prev.get("gain_unlock", false))
	var quality := str(prev.get("quality", ""))
	var unlock_line := (
		"卷上舊痕再染，只餘道種（%s）。" % quality
		if already
		else "護道錄新錄「%s」，道種入庫（%s）。" % [dao_base, quality]
	)
	return (
		"合卷。\n"
		+ "肉身記作飛升，元靈稱作解脫——實際上是抽空。\n"
		+ "%s\n"
		+ "斷金再不歸鎮。鎮上會多一句說不清的閒話。\n"
		+ "他喉間似有未散的掙扎。你聽得見，也可以當沒聽見。"
	) % unlock_line
