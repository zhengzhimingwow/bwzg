extends Control

# 《植物大战僵尸》风 2D 手绘互动选关大厅
# - 16:9 精致手绘三国全景大地图 + 篝火火星粒子 + 4 位 Q 版名将待机
# - 支持 WASD / 方向键 / 鼠标点击驾驶 Q 版刘备「漢」字小战车自由巡游选关

const STAGES := [
	{"id": "changbanpo", "num": "1", "name": "长坂坡", "pos": Vector2(515, 535), "unlocked": true, "scene": "res://ui/main.tscn", "color": Color("#22C55E")},
	{"id": "chibi", "num": "2", "name": "赤壁", "pos": Vector2(1015, 360), "unlocked": false, "scene": "", "color": Color("#EF4444")},
	{"id": "jieting", "num": "3", "name": "街亭", "pos": Vector2(1135, 650), "unlocked": false, "scene": "", "color": Color("#A855F7")}
]

const BRIDGE_POS := Vector2(745, 455)
const RIVER_X := 735.0
const CAMP_FIRE := Vector2(288, 398)

var _bg_tex: Texture2D
var _car_tex: Texture2D
var _pad_tex: Texture2D

var _car_pos := Vector2(345, 665)
var _car_vel := Vector2.ZERO
var _car_facing := 1.0
var _path: Array[Vector2] = []
var _auto_enter_idx := -1
var _nearby_idx := -1
var _anim_time := 0.0

var _smoke_puffs: Array[Dictionary] = []
var _smoke_timer := 0.0
var _embers: Array[Dictionary] = []

var _enter_btn: Button
var _hover_stage_idx := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	if ResourceLoader.exists("res://assets/bg_lobby_pvz.jpg"):
		_bg_tex = load("res://assets/bg_lobby_pvz.jpg") as Texture2D
	_car_tex = CartoonRenderer.get_prop_tex("carriage")
	_pad_tex = CartoonRenderer.get_prop_tex("pad")

	for i in range(14):
		_embers.append({
			"off": Vector2(randf_range(-16.0, 16.0), randf_range(-40.0, 0.0)),
			"vy": randf_range(18.0, 34.0),
			"phase": randf() * TAU,
			"size": randf_range(2.2, 4.0)
		})

	_build_hud()


func _build_hud() -> void:
	# 左上角 PvZ 暖木招牌
	var top_left := PanelContainer.new()
	top_left.position = Vector2(22, 18)
	top_left.add_theme_stylebox_override("panel", _wood_style(Color("#7C4A22"), Color("#F5B942"), 18, 6))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	if ResourceLoader.exists("res://icon.png"):
		var tr := TextureRect.new()
		tr.texture = load("res://icon.png") as Texture2D
		tr.custom_minimum_size = Vector2(46, 46)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(tr)
	hb.add_child(_label("保卫主公", 28, Color("#FEF3C7")))
	top_left.add_child(hb)
	add_child(top_left)

	if not OS.has_feature("web"):
		var btn_quit := _pill_btn("退出", Color("#DC2626"), Color("#EF4444"), func(): get_tree().quit())
		btn_quit.position = Vector2(1312, 22)
		btn_quit.custom_minimum_size = Vector2(86, 42)
		add_child(btn_quit)

	_enter_btn = _pill_btn("▶ 出征", Color("#16A34A"), Color("#22C55E"), func(): _try_enter_nearby())
	_enter_btn.visible = false
	_enter_btn.custom_minimum_size = Vector2(170, 48)
	_enter_btn.add_theme_font_size_override("font_size", 19)
	add_child(_enter_btn)

	var tip := PanelContainer.new()
	tip.position = Vector2(470, 810)
	tip.add_theme_stylebox_override("panel", _wood_style(Color("#5C3618", 0.92), Color("#E5A93B"), 14, 4))
	tip.add_child(_label("WASD / 点击地图驾驶小战车  ·  到达关卡按 空格 / 点击出征", 14, Color("#FEF3C7")))
	add_child(tip)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_try_enter_nearby()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover_stage_idx = -1
		for i in range(STAGES.size()):
			if event.position.distance_to(STAGES[i]["pos"]) <= 46.0:
				_hover_stage_idx = i
				break
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var click_pos: Vector2 = event.position
		for i in range(STAGES.size()):
			var sp: Vector2 = STAGES[i]["pos"]
			if click_pos.distance_to(sp) <= 52.0:
				if _car_pos.distance_to(sp) <= 95.0 and bool(STAGES[i]["unlocked"]):
					_enter_stage(i)
				else:
					_plan_path(sp)
					_auto_enter_idx = i if bool(STAGES[i]["unlocked"]) else -1
				return
		var tgt := Vector2(clamp(click_pos.x, 70.0, size.x - 70.0), clamp(click_pos.y, 140.0, size.y - 80.0))
		_plan_path(tgt)
		_auto_enter_idx = -1


func _plan_path(target: Vector2) -> void:
	_path.clear()
	var car_side := signf(_car_pos.x - RIVER_X)
	var tgt_side := signf(target.x - RIVER_X)
	if car_side != 0.0 and tgt_side != 0.0 and car_side != tgt_side:
		_path.append(Vector2(BRIDGE_POS.x + car_side * 90.0, BRIDGE_POS.y))
		_path.append(BRIDGE_POS)
		_path.append(Vector2(BRIDGE_POS.x + tgt_side * 90.0, BRIDGE_POS.y))
	_path.append(target)


func _process(delta: float) -> void:
	_anim_time += delta
	if _update_car(delta):
		return
	_update_particles(delta)
	_update_nearby()
	queue_redraw()


func _update_car(delta: float) -> bool:
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		inp.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		inp.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		inp.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		inp.x += 1.0

	var max_spd := 270.0
	var desired := Vector2.ZERO
	if inp.length_squared() > 0.01:
		_path.clear()
		_auto_enter_idx = -1
		desired = inp.normalized() * max_spd
	elif not _path.is_empty():
		var tgt: Vector2 = _path[0]
		var to_t := tgt - _car_pos
		if to_t.length() <= 16.0:
			_path.remove_at(0)
			if _path.is_empty():
				_car_vel = Vector2.ZERO
				if _auto_enter_idx >= 0:
					var idx := _auto_enter_idx
					_auto_enter_idx = -1
					_enter_stage(idx)
					return true
		else:
			desired = to_t.normalized() * max_spd

	_car_vel = _car_vel.lerp(desired, min(1.0, delta * 9.0))
	_car_pos += _car_vel * delta
	_car_pos.x = clamp(_car_pos.x, 70.0, max(70.0, size.x - 70.0))
	_car_pos.y = clamp(_car_pos.y, 130.0, max(130.0, size.y - 80.0))

	if abs(_car_vel.x) > 12.0:
		_car_facing = 1.0 if _car_vel.x >= 0.0 else -1.0

	var spd: float = _car_vel.length()
	if spd > 40.0:
		_smoke_timer += delta
		if _smoke_timer >= 0.085:
			_smoke_timer = 0.0
			_smoke_puffs.append({
				"pos": _car_pos + Vector2(-42.0 * _car_facing, -6.0),
				"t": 0.0,
				"dur": 0.55,
				"r": randf_range(7.0, 12.0)
			})
	return false


func _update_particles(delta: float) -> void:
	var i: int = _smoke_puffs.size() - 1
	while i >= 0:
		var sp: Dictionary = _smoke_puffs[i]
		sp["t"] = float(sp["t"]) + delta
		sp["pos"] = (sp["pos"] as Vector2) + Vector2(-18.0 * _car_facing * delta, -34.0 * delta)
		if float(sp["t"]) >= float(sp["dur"]):
			_smoke_puffs.remove_at(i)
		i -= 1

	for em in _embers:
		var off: Vector2 = em["off"]
		off.y -= float(em["vy"]) * delta
		off.x += sin(_anim_time * 4.0 + float(em["phase"])) * 10.0 * delta
		if off.y < -52.0:
			off = Vector2(randf_range(-16.0, 16.0), randf_range(-4.0, 6.0))
		em["off"] = off


func _update_nearby() -> void:
	_nearby_idx = -1
	for i in range(STAGES.size()):
		if _car_pos.distance_to(STAGES[i]["pos"]) <= 98.0:
			_nearby_idx = i
			break

	if _nearby_idx >= 0:
		var st: Dictionary = STAGES[_nearby_idx]
		var unlocked: bool = bool(st["unlocked"])
		_enter_btn.visible = true
		_enter_btn.disabled = not unlocked
		_enter_btn.text = "▶ 出征 · %s" % str(st["name"]) if unlocked else "🔒 筹备中"
		var sp: Vector2 = st["pos"]
		_enter_btn.position = Vector2(sp.x - _enter_btn.size.x * 0.5, sp.y - 108.0)
	else:
		_enter_btn.visible = false


func _try_enter_nearby() -> void:
	if _nearby_idx >= 0 and bool(STAGES[_nearby_idx]["unlocked"]):
		_enter_stage(_nearby_idx)


func _enter_stage(idx: int) -> void:
	var path: String = str(STAGES[idx]["scene"])
	if not path.is_empty():
		get_tree().change_scene_to_file(path)


func _draw() -> void:
	# 1. 手绘全景三国地图背景
	if _bg_tex != null:
		draw_texture_rect(_bg_tex, Rect2(Vector2.ZERO, size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#6BBF4E"))

	# 2. 营地篝火暖光呼吸 + 上升火星
	var glow_r: float = 54.0 + sin(_anim_time * 9.0) * 6.0
	draw_circle(CAMP_FIRE, glow_r, Color(1.0, 0.65, 0.20, 0.18))
	draw_circle(CAMP_FIRE, glow_r * 0.55, Color(1.0, 0.80, 0.30, 0.22))
	for em in _embers:
		var ep: Vector2 = CAMP_FIRE + (em["off"] as Vector2)
		var alpha: float = clamp(1.0 + float((em["off"] as Vector2).y) / 52.0, 0.0, 1.0)
		draw_circle(ep, float(em["size"]), Color(1.0, 0.78, 0.25, alpha))

	# 3. 4 位 Q 版名将在蜀汉大营篝火旁待机
	var hero_spots := [
		Vector2(215, 445), Vector2(280, 485), Vector2(360, 465), Vector2(378, 395)
	]
	for i in range(min(hero_spots.size(), GameData.GENERAL_ORDER.size())):
		var gid: String = GameData.GENERAL_ORDER[i]
		var hp: Vector2 = hero_spots[i]
		var facing := 1.0 if hp.x < CAMP_FIRE.x else -1.0
		CartoonRenderer.draw_character(self, gid, hp, 0.72, _anim_time + float(i) * 0.9, 0.0, facing)

	# 4. 三个关卡圆石据点与木质标牌
	var font := ThemeDB.fallback_font
	for i in range(STAGES.size()):
		var st: Dictionary = STAGES[i]
		var sp: Vector2 = st["pos"]
		var unlocked: bool = bool(st["unlocked"])
		var col: Color = st["color"] if unlocked else Color("#94A3B8")
		var pulse: float = 42.0 + sin(_anim_time * 4.2 + float(i)) * 4.0
		if unlocked:
			draw_circle(sp, pulse, Color(col.r, col.g, col.b, 0.22))
			draw_arc(sp, pulse, 0.0, TAU, 36, col, 3.6, true)
		if _hover_stage_idx == i:
			draw_arc(sp, 48.0, 0.0, TAU, 36, Color("#FEF08A"), 3.2, true)

		if _pad_tex != null:
			draw_texture_rect(_pad_tex, Rect2(sp - Vector2(36, 36), Vector2(72, 72)), false, Color.WHITE if unlocked else Color(0.72, 0.72, 0.76, 1.0))
		else:
			draw_circle(sp, 28.0, col)

		var tag_txt: String = "%s · %s" % [str(st["num"]), str(st["name"])] if unlocked else "🔒 %s" % str(st["name"])
		var tw: float = font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var rect := Rect2(sp.x - tw * 0.5 - 12.0, sp.y + 34.0, tw + 24.0, 26.0)
		draw_rect(rect.grow(2.5), Color("#3B2412"))
		draw_rect(rect.grow(1.0), Color("#F5B942") if unlocked else Color("#94A3B8"))
		draw_rect(rect, Color("#6D3F1B") if unlocked else Color("#475569"))
		draw_string(font, Vector2(sp.x - tw * 0.5, rect.position.y + 18.5), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#FFFDF5"))

	# 5. 小战车尾气白烟圈
	for spf in _smoke_puffs:
		var ratio: float = clamp(float(spf["t"]) / float(spf["dur"]), 0.0, 1.0)
		var r: float = float(spf["r"]) * (0.6 + ratio * 0.9)
		draw_circle(spf["pos"], r, Color(1.0, 1.0, 1.0, (1.0 - ratio) * 0.72))

	# 6. Q 版手绘刘备「漢」字小战车
	var spd: float = _car_vel.length()
	var bounce: float = abs(sin(_anim_time * 13.0)) * (5.5 if spd > 25.0 else 1.5)
	var tilt: float = sin(_anim_time * 13.0) * (0.05 if spd > 25.0 else 0.01)
	var squash: float = abs(sin(_anim_time * 13.0)) * (0.05 if spd > 25.0 else 0.015)

	# 柔和车底投影
	var shadow_pts := PackedVector2Array()
	for k in range(24):
		var a: float = TAU * float(k) / 24.0
		shadow_pts.append(_car_pos + Vector2(cos(a) * 44.0, 12.0 + sin(a) * 14.0))
	draw_colored_polygon(shadow_pts, Color(0.10, 0.20, 0.06, 0.38))

	if _car_tex != null:
		var csz := 116.0
		draw_set_transform(_car_pos + Vector2(0.0, 12.0 - bounce), tilt, Vector2((1.0 + squash) * _car_facing, 1.0 - squash))
		draw_texture_rect(_car_tex, Rect2(-csz * 0.5, -csz * 0.92, csz, csz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _wood_style(bg: Color, border: Color, radius: int, bottom: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.border_width_bottom = bottom
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _pill_btn(text: String, bg: Color, hover_bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var sb := _wood_style(bg, Color("#3B2412"), 14, 5)
	var sbh := sb.duplicate()
	sbh.bg_color = hover_bg
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(cb)
	return b
