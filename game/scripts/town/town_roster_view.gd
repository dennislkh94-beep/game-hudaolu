extends RefCounted
class_name TownRosterView

## 異化槽上限（僅 UI 顯示用；規則真相在 GameSession／GROWTH）
const ALTERATION_SLOTS_UI := 2
## 名冊列／屬性格／技能卡的純渲染（無狀態）。
## 自 town_hub.gd 抽出（R1 拆檔）；行為與原文相同。


static func _make_roster_portrait_block(e: Dictionary) -> PanelContainer:
	var art := PanelContainer.new()
	art.custom_minimum_size = Vector2(120, 168)
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.78, 0.76, 0.70, 0.55), InkUI.STROKE, 4)
	)
	var art_m := MarginContainer.new()
	art_m.add_theme_constant_override("margin_left", 8)
	art_m.add_theme_constant_override("margin_right", 8)
	art_m.add_theme_constant_override("margin_top", 8)
	art_m.add_theme_constant_override("margin_bottom", 8)
	art.add_child(art_m)
	var art_v := VBoxContainer.new()
	art_v.alignment = BoxContainer.ALIGNMENT_CENTER
	art_m.add_child(art_v)
	var art_title := Label.new()
	art_title.text = "立繪佔位"
	art_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(art_title, InkUI.FS_CAPTION, true, InkUI.MUTED)
	art_v.add_child(art_title)
	var art_name := Label.new()
	art_name.text = str(e.get("display_name", ""))
	art_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(art_name, InkUI.FS_BODY, true, InkUI.INK)
	art_v.add_child(art_name)
	return art


## 心魔槽下：4 列 × 2 行；受道基影響者以奪基／獻祭色示正負。


static func _make_roster_attr_grid(e: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var deltas: Dictionary = GameSession.innate_passive_deltas(
		str(e.get("innate_dao_base", ""))
	)
	var cells: Array = [
		{"key": "level", "icon": "級", "label": "等級", "text": "%d" % int(e.get("level", 1))},
		{
			"key": "attack_power",
			"icon": "攻",
			"label": "攻擊",
			"text": "%d" % int(e.get("attack_power", 0)),
		},
		{"key": "defense", "icon": "防", "label": "防禦", "text": "%d" % int(e.get("defense", 0))},
		{"key": "speed", "icon": "速", "label": "速度", "text": "%d" % int(e.get("speed", 0))},
		{
			"key": "dodge_chance",
			"icon": "閃",
			"label": "閃避",
			"text": "%.0f%%" % (float(e.get("dodge_chance", 0.0)) * 100.0),
		},
		{
			"key": "crit_chance",
			"icon": "會",
			"label": "會心",
			"text": "%.0f%%" % (float(e.get("crit_chance", 0.0)) * 100.0),
		},
		{
			"key": "crit_multiplier",
			"icon": "傷",
			"label": "會傷",
			"text": "×%.2f" % float(e.get("crit_multiplier", 1.5)),
		},
		{
			"key": "max_hp",
			"icon": "體",
			"label": "體魄",
			"text": "%d" % int(e.get("max_hp", 0)),
		},
	]
	for c in cells:
		if not (c is Dictionary):
			continue
		var key := str(c.get("key", ""))
		var tint := InkUI.INK
		if deltas.has(key):
			var d := float(deltas[key])
			if d > 0.0:
				tint = InkUI.DUOJI
			elif d < 0.0:
				tint = InkUI.SACRIFICE
		grid.add_child(TownRosterView._make_roster_attr_cell(
			str(c.get("icon", "")),
			str(c.get("label", "")),
			str(c.get("text", "")),
			tint
		))
	return grid


static func _make_roster_attr_cell(
	icon_glyph: String,
	label: String,
	value: String,
	value_color: Color
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 4)
	var icon := PanelContainer.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.tooltip_text = label
	icon.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.72, 0.70, 0.64, 0.85), InkUI.STROKE, 3)
	)
	var glyph := Label.new()
	glyph.text = icon_glyph
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(glyph, InkUI.FS_MICRO, true, InkUI.SECONDARY)
	icon.add_child(glyph)
	row.add_child(icon)
	var val := Label.new()
	val.text = value
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(val, InkUI.FS_CAPTION, false, value_color)
	row.add_child(val)
	return row


## 職業 · 天生「基」 · 槽；LinkButton 點按跳窗（勿用 RTL：HBox 會塌成豎線）。


static func _make_roster_innate_head_row(
	dao_path: String,
	innate: String,
	alt_count: int,
	status_bits: PackedStringArray,
	on_innate_pressed: Callable = Callable()
) -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 0)

	var pre := Label.new()
	pre.text = "%s · " % dao_path
	InkUI.apply_label_font(pre, InkUI.FS_BODY, false, InkUI.SECONDARY)
	head.add_child(pre)

	var innate_btn := LinkButton.new()
	innate_btn.text = "天生「%s」" % innate
	innate_btn.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	innate_btn.tooltip_text = "點按查看道基說明"
	innate_btn.add_theme_color_override("font_color", InkUI.DUOJI)
	innate_btn.add_theme_color_override("font_hover_color", InkUI.DUOJI.lightened(0.15))
	innate_btn.add_theme_color_override("font_pressed_color", InkUI.DUOJI.darkened(0.1))
	InkUI.apply_label_font(innate_btn, InkUI.FS_BODY, false, InkUI.DUOJI)
	var cap_base := innate
	if on_innate_pressed.is_valid():
		innate_btn.pressed.connect(func() -> void: on_innate_pressed.call(cap_base))
	head.add_child(innate_btn)

	var post := Label.new()
	var status_s := (" · " + "、".join(status_bits)) if not status_bits.is_empty() else ""
	post.text = " · 異化槽 %d/%d%s" % [alt_count, ALTERATION_SLOTS_UI, status_s]
	InkUI.apply_label_font(post, InkUI.FS_BODY, false, InkUI.SECONDARY)
	head.add_child(post)
	return head


static func _make_stat_bar(
	label: String,
	cur: int,
	mx: int,
	fill: Color,
	track: Color
) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	box.add_child(row)
	var name_lbl := Label.new()
	name_lbl.text = label
	name_lbl.custom_minimum_size = Vector2(36, 0)
	InkUI.apply_label_font(name_lbl, InkUI.FS_CAPTION, true, InkUI.SECONDARY)
	row.add_child(name_lbl)
	var num := Label.new()
	num.text = "%d / %d" % [cur, mx]
	num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	InkUI.apply_label_font(num, InkUI.FS_CAPTION, false, InkUI.INK)
	row.add_child(num)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = mx
	bar.value = clampi(cur, 0, mx)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12) ## 名冊血／心魔略壓矮
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = track
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	box.add_child(bar)
	return box
