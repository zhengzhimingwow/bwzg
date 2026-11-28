class_name CartoonRenderer
extends RefCounted

# 《植物大战僵尸》风 2D 精致手绘卡通渲染器：
# - 全身 Q 版手绘武将与曹军 6 大兵种精灵 + 2D 弹性呼吸/摇摆/受击/挥砍动画
# - 手绘圆石点将台 + 鲜亮双色草坪笔触 + 鹅卵石石板路 + 动态波光河流

const OUTLINE := Color("#3B2412")
const GOLD_BRIGHT := Color("#F59E0B")
const CREAM := Color("#FFFDF5")

static var _hero_cache: Dictionary = {}
static var _enemy_cache: Dictionary = {}
static var _prop_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}

const TREES := [
	{"pos": Vector2(68, 52), "r": 27.0, "type": 0},
	{"pos": Vector2(124, 44), "r": 21.0, "type": 1},
	{"pos": Vector2(248, 54), "r": 26.0, "type": 0},
	{"pos": Vector2(442, 48), "r": 28.0, "type": 1},
	{"pos": Vector2(684, 48), "r": 26.0, "type": 0},
	{"pos": Vector2(884, 60), "r": 28.0, "type": 1},
	{"pos": Vector2(968, 165), "r": 25.0, "type": 0},
	{"pos": Vector2(362, 255), "r": 23.0, "type": 1},
	{"pos": Vector2(534, 232), "r": 22.0, "type": 0},
	{"pos": Vector2(214, 434), "r": 24.0, "type": 0},
	{"pos": Vector2(768, 464), "r": 23.0, "type": 1},
	{"pos": Vector2(96, 652), "r": 27.0, "type": 0},
	{"pos": Vector2(276, 650), "r": 26.0, "type": 1},
	{"pos": Vector2(474, 656), "r": 27.0, "type": 0},
	{"pos": Vector2(732, 654), "r": 26.0, "type": 1},
	{"pos": Vector2(934, 618), "r": 28.0, "type": 0},
	{"pos": Vector2(984, 534), "r": 23.0, "type": 1}
]


static func get_hero_tex(char_id: String) -> Texture2D:
	if _hero_cache.has(char_id):
		return _hero_cache[char_id]
	var path := "res://assets/sprites/hero_%s.png" % char_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_hero_cache[char_id] = tex
		return tex
	return null


static func get_enemy_tex(enemy_id: String) -> Texture2D:
	if _enemy_cache.has(enemy_id):
		return _enemy_cache[enemy_id]
	var path := "res://assets/sprites/enemy_%s.png" % enemy_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_enemy_cache[enemy_id] = tex
		return tex
	return null


static func get_prop_tex(prop_name: String) -> Texture2D:
	if _prop_cache.has(prop_name):
		return _prop_cache[prop_name]
	var path := "res://assets/sprites/prop_%s.png" % prop_name
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_prop_cache[prop_name] = tex
		return tex
	return null


static func get_portrait_tex(char_id: String) -> Texture2D:
	var hero := get_hero_tex(char_id)
	if hero != null:
		return hero
	if _portrait_cache.has(char_id):
		return _portrait_cache[char_id]
	var path := "res://assets/portrait_%s.png" % char_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_portrait_cache[char_id] = tex
		return tex
	return null


static func get_token_tex(char_id: String) -> Texture2D:
	var hero := get_hero_tex(char_id)
	if hero != null:
		return hero
	var path := "res://assets/token_%s.png" % char_id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


# ==================== PvZ 鲜亮手绘草坪与长坂坡地图 ====================

static func draw_map(c: CanvasItem, anim_time: float) -> void:
	# 1. PvZ 经典鲜亮双色棋盘草坪 + 细微草叶笔触
	var tile: int = 50
	for gx in range(0, int(GameData.MAP_SIZE.x), tile):
		for gy in range(0, int(GameData.MAP_SIZE.y), tile):
			var even: bool = (((gx / tile) + (gy / tile)) % 2 == 0)
			var col := Color("#7EC846") if even else Color("#6FBC3B")
			c.draw_rect(Rect2(gx, gy, tile, tile), col)
			# 每格内部柔和手绘亮斑与小草丝
			var h: int = (gx * 31 + gy * 17) % 100
			if h < 45:
				var bx: float = float(gx) + 12.0 + float(h % 24)
				var by: float = float(gy) + 14.0 + float((h * 7) % 22)
				var tuft_col := Color("#5CA62E") if even else Color("#8BD654")
				c.draw_line(Vector2(bx, by), Vector2(bx - 3.0, by - 6.0), tuft_col, 2.0, true)
				c.draw_line(Vector2(bx, by), Vector2(bx + 2.5, by - 7.0), tuft_col, 2.0, true)

	# 零星手绘小雏菊与野花
	var flower_cols := [Color("#FFFDF5"), Color("#FEF08A"), Color("#FBCFE8")]
	for i in range(28):
		var fx: float = fmod(float(i * 197 + 63), 1000.0) + 25.0
		var fy: float = fmod(float(i * 131 + 41), 630.0) + 35.0
		c.draw_circle(Vector2(fx, fy), 4.8, OUTLINE * Color(1, 1, 1, 0.35))
		c.draw_circle(Vector2(fx, fy), 3.8, flower_cols[i % flower_cols.size()])
		c.draw_circle(Vector2(fx, fy), 1.8, Color("#F59E0B"))

	# 2. 当阳河（暖黄沙滩岸 + 深浅水蓝层次 + 动态白色波纹）
	var river_bank := PackedVector2Array([
		Vector2(558, -10), Vector2(638, -10), Vector2(658, 230), Vector2(626, 460),
		Vector2(656, 710), Vector2(564, 710), Vector2(542, 460), Vector2(572, 230)
	])
	var river_water := PackedVector2Array([
		Vector2(569, -10), Vector2(627, -10), Vector2(647, 230), Vector2(615, 460),
		Vector2(645, 710), Vector2(575, 710), Vector2(553, 460), Vector2(583, 230)
	])
	var river_deep := PackedVector2Array([
		Vector2(582, -10), Vector2(614, -10), Vector2(634, 230), Vector2(602, 460),
		Vector2(632, 710), Vector2(588, 710), Vector2(566, 460), Vector2(596, 230)
	])
	c.draw_colored_polygon(river_bank, Color("#E7C686"))
	c.draw_polyline(river_bank, OUTLINE * Color(1, 1, 1, 0.45), 2.5, true)
	c.draw_colored_polygon(river_water, Color("#38BDF8"))
	c.draw_colored_polygon(river_deep, Color("#0EA5E9"))
	for ry in range(28, 680, 40):
		var wx: float = 598.0 + sin(ry * 0.014) * 18.0 + sin(anim_time * 2.5 + ry * 0.06) * 7.0
		c.draw_arc(Vector2(wx, ry), 9.0, 0.2, PI - 0.2, 10, Color(1, 1, 1, 0.78), 2.4, true)

	# 东侧汉水碧波渡口
	c.draw_rect(Rect2(1042, 0, 16, 700), Color("#E7C686"))
	c.draw_rect(Rect2(1056, 0, 84, 700), Color("#22B2EE"))
	c.draw_rect(Rect2(1078, 0, 62, 700), Color("#0EA5E9"))
	for ey in range(38, 675, 48):
		var ex: float = 1096.0 + sin(anim_time * 2.2 + ey * 0.08) * 6.0
		c.draw_arc(Vector2(ex, ey), 9.0, 0.2, PI - 0.2, 10, Color(1, 1, 1, 0.68), 2.4, true)

	# 3. 暖棕粗边圆润手绘石板路 + 鹅卵石纹理点缀
	for lane_v in GameData.LANES:
		var pts := PackedVector2Array(lane_v)
		c.draw_polyline(pts, Color("#5A391E"), 52.0, true)
		c.draw_polyline(pts, Color("#C69352"), 45.0, true)
		c.draw_polyline(pts, Color("#E9C688"), 38.0, true)
		c.draw_polyline(pts, Color("#F6DFB0"), 22.0, true)
		# 沿路铺设圆润小石板装饰
		for s_idx in range(pts.size() - 1):
			var a: Vector2 = pts[s_idx]
			var b: Vector2 = pts[s_idx + 1]
			var seg_len: float = a.distance_to(b)
			var steps: int = int(seg_len / 34.0)
			for k in range(1, steps):
				var t: float = float(k) / float(steps)
				var p: Vector2 = a.lerp(b, t)
				if abs(p.x - 600.0) < 48.0:
					continue
				var side_off: float = 8.0 if ((s_idx + k) % 2 == 0) else -8.0
				var sp := p + Vector2(0.0, side_off)
				_draw_ellipse(c, sp, 7.5, 4.5, Color("#D4AE6E"))
				_draw_ellipse(c, sp + Vector2(-1, -1), 5.5, 3.0, Color("#F5E2BC"))

	# 4. 三座立体手绘木桥
	for by in [110.0, 350.0, 595.0]:
		_draw_cute_bridge(c, Vector2(600.0, by))

	# 5. 汉津渡口：主公营帐 + 小木舟 + 飘动「刘」字旗
	_draw_hanjin_dock(c, anim_time)

	# 6. 西侧三路入口木牌（当阳山 / 长坂坡 / 汉水岸）
	var font := ThemeDB.fallback_font
	var signs := [
		{"pos": Vector2(10, 102), "txt": "当阳山"},
		{"pos": Vector2(10, 337), "txt": "长坂坡"},
		{"pos": Vector2(10, 572), "txt": "汉水岸"}
	]
	for s in signs:
		var sp: Vector2 = s["pos"]
		_draw_cute_pill(c, Rect2(sp, Vector2(64, 26)), Color("#DC2626"), Color("#FDE68A"))
		c.draw_string(font, sp + Vector2(9, 18), str(s["txt"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#FFFFFF"))

	_draw_cute_pill(c, Rect2(564, 282, 72, 24), Color("#B45309"), Color("#FDE68A"))
	c.draw_string(font, Vector2(576, 299), "长坂桥", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#FFFFFF"))

	# 7. 厚涂蓬松手绘风格卡通大树
	for t in TREES:
		_draw_cute_tree(c, t["pos"], float(t["r"]), int(t["type"]))


static func draw_pad(c: CanvasItem, pos: Vector2, occupied: bool, selected: bool, placing: bool, hovered: bool, anim_time: float) -> void:
	# 脚下柔和地面阴影
	_draw_ellipse(c, pos + Vector2(0, 10), 28.0, 14.0, Color(0.12, 0.28, 0.08, 0.36))

	# 选中或可放置状态的光环
	if selected:
		var pulse: float = 29.0 + sin(anim_time * 6.0) * 2.5
		c.draw_arc(pos + Vector2(0, 2), pulse, 0.0, TAU, 32, Color("#FACC15"), 3.2, true)
	elif placing and not occupied:
		var pulse: float = 27.0 + sin(anim_time * 7.0) * 2.2
		var glow := Color("#4ADE80") if hovered else Color("#22C55E")
		c.draw_circle(pos + Vector2(0, 2), pulse, Color(glow.r, glow.g, glow.b, 0.25 if hovered else 0.14))
		c.draw_arc(pos + Vector2(0, 2), pulse, 0.0, TAU, 28, glow, 2.8, true)

	var pad_tex := get_prop_tex("pad")
	if pad_tex != null:
		var sz: float = 58.0 if (hovered and placing and not occupied) else 54.0
		var tint := Color(1.12, 1.12, 0.95, 1.0) if selected else (Color(0.92, 1.15, 0.92, 1.0) if (placing and not occupied) else Color.WHITE)
		c.draw_texture_rect(pad_tex, Rect2(pos - Vector2(sz * 0.5, sz * 0.5 - 2.0), Vector2(sz, sz)), false, tint)
		if not occupied:
			var plus_col := Color("#16A34A") if placing else Color("#B45309")
			c.draw_line(pos + Vector2(-6, -2), pos + Vector2(6, -2), plus_col, 2.8, true)
			c.draw_line(pos + Vector2(0, -8), pos + Vector2(0, 4), plus_col, 2.8, true)
		return

	# 兜底绘制
	c.draw_circle(pos, 21.5, OUTLINE)
	c.draw_circle(pos, 19.0, Color("#D9A043"))
	c.draw_circle(pos, 15.5, CREAM)


static func _draw_cute_bridge(c: CanvasItem, center: Vector2) -> void:
	var r := Rect2(center - Vector2(48, 25), Vector2(96, 50))
	c.draw_rect(Rect2(r.position + Vector2(3, 9), r.size), Color(0.05, 0.30, 0.50, 0.38))
	c.draw_rect(r.grow(2.5), OUTLINE)
	c.draw_rect(r, Color("#B97438"))
	c.draw_rect(Rect2(r.position + Vector2(0, 4), Vector2(r.size.x, r.size.y - 8)), Color("#CE8848"))
	for bx in range(int(r.position.x) + 12, int(r.end.x) - 4, 14):
		c.draw_line(Vector2(bx, r.position.y + 4), Vector2(bx, r.end.y - 4), Color("#7A461C"), 2.2)
	c.draw_rect(Rect2(r.position.x, r.position.y - 4, r.size.x, 8), OUTLINE)
	c.draw_rect(Rect2(r.position.x + 1, r.position.y - 3, r.size.x - 2, 6), Color("#E8A960"))
	c.draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x, 8), OUTLINE)
	c.draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 6), Color("#E8A960"))


static func _draw_hanjin_dock(c: CanvasItem, anim_time: float) -> void:
	var dock := Rect2(1036, 296, 68, 108)
	c.draw_rect(Rect2(dock.position + Vector2(3, 8), dock.size), Color(0.05, 0.32, 0.52, 0.38))
	c.draw_rect(dock.grow(2.5), OUTLINE)
	c.draw_rect(dock, Color("#B97438"))
	for dy in range(int(dock.position.y) + 12, int(dock.end.y) - 4, 14):
		c.draw_line(Vector2(dock.position.x + 3, dy), Vector2(dock.end.x - 3, dy), Color("#7A461C"), 2.0)

	# 两艘漂浮的小帆船
	for i in range(2):
		var by: float = (322.0 if i == 0 else 378.0) + sin(anim_time * 2.8 + float(i) * 2.0) * 3.0
		var bp := Vector2(1118.0, by)
		_draw_ellipse(c, bp + Vector2(0, 4), 19.0, 10.5, Color(0.04, 0.25, 0.42, 0.35))
		_draw_ellipse(c, bp, 18.5, 10.2, OUTLINE)
		_draw_ellipse(c, bp, 15.8, 8.2, Color("#B46B34"))
		_draw_ellipse(c, bp + Vector2(0, -1), 9.2, 5.5, Color("#FFFDF5"))

	# 飘动明绿「刘」字旗
	var wave: float = sin(anim_time * 5.0) * 4.0
	c.draw_line(Vector2(1050, 304), Vector2(1050, 248), OUTLINE, 6.0)
	c.draw_line(Vector2(1050, 304), Vector2(1050, 250), Color("#F59E0B"), 3.0)
	var flag := PackedVector2Array([
		Vector2(1052, 250),
		Vector2(1100, 255 + wave),
		Vector2(1094, 287 + wave * 0.8),
		Vector2(1052, 284)
	])
	c.draw_colored_polygon(flag, Color("#16A34A"))
	c.draw_polyline(flag, OUTLINE, 2.5, true)
	c.draw_string(ThemeDB.fallback_font, Vector2(1062, 276 + wave * 0.4), "刘", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#FEF08A"))

	_draw_cute_pill(c, Rect2(1030, 408, 78, 24), Color("#15803D"), Color("#FDE68A"))
	c.draw_string(ThemeDB.fallback_font, Vector2(1041, 425), "汉津渡口", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#FFFFFF"))


static func _draw_cute_tree(c: CanvasItem, pos: Vector2, r: float, kind: int) -> void:
	_draw_ellipse(c, pos + Vector2(4, r * 0.52), r * 0.96, r * 0.40, Color(0.14, 0.32, 0.10, 0.36))
	c.draw_rect(Rect2(pos.x - 6, pos.y + 2, 12, r * 0.54), OUTLINE)
	c.draw_rect(Rect2(pos.x - 3.5, pos.y + 3, 7, r * 0.50), Color("#9A5B2C"))
	var shadow_c := Color("#257A39") if kind == 0 else Color("#2B9348")
	var base_c := Color("#34A853") if kind == 0 else Color("#4ADE80")
	var mid_c := Color("#52CC6A") if kind == 0 else Color("#72E882")
	var hi_c := Color("#98F5AC") if kind == 0 else Color("#BBF7D0")

	var puffs := [
		{"off": Vector2(-r * 0.42, -r * 0.06), "rad": r * 0.58},
		{"off": Vector2(r * 0.42, -r * 0.04), "rad": r * 0.55},
		{"off": Vector2(0.0, -r * 0.42), "rad": r * 0.68}
	]
	for pf in puffs:
		c.draw_circle(pos + pf["off"], float(pf["rad"]) + 2.8, OUTLINE)
	for pf in puffs:
		c.draw_circle(pos + pf["off"], float(pf["rad"]), shadow_c)
	for pf in puffs:
		c.draw_circle(pos + pf["off"] + Vector2(-1.5, -2.5), float(pf["rad"]) * 0.90, base_c)
	for pf in puffs:
		c.draw_circle(pos + pf["off"] + Vector2(-3.0, -4.5), float(pf["rad"]) * 0.66, mid_c)
	c.draw_circle(pos + Vector2(-r * 0.18, -r * 0.62), r * 0.28, hi_c)


static func _draw_cute_pill(c: CanvasItem, rect: Rect2, bg: Color, border: Color) -> void:
	c.draw_rect(rect.grow(2.5), OUTLINE)
	c.draw_rect(rect.grow(1.2), border)
	c.draw_rect(rect, bg)


static func _draw_ellipse(c: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 24
	for i in range(segs):
		var a: float = TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, col)


# ==================== PvZ 全身 Q 版手绘武将 & 曹军敌兵 ====================

static func draw_character(
	c: CanvasItem,
	char_id: String,
	pos: Vector2,
	sc: float,
	anim_time: float,
	atk_anim: float,
	facing: float,
	tint: Color = Color.WHITE,
	base_offset: Vector2 = Vector2.ZERO
) -> void:
	var hero_tex := get_hero_tex(char_id)
	if hero_tex != null:
		# 1. 我方名将：PvZ 风格弹性呼吸 + 攻击前冲挥砍 + 自动面向敌人翻转
		var phase: float = anim_time * 4.2 + pos.x * 0.03
		var breathe: float = sin(phase) * 0.045
		var atk_stretch: float = atk_anim * 0.16
		var sx: float = (1.0 - breathe + atk_stretch) * (1.0 if facing >= 0.0 else -1.0)
		var sy: float = 1.0 + breathe - atk_stretch * 0.45
		var lunge_x: float = atk_anim * 10.0 * (1.0 if facing >= 0.0 else -1.0) * sc
		var jump_y: float = -8.0 * atk_anim * sc
		var tilt: float = (sin(phase * 0.5) * 0.035 + atk_anim * 0.18) * (1.0 if facing >= 0.0 else -1.0)

		# 脚下柔和地面投影
		_draw_ellipse(c, pos + Vector2(0, 6.0 * sc), 24.0 * sc, 9.0 * sc, Color(0.10, 0.22, 0.06, 0.36))

		var sz: float = 84.0 * sc
		var pivot := base_offset + pos + Vector2(lunge_x, 8.0 * sc + jump_y)
		c.draw_set_transform(pivot, tilt, Vector2(sx, sy))
		c.draw_texture_rect(hero_tex, Rect2(-sz * 0.5, -sz * 0.94, sz, sz), false, tint)
		c.draw_set_transform(base_offset, 0.0, Vector2.ONE)

		if atk_anim > 0.1:
			c.draw_arc(pos + Vector2(0, -24.0 * sc), 32.0 * sc + atk_anim * 8.0, 0.0, TAU, 28, Color(1.0, 0.88, 0.28, atk_anim * 0.65), 3.0, true)
		return

	# 2. 曹军 6 大兵种：PvZ 风格全身 Q 版手绘精灵 + 蹒跚摇摆步伐
	var enemy_tex := get_enemy_tex(char_id)
	if enemy_tex != null:
		var is_boss: bool = (char_id == "lubu")
		var is_chariot: bool = (char_id == "chariot")
		var is_cavalry: bool = (char_id == "cavalry")

		var walk_spd: float = 12.0 if is_cavalry else (7.0 if is_chariot else 9.5)
		var walk_phase: float = anim_time * walk_spd + pos.x * 0.06
		var waddle_rot: float = sin(walk_phase) * (0.04 if is_chariot else (0.075 if is_cavalry else 0.095))
		var squash: float = abs(sin(walk_phase)) * (0.04 if is_chariot else 0.07)
		var sx: float = 1.0 + squash * 0.6
		var sy: float = 1.0 - squash * 0.5

		var base_sz: float = 96.0 if is_boss else (74.0 if (is_cavalry or is_chariot) else 66.0)
		var sz: float = base_sz * sc

		# Boss 脚下威压紫金光环 + 柔和阴影
		if is_boss:
			c.draw_arc(pos + Vector2(0, 6.0 * sc), 34.0 * sc + sin(anim_time * 5.0) * 2.5, 0.0, TAU, 32, Color("#A855F7", 0.72), 3.2, true)
		_draw_ellipse(c, pos + Vector2(0, 6.0 * sc), sz * 0.32, sz * 0.12, Color(0.10, 0.20, 0.07, 0.36))

		var pivot := base_offset + pos + Vector2(0.0, 8.0 * sc)
		c.draw_set_transform(pivot, waddle_rot, Vector2(sx, sy))
		c.draw_texture_rect(enemy_tex, Rect2(-sz * 0.5, -sz * 0.94, sz, sz), false, tint)
		c.draw_set_transform(base_offset, 0.0, Vector2.ONE)
		return

	# 兜底：若未来新增未配图的兵种
	c.draw_circle(pos, 16.0 * sc + 2.5, OUTLINE)
	c.draw_circle(pos, 16.0 * sc, Color("#64748B") * tint)


# ==================== 明快卡通冷兵器攻击特效与羽箭 ====================

static func draw_projectile(c: CanvasItem, p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var dir: Vector2 = p.get("dir", Vector2.RIGHT)
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var perp := Vector2(-dir.y, dir.x)
	var kind: String = str(p["attack_type"])

	match kind:
		"sniper":
			var tail := pos - dir * 20.0
			var head := pos + dir * 12.0
			c.draw_line(tail, head, OUTLINE, 5.2, true)
			c.draw_line(tail, head, Color("#F59E0B"), 2.6, true)
			var tip_poly := PackedVector2Array([
				head + dir * 8.0,
				head - dir * 2.0 + perp * 5.0,
				head - dir * 2.0 - perp * 5.0
			])
			c.draw_colored_polygon(tip_poly, Color("#FDE047"))
			c.draw_polyline(tip_poly, OUTLINE, 1.6, true)
			c.draw_line(tail, tail - dir * 7.0 + perp * 5.0, Color("#FFFFFF"), 2.8, true)
			c.draw_line(tail, tail - dir * 7.0 - perp * 5.0, Color("#FFFFFF"), 2.8, true)
		_:
			c.draw_circle(pos, 6.5, OUTLINE)
			c.draw_circle(pos, 4.5, p["color"])


static func draw_melee_strike(c: CanvasItem, fx: Dictionary) -> void:
	var p_ratio: float = clamp(float(fx["t"]) / float(fx["dur"]), 0.0, 1.0)
	var alpha: float = 1.0 - p_ratio
	var p0: Vector2 = fx["p0"]
	var p1: Vector2 = fx["p1"]
	var dir: Vector2 = (p1 - p0).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var perp := Vector2(-dir.y, dir.x)
	var weapon: String = str(fx["weapon"])

	match weapon:
		"cleave":
			var ang: float = dir.angle()
			var slash_r: float = lerpf(26.0, 52.0, p_ratio)
			var col := Color(0.14, 0.85, 0.95, alpha)
			var hi := Color(1.0, 1.0, 1.0, alpha)
			c.draw_arc(p1 - dir * 14.0, slash_r, ang - 1.15, ang + 1.15, 20, OUTLINE * Color(1, 1, 1, alpha * 0.75), 10.0, true)
			c.draw_arc(p1 - dir * 14.0, slash_r, ang - 1.15, ang + 1.15, 20, col, 6.2, true)
			c.draw_arc(p1 - dir * 14.0, slash_r + 2.0, ang - 0.95, ang + 0.95, 16, hi, 2.8, true)
			c.draw_line(p0, p1, Color(0.22, 0.88, 0.98, alpha * 0.42), 3.6, true)
		"heavy":
			var pts := PackedVector2Array()
			var segs := 8
			for i in range(segs + 1):
				var t: float = float(i) / float(segs)
				var wave: float = sin(t * TAU * 2.0) * 6.5 * (1.0 - t * 0.3)
				pts.append(p0.lerp(p1, t) + perp * wave)
			c.draw_polyline(pts, OUTLINE * Color(1, 1, 1, alpha * 0.82), 7.5, true)
			c.draw_polyline(pts, Color(1.0, 0.78, 0.18, alpha), 4.0, true)
			c.draw_arc(p1, lerpf(10.0, 38.0, p_ratio), 0.0, TAU, 20, Color(1.0, 0.65, 0.10, alpha), 3.4, true)
		"rapid":
			var tip_end := p1 + dir * 12.0
			c.draw_line(p0, tip_end, OUTLINE * Color(1, 1, 1, alpha * 0.82), 6.2, true)
			c.draw_line(p0, tip_end, Color(0.96, 0.99, 1.0, alpha), 3.4, true)
			var red_pos := p0.lerp(p1, 0.75)
			c.draw_circle(red_pos, 5.5 * (1.0 - p_ratio * 0.4), Color(0.95, 0.24, 0.24, alpha))
			c.draw_line(p1 - perp * 12.0, p1 + perp * 12.0, Color(0.90, 0.97, 1.0, alpha), 2.8, true)
