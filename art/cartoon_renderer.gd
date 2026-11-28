class_name CartoonRenderer
extends RefCounted

# 《保卫萝卜》清新明快卡通风：嫩绿微格草地 + 奶油黄圆润石板路 + 湛蓝波光河 + 卡通名将棋子
const OUTLINE := Color("#3B2818")
const GOLD_BRIGHT := Color("#F59E0B")
const CREAM := Color("#FFFDF5")

static var _token_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}

const TREES := [
	{"pos": Vector2(68, 52), "r": 25.0, "type": 0},
	{"pos": Vector2(124, 44), "r": 19.0, "type": 1},
	{"pos": Vector2(248, 54), "r": 24.0, "type": 0},
	{"pos": Vector2(442, 48), "r": 26.0, "type": 1},
	{"pos": Vector2(684, 48), "r": 24.0, "type": 0},
	{"pos": Vector2(884, 60), "r": 26.0, "type": 1},
	{"pos": Vector2(968, 165), "r": 23.0, "type": 0},
	{"pos": Vector2(362, 255), "r": 21.0, "type": 1},
	{"pos": Vector2(534, 232), "r": 20.0, "type": 0},
	{"pos": Vector2(214, 434), "r": 22.0, "type": 0},
	{"pos": Vector2(768, 464), "r": 21.0, "type": 1},
	{"pos": Vector2(96, 652), "r": 25.0, "type": 0},
	{"pos": Vector2(276, 650), "r": 24.0, "type": 1},
	{"pos": Vector2(474, 656), "r": 25.0, "type": 0},
	{"pos": Vector2(732, 654), "r": 24.0, "type": 1},
	{"pos": Vector2(934, 618), "r": 26.0, "type": 0},
	{"pos": Vector2(984, 534), "r": 21.0, "type": 1}
]


static func get_portrait_tex(char_id: String) -> Texture2D:
	if _portrait_cache.has(char_id):
		return _portrait_cache[char_id]
	var path := "res://assets/portrait_%s.png" % char_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_portrait_cache[char_id] = tex
		return tex
	return null


static func get_token_tex(char_id: String) -> Texture2D:
	if _token_cache.has(char_id):
		return _token_cache[char_id]
	var path := "res://assets/token_%s.png" % char_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_token_cache[char_id] = tex
		return tex
	return null


static func draw_map(c: CanvasItem, anim_time: float) -> void:
	# 1. 保卫萝卜标志性：明亮嫩绿棋盘草格（一眼看清空间结构）
	var tile: int = 50
	for gx in range(0, int(GameData.MAP_SIZE.x), tile):
		for gy in range(0, int(GameData.MAP_SIZE.y), tile):
			var even: bool = (((gx / tile) + (gy / tile)) % 2 == 0)
			var col := Color("#8AD454") if even else Color("#7DC849")
			c.draw_rect(Rect2(gx, gy, tile, tile), col)

	# 零星可爱小雏菊与三叶草
	for i in range(24):
		var fx: float = fmod(float(i * 197 + 63), 1000.0) + 25.0
		var fy: float = fmod(float(i * 131 + 41), 630.0) + 35.0
		c.draw_circle(Vector2(fx, fy), 4.0, Color("#FFFDF5"))
		c.draw_circle(Vector2(fx, fy), 2.0, Color("#FACC15"))

	# 2. 明亮天蓝当阳河（可爱浅黄沙滩边 + 清澈水蓝 + 白色波浪弧）
	var river_bank := PackedVector2Array([
		Vector2(560, -10), Vector2(636, -10), Vector2(656, 230), Vector2(624, 460),
		Vector2(654, 710), Vector2(566, 710), Vector2(544, 460), Vector2(574, 230)
	])
	var river_water := PackedVector2Array([
		Vector2(570, -10), Vector2(626, -10), Vector2(646, 230), Vector2(614, 460),
		Vector2(644, 710), Vector2(576, 710), Vector2(554, 460), Vector2(584, 230)
	])
	c.draw_colored_polygon(river_bank, Color("#F2D29B"))
	c.draw_colored_polygon(river_water, Color("#38BDF8"))
	for ry in range(28, 680, 44):
		var wx: float = 598.0 + sin(ry * 0.014) * 18.0 + sin(anim_time * 2.5 + ry * 0.06) * 7.0
		c.draw_arc(Vector2(wx, ry), 9.0, 0.2, PI - 0.2, 10, Color(1, 1, 1, 0.72), 2.5, true)

	# 东侧汉水碧波渡口
	c.draw_rect(Rect2(1044, 0, 14, 700), Color("#F2D29B"))
	c.draw_rect(Rect2(1056, 0, 84, 700), Color("#22B2EE"))
	for ey in range(38, 675, 52):
		var ex: float = 1096.0 + sin(anim_time * 2.2 + ey * 0.08) * 6.0
		c.draw_arc(Vector2(ex, ey), 9.0, 0.2, PI - 0.2, 10, Color(1, 1, 1, 0.65), 2.4, true)

	# 3. 保卫萝卜经典奶油黄圆润石板路（暖棕粗边 + 奶油黄底 + 奶白高光）
	for lane_v in GameData.LANES:
		var pts := PackedVector2Array(lane_v)
		c.draw_polyline(pts, Color("#8D6137"), 48.0, true)
		c.draw_polyline(pts, Color("#F6D99A"), 40.0, true)
		c.draw_polyline(pts, Color("#FCEBC2"), 24.0, true)

	# 4. 三座圆润可爱的木桥
	for by in [110.0, 350.0, 595.0]:
		_draw_cute_bridge(c, Vector2(600.0, by))

	# 5. 汉津渡口：可爱主公营帐 + 撤退小木舟 + 飘动「刘」字旗
	_draw_hanjin_dock(c, anim_time)

	# 6. 西侧三路入口可爱红牌（当阳山 / 长坂坡 / 汉水岸）
	var font := ThemeDB.fallback_font
	var signs := [
		{"pos": Vector2(10, 102), "txt": "当阳山"},
		{"pos": Vector2(10, 337), "txt": "长坂坡"},
		{"pos": Vector2(10, 572), "txt": "汉水岸"}
	]
	for s in signs:
		var sp: Vector2 = s["pos"]
		_draw_cute_pill(c, Rect2(sp, Vector2(64, 26)), Color("#EF4444"), Color("#FFFDF5"))
		c.draw_string(font, sp + Vector2(9, 18), str(s["txt"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#FFFFFF"))

	_draw_cute_pill(c, Rect2(564, 284, 72, 24), Color("#D97706"), Color("#FFFDF5"))
	c.draw_string(font, Vector2(576, 301), "长坂桥", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#FFFFFF"))

	# 7. Q 弹饱满的保卫萝卜风蓬松小树
	for t in TREES:
		_draw_cute_tree(c, t["pos"], float(t["r"]), int(t["type"]))


static func _draw_cute_bridge(c: CanvasItem, center: Vector2) -> void:
	var r := Rect2(center - Vector2(46, 24), Vector2(92, 48))
	c.draw_rect(Rect2(r.position + Vector2(3, 8), r.size), Color(0.05, 0.35, 0.55, 0.35))
	c.draw_rect(r.grow(2.5), OUTLINE)
	c.draw_rect(r, Color("#C98344"))
	for bx in range(int(r.position.x) + 12, int(r.end.x) - 4, 14):
		c.draw_line(Vector2(bx, r.position.y + 4), Vector2(bx, r.end.y - 4), Color("#945A28"), 2.0)
	c.draw_rect(Rect2(r.position.x, r.position.y - 3, r.size.x, 7), Color("#E8A960"))
	c.draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x, 7), Color("#E8A960"))


static func _draw_hanjin_dock(c: CanvasItem, anim_time: float) -> void:
	var dock := Rect2(1038, 298, 66, 104)
	c.draw_rect(Rect2(dock.position + Vector2(3, 8), dock.size), Color(0.05, 0.35, 0.55, 0.35))
	c.draw_rect(dock.grow(2.5), OUTLINE)
	c.draw_rect(dock, Color("#C98344"))

	# 两艘漂浮的可爱小帆船
	for i in range(2):
		var by: float = (322.0 if i == 0 else 376.0) + sin(anim_time * 2.8 + float(i) * 2.0) * 3.0
		var bp := Vector2(1118.0, by)
		_draw_ellipse(c, bp, 18.0, 10.0, OUTLINE)
		_draw_ellipse(c, bp, 15.5, 8.0, Color("#B46B34"))
		_draw_ellipse(c, bp + Vector2(0, -1), 9.0, 5.5, Color("#FFFDF5"))

	# 飘动明绿「刘」字小旗
	var wave: float = sin(anim_time * 5.0) * 4.0
	c.draw_line(Vector2(1050, 304), Vector2(1050, 250), OUTLINE, 5.5)
	c.draw_line(Vector2(1050, 304), Vector2(1050, 252), Color("#F59E0B"), 2.8)
	var flag := PackedVector2Array([
		Vector2(1052, 252),
		Vector2(1098, 256 + wave),
		Vector2(1093, 286 + wave * 0.8),
		Vector2(1052, 284)
	])
	c.draw_colored_polygon(flag, Color("#22C55E"))
	c.draw_polyline(flag, OUTLINE, 2.2, true)
	c.draw_string(ThemeDB.fallback_font, Vector2(1062, 276 + wave * 0.4), "刘", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#FEF08A"))

	_draw_cute_pill(c, Rect2(1032, 408, 76, 24), Color("#16A34A"), Color("#FFFDF5"))
	c.draw_string(ThemeDB.fallback_font, Vector2(1042, 425), "汉津渡口", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#FFFFFF"))


static func _draw_cute_tree(c: CanvasItem, pos: Vector2, r: float, kind: int) -> void:
	_draw_ellipse(c, pos + Vector2(3, r * 0.50), r * 0.90, r * 0.38, Color(0.18, 0.38, 0.14, 0.32))
	c.draw_rect(Rect2(pos.x - 5, pos.y + 2, 10, r * 0.52), OUTLINE)
	c.draw_rect(Rect2(pos.x - 3, pos.y + 3, 6, r * 0.48), Color("#A16236"))
	var base_c := Color("#34A853") if kind == 0 else Color("#4ADE80")
	var mid_c := Color("#4CC466") if kind == 0 else Color("#6EE77B")
	var hi_c := Color("#86EFAC") if kind == 0 else Color("#BBF7D0")

	var puffs := [
		{"off": Vector2(-r * 0.40, -r * 0.08), "rad": r * 0.58},
		{"off": Vector2(r * 0.40, -r * 0.06), "rad": r * 0.54},
		{"off": Vector2(0.0, -r * 0.40), "rad": r * 0.66}
	]
	for pf in puffs:
		c.draw_circle(pos + pf["off"], float(pf["rad"]) + 2.5, OUTLINE)
	for pf in puffs:
		c.draw_circle(pos + pf["off"], float(pf["rad"]), base_c)
	for pf in puffs:
		c.draw_circle(pos + pf["off"] + Vector2(-2, -3), float(pf["rad"]) * 0.74, mid_c)
	c.draw_circle(pos + Vector2(-r * 0.16, -r * 0.58), r * 0.30, hi_c)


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


# ==================== 卡通名将棋子 & 萌系曹军小兵 ====================

static func draw_character(
	c: CanvasItem,
	char_id: String,
	pos: Vector2,
	sc: float,
	anim_time: float,
	atk_anim: float,
	_facing: float,
	tint: Color = Color.WHITE
) -> void:
	var jump: float = -6.0 * atk_anim * sc
	var p := pos + Vector2(0, jump)

	# 1. 我方名将：刚画好的精致卡通头像圆形棋子 + 亮白金环
	var tok := get_token_tex(char_id)
	if tok != null:
		_draw_ellipse(c, pos + Vector2(0, 18 * sc), 23.0 * sc, 8.5 * sc, Color(0.12, 0.22, 0.08, 0.38))
		var sz: float = 54.0 * sc
		var rect := Rect2(p - Vector2(sz * 0.5, sz * 0.5 + 4.0 * sc), Vector2(sz, sz))
		c.draw_circle(p + Vector2(0, -4.0 * sc), sz * 0.49, CREAM)
		c.draw_texture_rect(tok, rect, false, tint)
		if atk_anim > 0.05:
			c.draw_arc(p + Vector2(0, -4.0 * sc), sz * 0.52 + atk_anim * 5.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.25, atk_anim * 0.9), 3.0, true)
		return

	# 2. 曹军萌系卡通敌人（清晰武器 + 可爱大眼 + 高对比配色）
	var breath: float = sin(anim_time * 5.5 + pos.x * 0.05) * 1.5 * sc
	_draw_ellipse(c, pos + Vector2(0, 12 * sc), 15.0 * sc, 6.0 * sc, Color(0.14, 0.24, 0.09, 0.35))

	match char_id:
		"yellow_turban":
			_draw_cute_enemy(c, p + Vector2(0, breath), 15.5 * sc, Color("#3B82F6"), Color("#93C5FD"), "刀", tint)
			var h := p + Vector2(12 * sc, 4 * sc + breath)
			c.draw_line(h + Vector2(-2 * sc, 5 * sc), h, Color("#92400E"), 3.2, true)
			var sabre := PackedVector2Array([
				h, h + Vector2(6 * sc, -14 * sc), h + Vector2(12 * sc, -10 * sc), h + Vector2(5 * sc, 1 * sc)
			])
			c.draw_colored_polygon(sabre, Color("#F1F5F9") * tint)
			c.draw_polyline(sabre, OUTLINE, 2.0, true)
		"cavalry":
			_draw_cute_enemy(c, p + Vector2(0, breath), 17.5 * sc, Color("#EF4444"), Color("#FCA5A5"), "骑", tint)
			c.draw_line(p + Vector2(-12 * sc, 2 * sc), p + Vector2(22 * sc, -10 * sc), Color("#92400E"), 3.5, true)
			var tip := PackedVector2Array([
				p + Vector2(28 * sc, -12 * sc), p + Vector2(18 * sc, -13 * sc), p + Vector2(20 * sc, -7 * sc)
			])
			c.draw_colored_polygon(tip, Color("#F8FAFC") * tint)
			c.draw_polyline(tip, OUTLINE, 1.8, true)
		"shield":
			_draw_cute_enemy(c, p + Vector2(0, breath), 18.0 * sc, Color("#475569"), Color("#CBD5E1"), "盾", tint)
			var sh := Rect2(p + Vector2(7 * sc, -10 * sc), Vector2(12 * sc, 19 * sc))
			c.draw_rect(sh.grow(2.0), OUTLINE)
			c.draw_rect(sh, Color("#94A3B8") * tint)
			c.draw_rect(sh, Color("#FACC15"), false, 1.8)
		"drummer":
			_draw_cute_enemy(c, p + Vector2(0, breath), 16.5 * sc, Color("#D97706"), Color("#FDE68A"), "鼓", tint)
			# 醒目红金战鼓
			var dp := p + Vector2(12 * sc, 4 * sc + breath)
			c.draw_circle(dp, 8.5 * sc, OUTLINE)
			c.draw_circle(dp, 6.5 * sc, Color("#DC2626") * tint)
			c.draw_circle(dp, 4.2 * sc, Color("#FEF3C7") * tint)
		"chariot":
			# 运兵轒辒车（木质重甲顶棚 + 双木轮）
			var ch := Rect2(p + Vector2(-19 * sc, -14 * sc + breath * 0.4), Vector2(38 * sc, 22 * sc))
			c.draw_rect(ch.grow(2.2), OUTLINE)
			c.draw_rect(ch, Color("#92400E") * tint)
			c.draw_rect(Rect2(ch.position + Vector2(3, 3), Vector2(ch.size.x - 6, 7)), Color("#B45309") * tint)
			for wx in [-12.0, 12.0]:
				c.draw_circle(p + Vector2(wx * sc, 10 * sc), 6.0 * sc, OUTLINE)
				c.draw_circle(p + Vector2(wx * sc, 10 * sc), 3.8 * sc, Color("#F59E0B") * tint)
			c.draw_string(ThemeDB.fallback_font, p + Vector2(-6 * sc, 3 * sc), "车", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * sc), Color("#FEF3C7"))
		"lubu":
			_draw_cute_enemy(c, p + Vector2(0, breath), 24.0 * sc, Color("#7C3AED"), Color("#FDE047"), "许", tint)
			var gh := p + Vector2(18 * sc, 5 * sc)
			var gb := PackedVector2Array([
				gh, gh + Vector2(5 * sc, -28 * sc), gh + Vector2(17 * sc, -22 * sc), gh + Vector2(12 * sc, -2 * sc)
			])
			c.draw_colored_polygon(gb, Color("#F8FAFC") * tint)
			c.draw_polyline(gb, OUTLINE, 2.4, true)


static func _draw_cute_enemy(c: CanvasItem, p: Vector2, r: float, fill: Color, hi: Color, glyph: String, tint: Color) -> void:
	c.draw_circle(p, r + 2.5, OUTLINE)
	c.draw_circle(p, r, fill * tint)
	c.draw_circle(p + Vector2(-r * 0.25, -r * 0.28), r * 0.35, Color(hi.r, hi.g, hi.b, 0.45))
	var fsize: int = int(round(r * 0.95))
	c.draw_string(ThemeDB.fallback_font, p + Vector2(-fsize * 0.5, fsize * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#FFFFFF") * tint)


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
			var tail := pos - dir * 18.0
			var head := pos + dir * 11.0
			c.draw_line(tail, head, OUTLINE, 4.8, true)
			c.draw_line(tail, head, Color("#F59E0B"), 2.4, true)
			var tip_poly := PackedVector2Array([
				head + dir * 7.0,
				head - dir * 2.0 + perp * 4.5,
				head - dir * 2.0 - perp * 4.5
			])
			c.draw_colored_polygon(tip_poly, Color("#FDE047"))
			c.draw_polyline(tip_poly, OUTLINE, 1.5, true)
			c.draw_line(tail, tail - dir * 6.0 + perp * 4.5, Color("#FFFFFF"), 2.6, true)
			c.draw_line(tail, tail - dir * 6.0 - perp * 4.5, Color("#FFFFFF"), 2.6, true)
		_:
			c.draw_circle(pos, 6.0, OUTLINE)
			c.draw_circle(pos, 4.2, p["color"])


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
			var slash_r: float = lerpf(24.0, 48.0, p_ratio)
			var col := Color(0.14, 0.85, 0.95, alpha)
			var hi := Color(1.0, 1.0, 1.0, alpha)
			c.draw_arc(p1 - dir * 14.0, slash_r, ang - 1.15, ang + 1.15, 20, OUTLINE * Color(1, 1, 1, alpha * 0.75), 9.5, true)
			c.draw_arc(p1 - dir * 14.0, slash_r, ang - 1.15, ang + 1.15, 20, col, 6.0, true)
			c.draw_arc(p1 - dir * 14.0, slash_r + 2.0, ang - 0.95, ang + 0.95, 16, hi, 2.5, true)
			c.draw_line(p0, p1, Color(0.22, 0.88, 0.98, alpha * 0.40), 3.5, true)
		"heavy":
			var pts := PackedVector2Array()
			var segs := 8
			for i in range(segs + 1):
				var t: float = float(i) / float(segs)
				var wave: float = sin(t * TAU * 2.0) * 6.0 * (1.0 - t * 0.3)
				pts.append(p0.lerp(p1, t) + perp * wave)
			c.draw_polyline(pts, OUTLINE * Color(1, 1, 1, alpha * 0.8), 7.0, true)
			c.draw_polyline(pts, Color(1.0, 0.78, 0.18, alpha), 3.8, true)
			c.draw_arc(p1, lerpf(8.0, 34.0, p_ratio), 0.0, TAU, 20, Color(1.0, 0.65, 0.10, alpha), 3.2, true)
		"rapid":
			var tip_end := p1 + dir * 10.0
			c.draw_line(p0, tip_end, OUTLINE * Color(1, 1, 1, alpha * 0.8), 6.0, true)
			c.draw_line(p0, tip_end, Color(0.96, 0.99, 1.0, alpha), 3.2, true)
			var red_pos := p0.lerp(p1, 0.75)
			c.draw_circle(red_pos, 5.2 * (1.0 - p_ratio * 0.4), Color(0.95, 0.24, 0.24, alpha))
			c.draw_line(p1 - perp * 11.0, p1 + perp * 11.0, Color(0.90, 0.97, 1.0, alpha), 2.5, true)
