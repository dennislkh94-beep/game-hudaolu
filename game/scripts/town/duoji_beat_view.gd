extends RefCounted
class_name DuojiBeatView
## 奪基「三拍」的 UI 元件（自持 beat / portrait 狀態）。
## 宿主（town_hub）只負責建立、呼叫 build_beat_ui / show_beat。
## 自 town_hub.gd 抽出（R1 拆檔）；行為與原文相同。


var beat: int = 0 ## 1其人 2落墨 3合卷
var portrait: PanelContainer = null
var _portrait_title: Label = null
var _portrait_sub: Label = null
var _portrait_bark: Label = null
var on_show_confirm: Callable = Callable()


func show_beat(id: String, prev: Dictionary, content_root: VBoxContainer, on_clear: Callable = Callable()) -> void:
	var e := GameSession.find_roster(id)
	var payload := {"id": id, "prev": prev, "beat": beat}
	var title := "護道錄 · %s" % DuojiProse.beat_heading(beat)
	var ok_text := "奪其道基" if beat >= 3 else "翻頁"
	if on_show_confirm.is_valid():
		on_show_confirm.call("duoji", payload, title, "", ok_text, "duoji")
	build_beat_ui(e, prev, content_root, on_clear)


func status_bark(e: Dictionary) -> String:
	## 立繪旁短句；隨合卷加深
	if beat >= 3:
		if DuojiProse.is_duanjin(e):
			return "他喉間似有未散的掙扎。"
		return "合卷之前，仍可作罷。"
	if beat >= 2:
		if DuojiProse.is_duanjin(e):
			return "目光落在祭壇上，未言。"
		return "靜立。落墨已開始。"
	if bool(e.get("possessed_return", false)) and bool(e.get("severely_wounded", false)):
		return "他眼白裡還有魔氣，傷口卻已不再流血——像提前空了一半。"
	if bool(e.get("possessed_return", false)):
		return "入魔歸來者站在壇前，呼吸與壇火不同步。"
	if bool(e.get("severely_wounded", false)):
		return "重傷未癒。他靠著石階，仍被迫抬頭看你。"
	return "他沒有求饒，也沒有答應。只是等落筆。"


func build_beat_ui(e: Dictionary, prev: Dictionary, content_root: VBoxContainer, on_clear: Callable = Callable()) -> void:
	## 同頁累積：翻頁追加段落，不換頁清空
	if on_clear.is_valid(): on_clear.call()
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	content_root.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_stretch_ratio = 1.35
	text_col.add_theme_constant_override("separation", 10)
	row.add_child(text_col)

	var max_beat: int = clampi(beat, 1, 3)
	for b in range(1, max_beat + 1):
		var is_current := b == max_beat
		var head := Label.new()
		head.text = "· %s" % DuojiProse.beat_heading(b)
		InkUI.apply_label_font(
			head,
			InkUI.FS_BODY,
			true,
			InkUI.INK if is_current else InkUI.MUTED
		)
		text_col.add_child(head)
		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.scroll_active = false
		rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rtl.custom_minimum_size = Vector2(300, 0)
		var body: String = DuojiProse.prose_for_beat(b, e, prev)
		if is_current:
			InkUI.apply_richtext_font(rtl, InkUI.FS_BODY, InkUI.INK)
			rtl.text = body
		else:
			InkUI.apply_richtext_font(rtl, InkUI.FS_BODY, InkUI.MUTED)
			rtl.text = "[color=#%s]%s[/color]" % [InkUI.MUTED.to_html(false), body]
		text_col.add_child(rtl)

	row.add_child(_make_portrait(e, prev))


func _make_portrait(e: Dictionary, prev: Dictionary) -> PanelContainer:
	portrait = PanelContainer.new()
	portrait.custom_minimum_size = Vector2(168, 260)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	portrait.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.72, 0.70, 0.64, 0.65), InkUI.DUOJI, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	portrait.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var art := Label.new()
	art.text = "立繪"
	art.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(art, InkUI.FS_CAPTION, false, InkUI.MUTED)
	v.add_child(art)
	_portrait_title = Label.new()
	_portrait_title.text = str(prev.get("name", e.get("display_name", "")))
	_portrait_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_portrait_title, InkUI.FS_SUBHEAD, true, InkUI.INK)
	v.add_child(_portrait_title)
	_portrait_sub = Label.new()
	_portrait_sub.text = "%s\n天生「%s」" % [
		str(e.get("dao_path", "")),
		str(e.get("innate_dao_base", prev.get("dao_base", "？"))),
	]
	_portrait_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_portrait_sub, InkUI.FS_CAPTION, false, InkUI.SECONDARY)
	v.add_child(_portrait_sub)
	_portrait_bark = Label.new()
	_portrait_bark.text = status_bark(e)
	_portrait_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_portrait_bark, InkUI.FS_CAPTION, false, InkUI.MUTED)
	v.add_child(_portrait_bark)
	portrait.modulate = Color(1, 1, 1, 1)
	return portrait

