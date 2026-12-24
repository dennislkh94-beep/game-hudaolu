extends RefCounted
class_name TownWidgets
## 小鎮可重用的小元件（無狀態）：詞條籤、詞條說明列、空池提示、機率塊。
## 全部不碰 town_hub 的實例狀態，只回傳新建立的 Control。
## 自 town_hub.gd 抽出（R1 拆檔）；行為與原文相同。


static func _make_affix_chip(affix_name: String, kind: String) -> PanelContainer:
	## kind neg＝獻祭紅／pos＝奪基青；不以文字標正反
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border: Color = InkUI.SACRIFICE if kind == "neg" else InkUI.DUOJI
	var bg: Color
	var fg: Color
	if kind == "neg":
		bg = Color(InkUI.SACRIFICE.r, InkUI.SACRIFICE.g, InkUI.SACRIFICE.b, 0.16)
		fg = InkUI.SACRIFICE
	else:
		bg = Color(InkUI.DUOJI.r, InkUI.DUOJI.g, InkUI.DUOJI.b, 0.14)
		fg = InkUI.DUOJI.darkened(0.15)
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(bg, border, 4)
	)
	var lbl := Label.new()
	lbl.text = affix_name
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(lbl, InkUI.FS_BODY, false, fg)
	panel.add_child(lbl)
	panel.tooltip_text = GameSession.affix_tooltip(affix_name)
	lbl.tooltip_text = panel.tooltip_text
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel


static func _make_affix_chance_block(affix_name: String, kind: String, chance: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	var chip := TownWidgets._make_affix_chip(affix_name, kind)
	chip.custom_minimum_size = Vector2(0, 34)
	box.add_child(chip)
	var odds := Label.new()
	if chance >= 0.999:
		odds.text = "必帶 · 100%"
	else:
		odds.text = "機率 %.0f%%" % (chance * 100.0)
	odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(
		odds, InkUI.FS_MICRO, false, InkUI.XINMO if kind == "neg" else InkUI.DUOJI
	)
	box.add_child(odds)
	return box


static func _make_empty_affix_chip(text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(InkUI.BG.r, InkUI.BG.g, InkUI.BG.b, 0.35), InkUI.STROKE, 4)
	)
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(lbl, InkUI.FS_CAPTION, false, InkUI.MUTED)
	panel.add_child(lbl)
	return panel


static func _make_affix_explain_row(affix_name: String, kind: String) -> HBoxContainer:
	## 左：詞題佔位；右：解釋（不再重複「詞：」前綴）
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	var chip := TownWidgets._make_affix_chip(affix_name, kind)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.custom_minimum_size = Vector2(64, 28)
	row.add_child(chip)
	var info := GameSession.affix_info(affix_name)
	var expl := Label.new()
	expl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var summary := str(info.get("summary", "")).strip_edges()
	var numbers := str(info.get("numbers", "")).strip_edges()
	if numbers != "" and numbers != "—":
		expl.text = "%s（%s）" % [summary, numbers]
	else:
		expl.text = summary if summary != "" else "—"
	InkUI.apply_label_font(expl, InkUI.FS_CAPTION, false, InkUI.INK)
	row.add_child(expl)
	return row
