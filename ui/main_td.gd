extends Control

var _bf: Battlefield

# 顶部军情栏
var _lbl_gold: Label
var _lbl_hp: Label
var _lbl_wave: Label
var _lbl_banner: Label
var _btn_wave: Button
var _btn_speed: Button
var _btn_auto_skill: Button
var _btn_pause: Button

# 右侧名将详情卡
var _sel_portrait: CartoonPortrait
var _sel_name: Label
var _sel_stats: Label
var _sel_skill_desc: Label
var _btn_skill: Button
var _btn_upgrade: Button
var _btn_sell: Button

# 底部名将点将栏
var _general_btns: Dictionary = {}

# 胜负弹窗
var _overlay: PanelContainer
var _overlay_title: Label
var _selected_unit_ref: Dictionary = {}

# 《植物大战僵尸》经典暖木卡槽 + 奶油金边卡牌配色
const COL_BG := Color("#4A2B13")
const COL_CREAM := Color("#FFF9E6")
const COL_CREAM_ALT := Color("#FEF0C7")
const COL_BORDER := Color("#3B2210")
const COL_GOLD := Color("#D99B38")
const COL_BROWN := Color("#3B2210")
const COL_MUTED := Color("#6D4B2A")


func _ready() -> void:
	_build_ui()
	_bf.hud_updated.connect(_refresh_hud)
	_bf.general_selected.connect(_on_general_selected)
	_bf.wave_banner.connect(_on_wave_banner)
	_bf.game_over.connect(_on_game_over)
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE:
			if _bf.cast_selected_skill():
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_bf.select_placing_general("")


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	root.add_child(_build_top_bar())

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 8)
	root.add_child(mid)

	var map_frame := PanelContainer.new()
	var map_sb := StyleBoxFlat.new()
	map_sb.bg_color = COL_BORDER
	map_sb.border_color = COL_BORDER
	map_sb.set_border_width_all(2)
	map_sb.set_corner_radius_all(6)
	map_sb.set_content_margin_all(2)
	map_frame.add_theme_stylebox_override("panel", map_sb)
	map_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_bf = Battlefield.new()
	map_frame.add_child(_bf)
	mid.add_child(map_frame)

	mid.add_child(_build_side_panel())

	root.add_child(_build_bottom_bar())
	_build_overlay()


func _build_top_bar() -> Control:
	var panel := _make_panel(COL_CREAM, COL_GOLD, 12)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	hbox.add_child(_make_label("保卫主公·长坂坡", 17, Color("#B45309")))

	_lbl_gold = _make_pill("军粮 260", Color("#FEF3C7"), Color("#F59E0B"), Color("#92400E"))
	_lbl_hp = _make_pill("渡口 20/20", Color("#FEE2E2"), Color("#EF4444"), Color("#991B1B"))
	_lbl_wave = _make_pill("波次 0/10", Color("#E0F2FE"), Color("#0284C7"), Color("#075985"))
	hbox.add_child(_lbl_gold.get_parent())
	hbox.add_child(_lbl_hp.get_parent())
	hbox.add_child(_lbl_wave.get_parent())

	_lbl_banner = _make_label("点下方名将 -> 点草地圆石台布阵 -> 点「出兵迎敌」", 13, COL_MUTED)
	_lbl_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_banner.clip_text = true
	_lbl_banner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hbox.add_child(_lbl_banner)

	_btn_wave = _make_cute_button("出兵迎敌", Color("#22C55E"), Color("#4ADE80"), Color("#FFFFFF"), func(): _bf.start_next_wave())
	_btn_speed = _make_cute_button("1x 速", Color("#38BDF8"), Color("#7DD3FC"), Color("#FFFFFF"), func():
		_bf.speed_mult = 2.0 if _bf.speed_mult < 1.5 else 1.0
		_btn_speed.text = "%dx 速" % int(_bf.speed_mult)
	)
	_btn_auto_skill = _make_cute_button("自动绝技: 关", Color("#F59E0B"), Color("#FBBF24"), Color("#FFFFFF"), func():
		_bf.auto_skill = not _bf.auto_skill
		_btn_auto_skill.text = "自动绝技: %s" % ("开" if _bf.auto_skill else "关")
	)
	_btn_pause = _make_cute_button("暂停", Color("#94A3B8"), Color("#CBD5E1"), Color("#FFFFFF"), func():
		_bf.is_paused = not _bf.is_paused
		_btn_pause.text = "继续" if _bf.is_paused else "暂停"
	)
	var btn_restart := _make_cute_button("重开", Color("#EF4444"), Color("#F87171"), Color("#FFFFFF"), func():
		_restart_battle()
	)
	var btn_lobby := _make_cute_button("大厅", Color("#FEF3C7"), Color("#FDE68A"), COL_BROWN, func():
		get_tree().change_scene_to_file("res://ui/lobby.tscn")
	)

	hbox.add_child(_btn_wave)
	hbox.add_child(_btn_speed)
	hbox.add_child(_btn_auto_skill)
	hbox.add_child(_btn_pause)
	hbox.add_child(btn_restart)
	hbox.add_child(btn_lobby)
	return panel


func _build_side_panel() -> Control:
	var panel := _make_panel(COL_CREAM, COL_GOLD, 14)
	panel.custom_minimum_size = Vector2(240, 704)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := _make_label("名将点将台", 17, Color("#B45309"))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)

	var p_wrap := CenterContainer.new()
	_sel_portrait = CartoonPortrait.new()
	_sel_portrait.setup("", Color("#FEF3C7"))
	_sel_portrait.custom_minimum_size = Vector2(144, 144)
	p_wrap.add_child(_sel_portrait)
	vbox.add_child(p_wrap)

	_sel_name = _make_label("未选中名将", 16, COL_BROWN)
	_sel_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sel_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_sel_name)

	_sel_stats = _make_label("点击场上名将可查看属性、头顶快捷升阶或施放专属绝技。\n\n• 左键布阵 / 选将\n• 右键取消布阵\n• Space 施放绝技", 12, COL_MUTED)
	_sel_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_sel_stats)

	_sel_skill_desc = _make_label("", 12, Color("#1D4ED8"))
	_sel_skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_sel_skill_desc)

	_btn_skill = _make_cute_button("施放绝技 [Space]", Color("#F59E0B"), Color("#FBBF24"), Color("#FFFFFF"), func(): _bf.cast_selected_skill())
	_btn_skill.custom_minimum_size = Vector2(0, 42)
	_btn_skill.visible = false
	vbox.add_child(_btn_skill)

	_btn_upgrade = _make_cute_button("升阶", Color("#22C55E"), Color("#4ADE80"), Color("#FFFFFF"), func(): _bf.upgrade_selected_unit())
	_btn_upgrade.custom_minimum_size = Vector2(0, 38)
	_btn_upgrade.visible = false
	vbox.add_child(_btn_upgrade)

	_btn_sell = _make_cute_button("撤防返粮 (85%)", Color("#EF4444"), Color("#F87171"), Color("#FFFFFF"), func(): _bf.sell_selected_unit())
	_btn_sell.visible = false
	vbox.add_child(_btn_sell)

	return panel


func _build_bottom_bar() -> Control:
	var panel := _make_panel(COL_CREAM, COL_GOLD, 14)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)

	for gen_id in GameData.GENERAL_ORDER:
		var cfg: Dictionary = GameData.GENERALS[gen_id]
		var card_btn := _make_cute_button("", Color("#FEF9E7"), Color("#FEF08A"), COL_BROWN, func():
			if _bf.is_general_deployed(gen_id):
				_bf.select_deployed_general(gen_id)
				_lbl_banner.text = "已定位【%s】：点击头顶按钮可直接升阶，按 Space 放绝技" % str(cfg["name"])
			else:
				_bf.select_placing_general(gen_id)
				_lbl_banner.text = "已选【%s】：点击草地上的绿色圆石台布阵（右键取消）" % str(cfg["name"])
		)
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.custom_minimum_size = Vector2(0, 68)

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)

		var pad := MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_top", 5)
		pad.add_theme_constant_override("margin_bottom", 5)
		pad.add_child(row)

		var portrait := CartoonPortrait.new()
		portrait.setup(gen_id, Color("#FEF3C7"))
		row.add_child(portrait)

		var info := VBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl_n := _make_label("%s · %d粮" % [str(cfg["name"]), int(cfg["cost"])], 15, COL_BROWN)
		var lbl_s := _make_label("绝技：%s" % str(cfg["skill_name"]), 12, Color("#B45309"))
		lbl_n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(lbl_n)
		info.add_child(lbl_s)
		row.add_child(info)

		card_btn.add_child(pad)
		hbox.add_child(card_btn)
		_general_btns[gen_id] = {"btn": card_btn, "lbl_n": lbl_n, "lbl_s": lbl_s}

	return panel


func _build_overlay() -> void:
	_overlay = _make_panel(COL_CREAM, COL_GOLD, 18)
	_overlay.visible = false
	_overlay.custom_minimum_size = Vector2(440, 200)
	_overlay.position = Vector2(480, 300)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	_overlay.add_child(vbox)

	_overlay_title = _make_label("长坂大捷！", 26, Color("#15803D"))
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_overlay_title)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)

	var btn_again := _make_cute_button("再战长坂坡", Color("#22C55E"), Color("#4ADE80"), Color("#FFFFFF"), func():
		_restart_battle()
	)
	btn_again.custom_minimum_size = Vector2(150, 44)
	var btn_back := _make_cute_button("返回大厅", Color("#38BDF8"), Color("#7DD3FC"), Color("#FFFFFF"), func():
		get_tree().change_scene_to_file("res://ui/lobby.tscn")
	)
	btn_back.custom_minimum_size = Vector2(130, 44)

	btn_row.add_child(btn_again)
	btn_row.add_child(btn_back)
	vbox.add_child(btn_row)
	add_child(_overlay)


func _restart_battle() -> void:
	_overlay.visible = false
	_bf.reset_battle()
	_btn_speed.text = "1x 速"
	_btn_pause.text = "暂停"


func _process(_delta: float) -> void:
	if not _selected_unit_ref.is_empty():
		_refresh_selected_panel(_selected_unit_ref)


func _refresh_hud() -> void:
	_lbl_gold.text = "军粮 %d" % _bf.gold
	_lbl_hp.text = "渡口 %d/%d" % [_bf.gate_hp, _bf.max_gate_hp]
	_lbl_wave.text = "波次 %d/%d" % [max(0, _bf.current_wave_idx + 1), GameData.WAVES.size()]

	var has_more := _bf.current_wave_idx + 1 < GameData.WAVES.size()
	_btn_wave.disabled = (not has_more) or _bf.wave_active
	_btn_wave.text = "激战中..." if _bf.wave_active else ("出兵迎敌" if has_more else "全波通关")

	for gen_id in GameData.GENERAL_ORDER:
		var entry: Dictionary = _general_btns[gen_id]
		var btn: Button = entry["btn"]
		var lbl_n: Label = entry["lbl_n"]
		var lbl_s: Label = entry["lbl_s"]
		var cfg: Dictionary = GameData.GENERALS[gen_id]
		var cost: int = int(cfg["cost"])
		var deployed: bool = _bf.is_general_deployed(gen_id)

		if deployed:
			btn.disabled = false
			btn.modulate = Color("#DCFCE7")
			lbl_n.text = "%s · 已出阵" % str(cfg["name"])
			lbl_s.text = "点击快速定位"
		else:
			btn.disabled = _bf.gold < cost
			btn.modulate = Color(1, 1, 1, 1.0) if not btn.disabled else Color(0.75, 0.75, 0.75, 0.85)
			lbl_n.text = "%s · %d粮" % [str(cfg["name"]), cost]
			lbl_s.text = "绝技：%s" % str(cfg["skill_name"])


func _on_general_selected(unit: Dictionary) -> void:
	_selected_unit_ref = unit
	if unit.is_empty():
		_sel_portrait.setup("", Color("#FEF3C7"))
		_sel_name.text = "未选中名将"
		_sel_stats.text = "点击场上名将可查看属性、头顶快捷升阶或施放专属绝技。\n\n• 左键布阵 / 选将\n• 右键取消布阵\n• Space 施放绝技"
		_sel_skill_desc.text = ""
		_btn_skill.visible = false
		_btn_upgrade.visible = false
		_btn_sell.visible = false
		return
	_sel_portrait.setup(str(unit["id"]), Color("#FEF3C7"))
	_refresh_selected_panel(unit)


func _refresh_selected_panel(unit: Dictionary) -> void:
	var cfg: Dictionary = GameData.GENERALS[str(unit["id"])]
	var lvl: int = int(unit["level"])
	_sel_name.text = "%s · Lv.%d" % [str(cfg["name"]), lvl]
	_sel_stats.text = "%s\n攻击: %d | 攻速: %.2f/s\n射程: %d | 斩敌: %d\n怒气: %d / %d" % [
		str(cfg["title"]),
		int(round(float(unit["damage"]))),
		float(unit["attack_rate"]),
		int(round(float(unit["range"]))),
		int(unit["kills"]),
		int(floor(float(unit["energy"]))),
		int(round(float(unit["max_energy"])))
	]
	_sel_skill_desc.text = "绝技【%s】：%s" % [str(cfg["skill_name"]), str(cfg["skill_desc"])]

	var ready: bool = float(unit["energy"]) >= float(unit["max_energy"])
	_btn_skill.visible = true
	_btn_skill.disabled = not ready
	_btn_skill.text = "★ 施放【%s】[Space]" % str(cfg["skill_name"]) if ready else "怒气积蓄中 (%d%%)" % int(100.0 * float(unit["energy"]) / float(unit["max_energy"]))

	_btn_upgrade.visible = true
	if lvl >= 4:
		_btn_upgrade.text = "已达满阶 (Lv.4)"
		_btn_upgrade.disabled = true
	else:
		var cost: int = _bf.get_upgrade_cost(unit)
		_btn_upgrade.text = "升阶 Lv.%d (%d 粮)" % [lvl + 1, cost]
		_btn_upgrade.disabled = _bf.gold < cost

	_btn_sell.visible = true


func _on_wave_banner(text: String) -> void:
	_lbl_banner.text = text


func _on_game_over(victory: bool) -> void:
	_overlay.visible = true
	_overlay_title.text = "长坂大捷！主公安全渡江！" if victory else "渡口失守！再守长坂坡！"
	_overlay_title.add_theme_color_override("font_color", Color("#15803D") if victory else Color("#DC2626"))


func _make_panel(bg_col: Color, border_col: Color, radius: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_pill(text: String, bg: Color, border: Color, txt_col: Color) -> Label:
	var p := _make_panel(bg, border, 10)
	var l := _make_label(text, 14, txt_col)
	p.add_child(l)
	return l


func _make_label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _make_cute_button(text: String, bg: Color, hover_bg: Color, txt_col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_disabled_color", Color("#9CA3AF"))

	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = bg
	sb_n.border_color = COL_BORDER
	sb_n.set_border_width_all(2)
	sb_n.border_width_bottom = 4
	sb_n.set_corner_radius_all(10)
	sb_n.content_margin_left = 10
	sb_n.content_margin_right = 10
	sb_n.content_margin_top = 5
	sb_n.content_margin_bottom = 5

	var sb_h := sb_n.duplicate()
	sb_h.bg_color = hover_bg

	var sb_p := sb_n.duplicate()
	sb_p.bg_color = bg.darkened(0.1)
	sb_p.border_width_bottom = 2

	var sb_d := sb_n.duplicate()
	sb_d.bg_color = bg.darkened(0.35)

	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_p)
	b.add_theme_stylebox_override("disabled", sb_d)
	b.pressed.connect(cb)
	return b
