extends Node3D

# 《胡闹厨房》风格精致 3D 微缩沙盘大厅
# 细腻感来源：SSAO 环境光遮蔽 + 柔和阴影 + 泛光 + 移轴景深 + 大量小细节（草丛/花/石子路/灯笼/栅栏/篝火粒子）

const STAGES := [
	{"id": "changbanpo", "num": "1", "name": "长坂坡", "pos": Vector3(-2.6, 0.0, 1.4), "unlocked": true, "scene": "res://ui/main.tscn", "color": Color("#2FBF5B")},
	{"id": "chibi", "num": "2", "name": "赤壁", "pos": Vector3(4.2, 0.0, -2.4), "unlocked": false, "scene": "", "color": Color("#E5484D")},
	{"id": "jieting", "num": "3", "name": "街亭", "pos": Vector3(6.0, 0.0, 3.6), "unlocked": false, "scene": "", "color": Color("#A15CF0")}
]

const ROAD_PTS := [
	Vector3(-7.2, 0, 1.8), Vector3(-2.6, 0, 1.4), Vector3(-0.7, 0, -0.3),
	Vector3(2.9, 0, -0.3), Vector3(4.2, 0, -2.4), Vector3(6.0, 0, 3.6)
]
const RIVER_X := 1.1
const RIVER_HW := 1.15
const BRIDGE_Z := -0.3
const BRIDGE_X0 := -0.45
const BRIDGE_X1 := 2.65
const BOARD_HW := 11.6
const BOARD_HD := 7.6
const CAMP_C := Vector2(-7.6, -0.4)
const FORT_C := Vector2(8.4, 4.4)

const WATER_SHADER := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform vec3 deep_col = vec3(0.07, 0.38, 0.64);
uniform vec3 shallow_col = vec3(0.24, 0.64, 0.80);
void vertex() {
	VERTEX.y += sin(VERTEX.z * 2.6 + TIME * 1.8) * 0.012;
}
void fragment() {
	float edge = abs(UV.x - 0.5) * 2.0;
	vec3 col = mix(deep_col, shallow_col, smoothstep(0.25, 0.9, edge));
	float wave = sin(UV.y * 140.0 - TIME * 2.6 + sin(UV.x * 9.0 + TIME) * 1.8);
	float streak = smoothstep(0.93, 1.0, wave) * (1.0 - edge * 0.6);
	float foam = smoothstep(0.80, 0.98, edge + sin(UV.y * 90.0 + TIME * 1.5) * 0.04);
	col = mix(col, vec3(1.0), clamp(streak * 0.45 + foam * 0.8, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
}
"""

var _rng := RandomNumberGenerator.new()
var _cam: Camera3D
var _grass_tex: NoiseTexture2D

var _car: Node3D
var _car_body: Node3D
var _car_flag: Node3D
var _wheels: Array[Node3D] = []
var _boats: Array[Node3D] = []
var _stage_rings: Array[MeshInstance3D] = []
var _flags: Array[Node3D] = []
var _trees: Array[Node3D] = []
var _heroes: Array[Sprite3D] = []
var _clouds: Array[Node3D] = []
var _flames: Array[MeshInstance3D] = []
var _campfire_light: OmniLight3D

var _car_vel := Vector3.ZERO
var _car_yaw := 0.0
var _path: Array[Vector3] = []
var _auto_enter_idx := -1
var _nearby_idx := -1
var _anim_time := 0.0

var _smoke_puffs: Array[Dictionary] = []
var _smoke_timer := 0.0
var _smoke_mesh: SphereMesh
var _smoke_mat: StandardMaterial3D

var _hud: CanvasLayer
var _stage_tags: Array[PanelContainer] = []
var _enter_btn: Button


func _ready() -> void:
	_rng.seed = 20261127
	_smoke_mesh = SphereMesh.new()
	_smoke_mesh.radius = 0.2
	_smoke_mesh.height = 0.4
	_smoke_mat = _mat(Color("#F8FAFC"), 1.0, 0.0)

	_setup_environment()
	_build_board()
	_build_river()
	_build_road()
	_build_bridge()
	_build_camp()
	_build_boats()
	_build_fort()
	_build_stage_pedestals()
	_build_lanterns()
	_build_ground_details()
	_build_trees()
	_build_clouds()
	_build_carriage()
	_build_minimal_overlay()


# ==================== 光照 / 后期 / 镜头 ====================

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#8ED0EE")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#B4D3EA")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.98
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color("#FFF1DA")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 1.2
	sun.directional_shadow_max_distance = 48.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35, -140, 0)
	fill.light_color = Color("#BFD9FF")
	fill.light_energy = 0.28
	add_child(fill)

	_cam = Camera3D.new()
	_cam.fov = 32.0
	_cam.position = Vector3(0.0, 18.6, 19.6)
	add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.0, 0.4), Vector3.UP)

	# 移轴景深：远处沙盘边缘微微虚化，营造微缩模型感
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 31.0
	attrs.dof_blur_far_transition = 9.0
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = 17.0
	attrs.dof_blur_near_transition = 4.0
	attrs.dof_blur_amount = 0.06
	_cam.attributes = attrs


# ==================== 沙盘底座 / 草地 / 河流 ====================

func _build_board() -> void:
	var full_w := BOARD_HW * 2.0
	var full_d := BOARD_HD * 2.0
	_add_box(Vector3(0, -0.75, 0), Vector3(full_w + 1.2, 1.0, full_d + 1.2), Color("#5E3B21"), 0.85)

	# 木框四边 + 金色铆钉
	var frame_col := Color("#8A5A32")
	_add_box(Vector3(0, -0.05, -BOARD_HD - 0.3), Vector3(full_w + 1.2, 0.34, 0.6), frame_col, 0.8)
	_add_box(Vector3(0, -0.05, BOARD_HD + 0.3), Vector3(full_w + 1.2, 0.34, 0.6), frame_col, 0.8)
	_add_box(Vector3(-BOARD_HW - 0.3, -0.05, 0), Vector3(0.6, 0.34, full_d), frame_col, 0.8)
	_add_box(Vector3(BOARD_HW + 0.3, -0.05, 0), Vector3(0.6, 0.34, full_d), frame_col, 0.8)
	for x in [-BOARD_HW - 0.3, BOARD_HW + 0.3]:
		for z in [-BOARD_HD - 0.3, BOARD_HD + 0.3]:
			_add_cyl(Vector3(x, 0.14, z), 0.22, 0.06, Color("#E0A43A"), 0.35)

	# 土层（河岸切面可见）
	var left_w: float = (RIVER_X - RIVER_HW) + BOARD_HW
	var right_w: float = BOARD_HW - (RIVER_X + RIVER_HW)
	_add_box(Vector3(-BOARD_HW + left_w * 0.5, -0.17, 0), Vector3(left_w, 0.34, full_d), Color("#7A5134"), 0.95)
	_add_box(Vector3(BOARD_HW - right_w * 0.5, -0.17, 0), Vector3(right_w, 0.34, full_d), Color("#7A5134"), 0.95)

	# 带噪声色彩变化的草地表面
	_add_plane(Vector3(-BOARD_HW + left_w * 0.5, 0.002, 0), Vector2(left_w, full_d), _grass_material(Vector3(left_w / 3.0, full_d / 3.0, 1.0)))
	_add_plane(Vector3(BOARD_HW - right_w * 0.5, 0.002, 0), Vector2(right_w, full_d), _grass_material(Vector3(right_w / 3.0, full_d / 3.0, 1.0)))


func _grass_material(uv: Vector3) -> StandardMaterial3D:
	if _grass_tex == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.012
		noise.fractal_octaves = 3
		var grad := Gradient.new()
		grad.set_color(0, Color("#4A8F37"))
		grad.set_color(1, Color("#72B54E"))
		_grass_tex = NoiseTexture2D.new()
		_grass_tex.width = 512
		_grass_tex.height = 512
		_grass_tex.seamless = true
		_grass_tex.noise = noise
		_grass_tex.color_ramp = grad
	var m := _mat(Color.WHITE, 0.95, 0.0)
	m.albedo_texture = _grass_tex
	m.uv1_scale = uv
	return m


func _build_river() -> void:
	_add_box(Vector3(RIVER_X, -0.26, 0), Vector3(RIVER_HW * 2.0, 0.16, BOARD_HD * 2.0), Color("#D9BF86"), 0.95)

	var sh := Shader.new()
	sh.code = WATER_SHADER
	var wm := ShaderMaterial.new()
	wm.shader = sh
	var pm := PlaneMesh.new()
	pm.size = Vector2(RIVER_HW * 2.0, BOARD_HD * 2.0)
	pm.subdivide_width = 6
	pm.subdivide_depth = 90
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(RIVER_X, -0.07, 0)
	mi.material_override = wm
	add_child(mi)

	# 河岸卵石
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.5
	rock_mesh.height = 1.0
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	var xf: Array = []
	var cols: Array = []
	for i in range(46):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var z: float = _rng.randf_range(-BOARD_HD + 0.4, BOARD_HD - 0.4)
		if abs(z - BRIDGE_Z) < 1.0:
			continue
		var x: float = RIVER_X + side * (RIVER_HW - _rng.randf_range(0.0, 0.18))
		var s := Vector3(_rng.randf_range(0.18, 0.34), _rng.randf_range(0.12, 0.2), _rng.randf_range(0.16, 0.3))
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(s), Vector3(x, -0.06, z)))
		cols.append(Color("#9CA3A8").lerp(Color("#C9C3B6"), _rng.randf()))
	_add_multimesh(rock_mesh, xf, cols, 0.9)


# ==================== 石子路 / 木桥 ====================

func _build_road() -> void:
	var dirt := Color("#C99D62")
	for i in range(ROAD_PTS.size() - 1):
		var a: Vector3 = ROAD_PTS[i]
		var b: Vector3 = ROAD_PTS[i + 1]
		if a.x < RIVER_X and b.x > RIVER_X:
			_add_road_strip(a, Vector3(BRIDGE_X0 + 0.25, 0, BRIDGE_Z), 1.25, dirt)
			_add_road_strip(Vector3(BRIDGE_X1 - 0.25, 0, BRIDGE_Z), b, 1.25, dirt)
		else:
			_add_road_strip(a, b, 1.25, dirt)
	for i in range(ROAD_PTS.size()):
		var p: Vector3 = ROAD_PTS[i]
		_add_cyl(p + Vector3(0, 0.012, 0), 0.625, 0.024, dirt, 0.95)

	# 铺路小石板（色差 + 随机大小，细节感关键）
	var stone := CylinderMesh.new()
	stone.top_radius = 0.1
	stone.bottom_radius = 0.11
	stone.height = 0.035
	stone.radial_segments = 8
	var palette := [Color("#EAD5A8"), Color("#DCC290"), Color("#D2C5AB"), Color("#C2A47B")]
	var xf: Array = []
	var cols: Array = []
	for i in range(ROAD_PTS.size() - 1):
		var a: Vector3 = ROAD_PTS[i]
		var b: Vector3 = ROAD_PTS[i + 1]
		var dir := (b - a).normalized()
		var perp := Vector3(-dir.z, 0, dir.x)
		var length := a.distance_to(b)
		var t := 0.0
		while t < length:
			for k in range(4):
				if _rng.randf() > 0.62:
					continue
				var off: float = (float(k) - 1.5) * 0.27 + _rng.randf_range(-0.06, 0.06)
				var p := a + dir * (t + _rng.randf_range(-0.05, 0.05)) + perp * off
				if abs(p.x - RIVER_X) < RIVER_HW + 0.35 and abs(p.z - BRIDGE_Z) < 1.0:
					continue
				var s := _rng.randf_range(0.75, 1.3)
				var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, 1.0, s * _rng.randf_range(0.7, 1.0)))
				xf.append(Transform3D(basis, Vector3(p.x, 0.032, p.z)))
				cols.append(palette[_rng.randi() % palette.size()])
			t += 0.22
	_add_multimesh(stone, xf, cols, 0.92)


func _add_road_strip(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var diff := b - a
	var mi := _make_box_mi((a + b) * 0.5 + Vector3(0, 0.012, 0), Vector3(diff.length(), 0.024, width), col, 0.95)
	mi.rotation.y = -atan2(diff.z, diff.x)
	add_child(mi)


func _bridge_height(x: float) -> float:
	var t: float = clamp((x - BRIDGE_X0) / (BRIDGE_X1 - BRIDGE_X0), 0.0, 1.0)
	return 0.14 + sin(t * PI) * 0.12


func _build_bridge() -> void:
	var n := 12
	var w: float = (BRIDGE_X1 - BRIDGE_X0) / float(n)
	for i in range(n):
		var px: float = BRIDGE_X0 + w * (float(i) + 0.5)
		var col := Color("#B9773E").lerp(Color("#94592A"), _rng.randf())
		_add_box(Vector3(px, _bridge_height(px) - 0.04, BRIDGE_Z), Vector3(w * 0.9, 0.08, 1.45), col, 0.85)
	for side in [-0.55, 0.55]:
		_add_box(Vector3((BRIDGE_X0 + BRIDGE_X1) * 0.5, -0.02, BRIDGE_Z + side), Vector3(BRIDGE_X1 - BRIDGE_X0, 0.12, 0.14), Color("#6E4122"), 0.9)

	# 栏杆立柱 + 扶手
	for side in [-0.72, 0.72]:
		var prev := Vector3.ZERO
		for i in range(5):
			var t: float = float(i) / 4.0
			var px: float = lerpf(BRIDGE_X0 + 0.12, BRIDGE_X1 - 0.12, t)
			var top := Vector3(px, _bridge_height(px) + 0.34, BRIDGE_Z + side)
			_add_cyl(Vector3(px, _bridge_height(px) + 0.17, BRIDGE_Z + side), 0.055, 0.38, Color("#7A4A26"), 0.85)
			_add_sphere(top + Vector3(0, 0.03, 0), 0.07, Color("#E0A43A"), 0.4, false)
			if i > 0:
				var d := top - prev
				var rail := _make_box_mi((top + prev) * 0.5 + Vector3(0, -0.06, 0), Vector3(d.length(), 0.06, 0.06), Color("#A86A35"), 0.8)
				rail.rotation.z = atan2(d.y, d.x)
				add_child(rail)
			prev = top


# ==================== 蜀汉大营 ====================

func _build_camp() -> void:
	var c := Vector3(CAMP_C.x, 0, CAMP_C.y)
	_build_tent(c + Vector3(0, 0, -0.7), 1.05, Color("#1F9D55"))
	_build_tent(c + Vector3(-2.0, 0, 0.0), 0.7, Color("#D93A3A"))
	_build_tent(c + Vector3(1.9, 0, -1.0), 0.7, Color("#D93A3A"))

	_build_banner(c + Vector3(-1.1, 0, -2.0), Color("#D93A3A"), 1.7)
	_build_banner(c + Vector3(1.2, 0, -2.1), Color("#1F9D55"), 1.7)

	# 栅栏
	_build_fence(c + Vector3(-3.0, 0, -2.6), c + Vector3(3.0, 0, -2.6))
	_build_fence(c + Vector3(-3.0, 0, -2.6), c + Vector3(-3.0, 0, 0.8))

	# 篝火：石圈 + 交叉木柴 + 跳动火焰 + 火星粒子 + 暖光
	var fp := c + Vector3(0.9, 0, 1.2)
	for i in range(9):
		var a: float = TAU * float(i) / 9.0
		_add_sphere(fp + Vector3(cos(a) * 0.34, 0.05, sin(a) * 0.34), 0.09, Color("#8F8A84"), 0.9, false)
	for ang in [0.6, -0.6]:
		var firewood := _make_cyl_mi(fp + Vector3(0, 0.08, 0), 0.05, 0.5, Color("#6B3F1F"), 0.9)
		firewood.rotation = Vector3(0, ang, PI * 0.5)
		add_child(firewood)
	var f1 := _make_sphere_mi(fp + Vector3(0, 0.22, 0), 0.16, Color("#FF7A1A"), 0.5, true)
	var f2 := _make_sphere_mi(fp + Vector3(0, 0.33, 0), 0.09, Color("#FFD34D"), 0.5, true)
	add_child(f1)
	add_child(f2)
	_flames.append(f1)
	_flames.append(f2)

	_campfire_light = OmniLight3D.new()
	_campfire_light.position = fp + Vector3(0, 0.7, 0)
	_campfire_light.light_color = Color("#FFB070")
	_campfire_light.light_energy = 1.4
	_campfire_light.omni_range = 3.6
	add_child(_campfire_light)

	var embers := CPUParticles3D.new()
	embers.amount = 18
	embers.lifetime = 1.4
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.14
	embers.direction = Vector3(0, 1, 0)
	embers.spread = 25.0
	embers.gravity = Vector3(0, 0.6, 0)
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 0.9
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.0
	var em_mesh := SphereMesh.new()
	em_mesh.radius = 0.035
	em_mesh.height = 0.07
	var em_mat := _mat(Color("#FFB347"), 0.5, 0.0)
	em_mat.emission_enabled = true
	em_mat.emission = Color("#FF9A3D")
	em_mat.emission_energy_multiplier = 3.0
	em_mesh.material = em_mat
	embers.mesh = em_mesh
	embers.position = fp + Vector3(0, 0.3, 0)
	add_child(embers)

	# 4 位名将卡通头像围坐篝火
	var angles := [PI, PI * 1.33, PI * 1.67, TAU]
	for i in range(GameData.GENERAL_ORDER.size()):
		var gid: String = GameData.GENERAL_ORDER[i]
		var tex := CartoonRenderer.get_token_tex(gid)
		if tex == null:
			continue
		var a: float = angles[i]
		var hp := fp + Vector3(cos(a) * 1.0, 0, sin(a) * 1.0)
		var shadow := _make_cyl_mi(hp + Vector3(0, 0.01, 0), 0.26, 0.01, Color(0.1, 0.18, 0.08), 1.0)
		add_child(shadow)
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.pixel_size = 0.0058
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.shaded = false
		spr.position = hp + Vector3(0, 0.5, 0)
		add_child(spr)
		_heroes.append(spr)


func _build_tent(p: Vector3, r: float, roof_col: Color) -> void:
	_add_cyl(p + Vector3(0, r * 0.32, 0), r, r * 0.64, Color("#F7EFD9"), 0.9)
	var roof := CylinderMesh.new()
	roof.top_radius = 0.03
	roof.bottom_radius = r * 1.18
	roof.height = r * 0.9
	roof.radial_segments = 16
	var rmi := MeshInstance3D.new()
	rmi.mesh = roof
	rmi.position = p + Vector3(0, r * 0.64 + r * 0.45, 0)
	rmi.material_override = _mat(roof_col, 0.75, 0.0)
	add_child(rmi)
	_add_sphere(p + Vector3(0, r * 1.58, 0), r * 0.09, Color("#F2C14E"), 0.35, false)
	# 门帘
	_add_box(p + Vector3(0, r * 0.26, r * 0.97), Vector3(r * 0.5, r * 0.52, 0.05), Color("#6B3F1F"), 0.9)


func _build_banner(p: Vector3, col: Color, h: float) -> void:
	_add_cyl(p + Vector3(0, h * 0.5, 0), 0.05, h, Color("#6B3F1F"), 0.85)
	_add_sphere(p + Vector3(0, h + 0.05, 0), 0.08, Color("#F2C14E"), 0.35, false)
	var pivot := Node3D.new()
	pivot.position = p + Vector3(0, h - 0.28, 0)
	add_child(pivot)
	pivot.add_child(_make_box_mi(Vector3(0.33, 0, 0), Vector3(0.62, 0.44, 0.04), col, 0.75))
	pivot.add_child(_make_box_mi(Vector3(0.33, -0.25, 0), Vector3(0.62, 0.06, 0.045), Color("#F2C14E"), 0.5))
	_flags.append(pivot)


func _build_fence(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var n: int = max(1, int(length / 0.42))
	for i in range(n + 1):
		var p := a.lerp(b, float(i) / float(n))
		_add_box(p + Vector3(0, 0.24, 0), Vector3(0.09, 0.48, 0.09), Color("#9A6233"), 0.9)
	var d := b - a
	for y in [0.16, 0.36]:
		var rail := _make_box_mi((a + b) * 0.5 + Vector3(0, y, 0), Vector3(length, 0.06, 0.05), Color("#B67840"), 0.85)
		rail.rotation.y = -atan2(d.z, d.x)
		add_child(rail)


# ==================== 赤壁小船 / 街亭石堡 / 关卡台 ====================

func _build_boats() -> void:
	for i in range(2):
		var n := Node3D.new()
		n.position = Vector3(RIVER_X + (0.3 if i == 0 else -0.25), -0.04, -5.4 + float(i) * 1.6)
		n.rotation.y = 0.15 if i == 0 else -0.2
		n.add_child(_make_box_mi(Vector3.ZERO, Vector3(0.5, 0.2, 1.05), Color("#9A5B2C"), 0.8))
		n.add_child(_make_box_mi(Vector3(0, 0.11, 0), Vector3(0.54, 0.04, 1.09), Color("#C9853F"), 0.7))
		n.add_child(_make_cyl_mi(Vector3(0, 0.5, 0), 0.03, 0.8, Color("#6B3F1F"), 0.85))
		n.add_child(_make_box_mi(Vector3(0, 0.55, 0.02), Vector3(0.04, 0.5, 0.5), Color("#F7EFD9"), 0.9))
		n.add_child(_make_box_mi(Vector3(0, 0.55, 0.02), Vector3(0.045, 0.12, 0.52), Color("#D93A3A"), 0.8))
		add_child(n)
		_boats.append(n)


func _build_fort() -> void:
	var c := Vector3(FORT_C.x, 0, FORT_C.y)
	_add_cyl(c + Vector3(0, 0.25, 0), 1.6, 0.5, Color("#8E8A7E"), 0.95)
	_add_cyl(c + Vector3(0, 0.52, 0), 1.52, 0.05, Color("#5DAF45"), 0.95)
	_add_box(c + Vector3(0, 0.84, 0), Vector3(1.6, 0.6, 1.6), Color("#CFC6AE"), 0.9)
	for i in range(4):
		for k in range(4):
			var t: float = -0.6 + float(k) * 0.4
			var off := [Vector3(t, 0, -0.75), Vector3(t, 0, 0.75), Vector3(-0.75, 0, t), Vector3(0.75, 0, t)]
			_add_box(c + off[i] + Vector3(0, 1.22, 0), Vector3(0.2, 0.18, 0.2), Color("#BDB49B"), 0.9)
	_add_box(c + Vector3(0, 1.45, 0), Vector3(0.6, 0.6, 0.6), Color("#D9D1BB"), 0.9)
	var roof := CylinderMesh.new()
	roof.top_radius = 0.02
	roof.bottom_radius = 0.6
	roof.height = 0.5
	roof.radial_segments = 4
	var rmi := MeshInstance3D.new()
	rmi.mesh = roof
	rmi.position = c + Vector3(0, 2.0, 0)
	rmi.rotation.y = PI * 0.25
	rmi.material_override = _mat(Color("#8A4FD8"), 0.7, 0.0)
	add_child(rmi)
	_build_banner(c + Vector3(0.55, 1.15, 0.55), Color("#8A4FD8"), 1.1)


func _build_stage_pedestals() -> void:
	for i in range(STAGES.size()):
		var st: Dictionary = STAGES[i]
		var sp: Vector3 = st["pos"]
		var unlocked: bool = bool(st["unlocked"])
		var col: Color = st["color"] if unlocked else Color("#9AA3AE")
		_add_cyl(sp + Vector3(0, 0.07, 0), 1.12, 0.14, Color("#A8A29E"), 0.9)
		for k in range(12):
			var a: float = TAU * float(k) / 12.0
			_add_box(sp + Vector3(cos(a) * 1.08, 0.1, sin(a) * 1.08), Vector3(0.22, 0.12, 0.16), Color("#8C8680"), 0.9)
		_add_cyl(sp + Vector3(0, 0.17, 0), 0.95, 0.08, col.darkened(0.2), 0.6)
		_add_cyl(sp + Vector3(0, 0.22, 0), 0.78, 0.04, col, 0.5)
		_add_cyl(sp + Vector3(0, 0.245, 0), 0.52, 0.02, Color("#FFF8E7"), 0.7)

		var torus := TorusMesh.new()
		torus.inner_radius = 1.2
		torus.outer_radius = 1.3
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.position = sp + Vector3(0, 0.08, 0)
		var rm := _mat(col, 0.4, 0.0)
		if unlocked:
			rm.emission_enabled = true
			rm.emission = col
			rm.emission_energy_multiplier = 1.4
		ring.material_override = rm
		add_child(ring)
		_stage_rings.append(ring)
		_build_banner(sp + Vector3(0.8, 0.14, -0.6), col, 1.4)


func _build_lanterns() -> void:
	var last := Vector3(999, 0, 999)
	var side := 1.0
	for i in range(ROAD_PTS.size() - 1):
		var a: Vector3 = ROAD_PTS[i]
		var b: Vector3 = ROAD_PTS[i + 1]
		var dir := (b - a).normalized()
		var perp := Vector3(-dir.z, 0, dir.x)
		var length := a.distance_to(b)
		var t := 1.0
		while t < length - 0.6:
			var p := a + dir * t + perp * 0.95 * side
			var ok: bool = abs(p.x - RIVER_X) > RIVER_HW + 0.7 and p.distance_to(last) > 1.6 and Vector2(p.x, p.z).distance_to(CAMP_C) > 3.0
			for st in STAGES:
				var sp: Vector3 = st["pos"]
				if p.distance_to(sp) < 1.7:
					ok = false
			if ok:
				_add_cyl(p + Vector3(0, 0.42, 0), 0.04, 0.84, Color("#5A3519"), 0.85)
				_add_box(p + Vector3(0, 0.86, 0), Vector3(0.2, 0.04, 0.2), Color("#3B2412"), 0.8)
				var lamp := _make_sphere_mi(p + Vector3(0, 0.74, 0), 0.1, Color("#FF5A36"), 0.4, true)
				lamp.scale = Vector3(1.0, 1.25, 1.0)
				add_child(lamp)
				last = p
				side = -side
			t += 1.1


# ==================== 草丛 / 花 / 石头 / 灌木 / 树 / 云 ====================

func _build_ground_details() -> void:
	# 草丛（每簇 3 片草叶）
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.045
	blade.height = 0.26
	blade.radial_segments = 4
	var gx: Array = []
	var gc: Array = []
	var tufts := 0
	var tries := 0
	while tufts < 620 and tries < 6000:
		tries += 1
		var c := Vector2(_rng.randf_range(-BOARD_HW, BOARD_HW), _rng.randf_range(-BOARD_HD, BOARD_HD))
		if _deco_blocked(c, 0.0):
			continue
		tufts += 1
		var base_col := Color("#3F8F2E").lerp(Color("#8BD65A"), _rng.randf())
		for k in range(3):
			var s := _rng.randf_range(0.7, 1.25)
			var basis := Basis(Vector3.UP, _rng.randf() * TAU).rotated(Vector3.RIGHT, _rng.randf_range(-0.35, 0.35)).scaled(Vector3(s, s, s))
			var off := Vector2(_rng.randf_range(-0.08, 0.08), _rng.randf_range(-0.08, 0.08))
			gx.append(Transform3D(basis, Vector3(c.x + off.x, 0.12 * s, c.y + off.y)))
			gc.append(base_col)
	_add_multimesh(blade, gx, gc, 0.95)

	# 小野花
	var flower := SphereMesh.new()
	flower.radius = 0.055
	flower.height = 0.11
	flower.radial_segments = 8
	flower.rings = 4
	var fpal := [Color("#FFFFFF"), Color("#FFE066"), Color("#FF9EC4"), Color("#C9A7FF")]
	var fx: Array = []
	var fc: Array = []
	tries = 0
	while fx.size() < 170 and tries < 3000:
		tries += 1
		var p := Vector2(_rng.randf_range(-BOARD_HW, BOARD_HW), _rng.randf_range(-BOARD_HD, BOARD_HD))
		if _deco_blocked(p, 0.1):
			continue
		fx.append(Transform3D(Basis(), Vector3(p.x, 0.07, p.y)))
		fc.append(fpal[_rng.randi() % fpal.size()])
	_add_multimesh(flower, fx, fc, 0.6)

	# 散落石头
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 7
	rock.rings = 4
	var rx: Array = []
	var rc: Array = []
	tries = 0
	while rx.size() < 34 and tries < 2000:
		tries += 1
		var p := Vector2(_rng.randf_range(-BOARD_HW, BOARD_HW), _rng.randf_range(-BOARD_HD, BOARD_HD))
		if _deco_blocked(p, 0.25):
			continue
		var s := Vector3(_rng.randf_range(0.3, 0.6), _rng.randf_range(0.18, 0.34), _rng.randf_range(0.26, 0.5))
		rx.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(s), Vector3(p.x, s.y * 0.3, p.y)))
		rc.append(Color("#8F959A").lerp(Color("#C2BCB0"), _rng.randf()))
	_add_multimesh(rock, rx, rc, 0.9)

	# 圆滚滚灌木丛
	var bush := SphereMesh.new()
	bush.radius = 0.5
	bush.height = 1.0
	var bx: Array = []
	var bc: Array = []
	tries = 0
	var count := 0
	while count < 30 and tries < 2000:
		tries += 1
		var p := Vector2(_rng.randf_range(-BOARD_HW, BOARD_HW), _rng.randf_range(-BOARD_HD, BOARD_HD))
		if _deco_blocked(p, 0.5):
			continue
		count += 1
		var col := Color("#2F8A3A").lerp(Color("#5DBB4A"), _rng.randf())
		for k in range(3):
			var s := _rng.randf_range(0.35, 0.6)
			var off := Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(-0.25, 0.25))
			bx.append(Transform3D(Basis().scaled(Vector3(s, s * 0.85, s)), Vector3(p.x, s * 0.35, p.y) + off))
			bc.append(col.lightened(_rng.randf_range(0.0, 0.12)))
	_add_multimesh(bush, bx, bc, 0.9)


func _build_trees() -> void:
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 24 and tries < 3000:
		tries += 1
		var p := Vector2(_rng.randf_range(-BOARD_HW + 0.6, BOARD_HW - 0.6), _rng.randf_range(-BOARD_HD + 0.6, BOARD_HD - 0.6))
		var interior: bool = abs(p.x) < 8.5 and abs(p.y) < 4.6
		if interior and _rng.randf() > 0.2:
			continue
		# 前排（靠近镜头）少种树，避免挡视线
		if p.y > 4.0 and _rng.randf() > 0.35:
			continue
		if _deco_blocked(p, 0.7):
			continue
		var too_close := false
		for q in placed:
			if q.distance_to(p) < 1.3:
				too_close = true
				break
		if too_close:
			continue
		placed.append(p)
		var roll := _rng.randf()
		var kind := 0 if roll < 0.55 else (1 if roll < 0.88 else 2)
		var s := _rng.randf_range(0.85, 1.15) * (0.8 if p.y > 4.0 else 1.0)
		_build_tree(Vector3(p.x, 0, p.y), kind, s)


func _build_tree(p: Vector3, kind: int, s: float) -> void:
	var root := Node3D.new()
	root.position = p
	root.scale = Vector3(s, s, s)
	add_child(root)
	root.add_child(_make_cyl_mi(Vector3(0, 0.35, 0), 0.12, 0.7, Color("#7A4824"), 0.95))
	if kind == 1:
		for i in range(3):
			var cone := CylinderMesh.new()
			cone.top_radius = 0.03
			cone.bottom_radius = 0.7 - float(i) * 0.17
			cone.height = 0.7
			cone.radial_segments = 12
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.position = Vector3(0, 0.8 + float(i) * 0.4, 0)
			mi.material_override = _mat(Color("#1E7A3E").lerp(Color("#2FA052"), float(i) / 2.0), 0.9, 0.0)
			root.add_child(mi)
	else:
		var dark := Color("#2C8A3E") if kind == 0 else Color("#E07B2A")
		var light := Color("#54B84E") if kind == 0 else Color("#F5A83A")
		var puffs := [
			[Vector3(0, 1.05, 0), 0.58], [Vector3(-0.3, 0.9, 0.12), 0.42],
			[Vector3(0.3, 0.92, -0.1), 0.44], [Vector3(0.05, 1.42, 0.05), 0.36]
		]
		for pf in puffs:
			var pos: Vector3 = pf[0]
			var r: float = pf[1]
			root.add_child(_make_sphere_mi(pos, r, dark.lerp(light, _rng.randf()), 0.9, false))
	_trees.append(root)


func _build_clouds() -> void:
	var spots := [Vector3(-12.6, 1.7, -7.0), Vector3(12.4, 2.0, -6.2), Vector3(-13.0, 1.5, 6.0), Vector3(12.8, 1.8, 6.4), Vector3(0.0, 2.4, -9.6)]
	for sp in spots:
		var root := Node3D.new()
		root.position = sp
		add_child(root)
		for k in range(5):
			var r := _rng.randf_range(0.7, 1.15)
			var off := Vector3(_rng.randf_range(-1.3, 1.3), _rng.randf_range(-0.2, 0.35), _rng.randf_range(-0.6, 0.6))
			root.add_child(_make_sphere_mi(off, r, Color("#FFFFFF"), 1.0, false))
		_clouds.append(root)


# ==================== 蜀汉小战车 ====================

func _build_carriage() -> void:
	_car = Node3D.new()
	_car.position = Vector3(-4.7, 0, 1.55)
	add_child(_car)
	_car_body = Node3D.new()
	_car.add_child(_car_body)

	_car_body.add_child(_make_box_mi(Vector3(0, 0.42, 0), Vector3(1.3, 0.34, 0.86), Color("#C47A3A"), 0.7))
	for zz in [-0.44, 0.44]:
		_car_body.add_child(_make_box_mi(Vector3(0, 0.48, zz), Vector3(1.34, 0.07, 0.04), Color("#8C5428"), 0.7))
	_car_body.add_child(_make_box_mi(Vector3(0, 0.6, 0), Vector3(1.36, 0.05, 0.9), Color("#F2C14E"), 0.35))

	var canopy := _make_cyl_mi(Vector3(-0.22, 0.66, 0), 0.43, 0.78, Color("#1FA35C"), 0.6)
	canopy.rotation_degrees = Vector3(0, 0, 90)
	_car_body.add_child(canopy)
	for bxp in [-0.58, 0.14]:
		var band := _make_cyl_mi(Vector3(bxp, 0.66, 0), 0.445, 0.06, Color("#F2C14E"), 0.4)
		band.rotation_degrees = Vector3(0, 0, 90)
		_car_body.add_child(band)

	# 驾车的刘备小人
	_car_body.add_child(_make_cyl_mi(Vector3(0.36, 0.74, 0), 0.16, 0.32, Color("#2E9E5B"), 0.7))
	_car_body.add_child(_make_sphere_mi(Vector3(0.38, 1.02, 0), 0.17, Color("#F4C9A0"), 0.7, false))
	_car_body.add_child(_make_box_mi(Vector3(0.38, 1.16, 0), Vector3(0.28, 0.07, 0.28), Color("#2B2520"), 0.6))
	_car_body.add_child(_make_box_mi(Vector3(0.38, 1.24, 0), Vector3(0.12, 0.1, 0.12), Color("#2B2520"), 0.6))
	for ez in [-0.06, 0.06]:
		_car_body.add_child(_make_sphere_mi(Vector3(0.54, 1.04, ez), 0.025, Color("#1A1410"), 0.5, false))

	for zz in [-0.25, 0.25]:
		_car_body.add_child(_make_box_mi(Vector3(0.9, 0.34, zz), Vector3(0.5, 0.05, 0.05), Color("#8C5428"), 0.8))
	_car_body.add_child(_make_sphere_mi(Vector3(0.68, 0.62, 0.36), 0.07, Color("#FF5A36"), 0.4, true))

	_car_body.add_child(_make_cyl_mi(Vector3(-0.52, 1.2, 0.32), 0.03, 0.9, Color("#6B3F1F"), 0.85))
	_car_flag = Node3D.new()
	_car_flag.position = Vector3(-0.52, 1.5, 0.32)
	_car_body.add_child(_car_flag)
	_car_flag.add_child(_make_box_mi(Vector3(-0.27, 0, 0), Vector3(0.5, 0.3, 0.03), Color("#E53935"), 0.7))

	# 木轮（环形轮圈 + 十字轮辐，转动可见）
	for wo in [Vector3(-0.38, 0.27, -0.48), Vector3(0.38, 0.27, -0.48), Vector3(-0.38, 0.27, 0.48), Vector3(0.38, 0.27, 0.48)]:
		var pivot := Node3D.new()
		pivot.position = wo
		var tire := TorusMesh.new()
		tire.inner_radius = 0.18
		tire.outer_radius = 0.27
		var tmi := MeshInstance3D.new()
		tmi.mesh = tire
		tmi.rotation_degrees = Vector3(90, 0, 0)
		tmi.material_override = _mat(Color("#5A3519"), 0.85, 0.0)
		pivot.add_child(tmi)
		for rz in [0.0, 90.0]:
			var spoke := _make_box_mi(Vector3.ZERO, Vector3(0.38, 0.04, 0.05), Color("#A86A35"), 0.8)
			spoke.rotation_degrees = Vector3(0, 0, rz)
			pivot.add_child(spoke)
		var hub := _make_cyl_mi(Vector3.ZERO, 0.07, 0.12, Color("#F2C14E"), 0.35)
		hub.rotation_degrees = Vector3(90, 0, 0)
		pivot.add_child(hub)
		_car.add_child(pivot)
		_wheels.append(pivot)


# ==================== 极简 2D 浮层 ====================

func _build_minimal_overlay() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)

	var top_left := PanelContainer.new()
	top_left.position = Vector2(22, 18)
	top_left.add_theme_stylebox_override("panel", _pill_style(Color("#FFFDF5"), 18, 6))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	if ResourceLoader.exists("res://icon.png"):
		var tr := TextureRect.new()
		tr.texture = load("res://icon.png") as Texture2D
		tr.custom_minimum_size = Vector2(44, 44)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(tr)
	hb.add_child(_label("保卫主公", 26, Color("#B45309")))
	top_left.add_child(hb)
	_hud.add_child(top_left)

	if not OS.has_feature("web"):
		var btn_quit := _pill_btn("退出", Color("#EF4444"), Color("#F87171"), func(): get_tree().quit())
		btn_quit.position = Vector2(1312, 22)
		btn_quit.custom_minimum_size = Vector2(86, 42)
		_hud.add_child(btn_quit)

	for st in STAGES:
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", _pill_style(Color(1.0, 0.99, 0.95, 0.94), 12, 2))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var txt: String = "%s · %s" % [str(st["num"]), str(st["name"])] if bool(st["unlocked"]) else "🔒 %s" % str(st["name"])
		tag.add_child(_label(txt, 15, Color("#3B2818")))
		_hud.add_child(tag)
		_stage_tags.append(tag)

	_enter_btn = _pill_btn("▶ 出征", Color("#22C55E"), Color("#4ADE80"), func(): _try_enter_nearby())
	_enter_btn.visible = false
	_enter_btn.custom_minimum_size = Vector2(150, 46)
	_enter_btn.add_theme_font_size_override("font_size", 18)
	_hud.add_child(_enter_btn)

	var tip := PanelContainer.new()
	tip.position = Vector2(490, 814)
	tip.add_theme_stylebox_override("panel", _pill_style(Color(1.0, 0.99, 0.95, 0.9), 14, 2))
	tip.add_child(_label("WASD / 点击地面开车  ·  到达关卡按 空格 / 点击出征", 14, Color("#3B2818")))
	_hud.add_child(tip)


# ==================== 输入 / 寻路 ====================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_try_enter_nearby()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _raycast_ground(event.position)
		if hit.x > 900.0:
			return
		for i in range(STAGES.size()):
			var sp: Vector3 = STAGES[i]["pos"]
			if hit.distance_to(sp) <= 1.6:
				if _car.position.distance_to(sp) <= 2.0 and bool(STAGES[i]["unlocked"]):
					_enter_stage(i)
				else:
					_plan_path(sp)
					_auto_enter_idx = i if bool(STAGES[i]["unlocked"]) else -1
				return
		var tgt := Vector3(clamp(hit.x, -BOARD_HW + 0.7, BOARD_HW - 0.7), 0.0, clamp(hit.z, -BOARD_HD + 0.7, BOARD_HD - 0.7))
		if _car_blocked(tgt):
			tgt.x = RIVER_X + signf(tgt.x - RIVER_X) * (RIVER_HW + 0.5) if abs(tgt.x - RIVER_X) < RIVER_HW + 0.4 else tgt.x
		_plan_path(tgt)
		_auto_enter_idx = -1


func _plan_path(target: Vector3) -> void:
	_path.clear()
	var car_side := signf(_car.position.x - RIVER_X)
	var tgt_side := signf(target.x - RIVER_X)
	var on_bridge: bool = abs(_car.position.x - RIVER_X) < RIVER_HW + 0.4
	if car_side != tgt_side and not on_bridge:
		_path.append(Vector3(RIVER_X + car_side * (RIVER_HW + 1.2), 0, BRIDGE_Z))
		_path.append(Vector3(RIVER_X + tgt_side * (RIVER_HW + 1.2), 0, BRIDGE_Z))
	_path.append(target)


func _raycast_ground(screen_pos: Vector2) -> Vector3:
	var orig := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	if abs(dir.y) < 0.001:
		return Vector3(999, 0, 999)
	var t: float = -orig.y / dir.y
	if t < 0.0:
		return Vector3(999, 0, 999)
	return orig + dir * t


func _car_blocked(p: Vector3) -> bool:
	if abs(p.x - RIVER_X) < RIVER_HW + 0.35 and abs(p.z - BRIDGE_Z) > 0.6:
		return true
	if Vector2(p.x, p.z).distance_to(FORT_C) < 2.1:
		return true
	return false


func _ground_height(p: Vector3) -> float:
	if p.x > BRIDGE_X0 and p.x < BRIDGE_X1 and abs(p.z - BRIDGE_Z) < 0.8:
		return _bridge_height(p.x) + 0.01
	for st in STAGES:
		var sp: Vector3 = st["pos"]
		if Vector2(p.x, p.z).distance_to(Vector2(sp.x, sp.z)) < 0.95:
			return 0.25
	return 0.0


# ==================== 每帧更新 ====================

func _process(delta: float) -> void:
	_anim_time += delta
	_animate_world()
	if _update_car(delta):
		return
	_update_smoke(delta)
	_update_overlay()


func _animate_world() -> void:
	for i in range(_boats.size()):
		_boats[i].position.y = -0.04 + sin(_anim_time * 2.2 + float(i) * 2.0) * 0.03
		_boats[i].rotation.z = sin(_anim_time * 1.8 + float(i)) * 0.06
	if _campfire_light != null:
		_campfire_light.light_energy = 1.3 + sin(_anim_time * 11.0) * 0.2 + sin(_anim_time * 23.0) * 0.1
	for i in range(_flames.size()):
		var s: float = 1.0 + sin(_anim_time * (12.0 + float(i) * 5.0)) * 0.12
		_flames[i].scale = Vector3(s, s * 1.15, s)
	for i in range(_stage_rings.size()):
		if bool(STAGES[i]["unlocked"]):
			var s: float = 1.0 + sin(_anim_time * 3.6) * 0.05
			_stage_rings[i].scale = Vector3(s, 1.0, s)
	for i in range(_flags.size()):
		_flags[i].rotation.y = sin(_anim_time * 3.2 + float(i) * 1.7) * 0.35
	for t in _trees:
		t.rotation.z = sin(_anim_time * 1.3 + t.position.x * 0.7) * 0.025
	for i in range(_heroes.size()):
		_heroes[i].position.y = 0.5 + abs(sin(_anim_time * 3.0 + float(i) * 1.3)) * 0.08
	for i in range(_clouds.size()):
		_clouds[i].position.x += sin(_anim_time * 0.3 + float(i)) * 0.004


func _update_car(delta: float) -> bool:
	var inp := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		inp.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		inp.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		inp.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		inp.x += 1.0

	var max_spd := 5.6
	var desired := Vector3.ZERO
	if inp.length_squared() > 0.01:
		_path.clear()
		_auto_enter_idx = -1
		desired = inp.normalized() * max_spd
	elif not _path.is_empty():
		var tgt: Vector3 = _path[0]
		var to_t := tgt - _car.position
		to_t.y = 0.0
		if to_t.length() <= 0.3:
			_path.remove_at(0)
			if _path.is_empty():
				_car_vel = Vector3.ZERO
				if _auto_enter_idx >= 0:
					var idx := _auto_enter_idx
					_auto_enter_idx = -1
					_enter_stage(idx)
					return true
		else:
			desired = to_t.normalized() * max_spd

	_car_vel = _car_vel.lerp(desired, min(1.0, delta * 8.0))
	var cur := _car.position
	var next := cur + _car_vel * delta
	next.x = clamp(next.x, -BOARD_HW + 0.7, BOARD_HW - 0.7)
	next.z = clamp(next.z, -BOARD_HD + 0.7, BOARD_HD - 0.7)
	if _car_blocked(next):
		var alt_z := Vector3(cur.x, cur.y, next.z)
		var alt_x := Vector3(next.x, cur.y, cur.z)
		if not _car_blocked(alt_z):
			next = alt_z
		elif not _car_blocked(alt_x):
			next = alt_x
		else:
			next = cur
			_car_vel = Vector3.ZERO
	next.y = lerpf(cur.y, _ground_height(next), min(1.0, delta * 12.0))
	_car.position = next

	var spd: float = Vector2(_car_vel.x, _car_vel.z).length()
	if spd > 0.25:
		var target_yaw: float = -atan2(_car_vel.z, _car_vel.x)
		var prev_yaw := _car_yaw
		_car_yaw = lerp_angle(_car_yaw, target_yaw, min(1.0, delta * 10.0))
		_car.rotation.y = _car_yaw
		_car_body.rotation.x = clamp(angle_difference(prev_yaw, _car_yaw) * 4.0, -0.12, 0.12)
		for w in _wheels:
			w.rotation.z -= spd * delta * 3.7
	else:
		_car_body.rotation.x = lerpf(_car_body.rotation.x, 0.0, min(1.0, delta * 8.0))
	_car_body.position.y = abs(sin(_anim_time * 14.0)) * (0.06 if spd > 0.5 else 0.01)
	_car_flag.rotation.y = sin(_anim_time * 9.0) * 0.3 + (0.25 if spd > 0.5 else 0.0)

	if spd > 0.8:
		_smoke_timer += delta
		if _smoke_timer >= 0.09:
			_smoke_timer = 0.0
			var puff := MeshInstance3D.new()
			puff.mesh = _smoke_mesh
			puff.material_override = _smoke_mat
			var back_dir := Vector3(-cos(-_car_yaw), 0.0, -sin(-_car_yaw))
			puff.position = _car.position + back_dir * 0.8 + Vector3(0, 0.25, 0)
			add_child(puff)
			_smoke_puffs.append({"node": puff, "t": 0.0, "dur": 0.5})
	return false


func _update_smoke(delta: float) -> void:
	var i: int = _smoke_puffs.size() - 1
	while i >= 0:
		var spf: Dictionary = _smoke_puffs[i]
		spf["t"] = float(spf["t"]) + delta
		var ratio: float = clamp(float(spf["t"]) / float(spf["dur"]), 0.0, 1.0)
		var nd: MeshInstance3D = spf["node"]
		nd.position.y += delta * 1.1
		var sc: float = max(0.01, sin(ratio * PI) * 1.2)
		nd.scale = Vector3(sc, sc, sc)
		if ratio >= 1.0:
			nd.queue_free()
			_smoke_puffs.remove_at(i)
		i -= 1


func _update_overlay() -> void:
	_nearby_idx = -1
	for i in range(STAGES.size()):
		var sp: Vector3 = STAGES[i]["pos"]
		var screen_p := _cam.unproject_position(sp + Vector3(0, 0.1, 1.25))
		var tag := _stage_tags[i]
		tag.position = screen_p - Vector2(tag.size.x * 0.5, 0.0)
		if _car.position.distance_to(sp) <= 2.1:
			_nearby_idx = i

	if _nearby_idx >= 0:
		var st: Dictionary = STAGES[_nearby_idx]
		var unlocked: bool = bool(st["unlocked"])
		_enter_btn.visible = true
		_enter_btn.disabled = not unlocked
		_enter_btn.text = "▶ 出征 · %s" % str(st["name"]) if unlocked else "筹备中"
		var bp := _cam.unproject_position((st["pos"] as Vector3) + Vector3(0, 1.9, 0))
		_enter_btn.position = bp - Vector2(_enter_btn.size.x * 0.5, _enter_btn.size.y)
	else:
		_enter_btn.visible = false


func _try_enter_nearby() -> void:
	if _nearby_idx >= 0 and bool(STAGES[_nearby_idx]["unlocked"]):
		_enter_stage(_nearby_idx)


func _enter_stage(idx: int) -> void:
	var path: String = str(STAGES[idx]["scene"])
	if not path.is_empty():
		get_tree().change_scene_to_file(path)


# ==================== 工具函数 ====================

func _deco_blocked(p: Vector2, margin: float) -> bool:
	if abs(p.x) > BOARD_HW - 0.35 or abs(p.y) > BOARD_HD - 0.35:
		return true
	if abs(p.x - RIVER_X) < RIVER_HW + 0.2 + margin:
		return true
	for i in range(ROAD_PTS.size() - 1):
		var a: Vector3 = ROAD_PTS[i]
		var b: Vector3 = ROAD_PTS[i + 1]
		if _dist_seg(p, Vector2(a.x, a.z), Vector2(b.x, b.z)) < 0.75 + margin:
			return true
	for st in STAGES:
		var sp: Vector3 = st["pos"]
		if p.distance_to(Vector2(sp.x, sp.z)) < 1.4 + margin:
			return true
	if p.distance_to(CAMP_C) < 3.0 + margin:
		return true
	if p.distance_to(FORT_C) < 2.0 + margin:
		return true
	return false


func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t: float = clamp((p - a).dot(ab) / max(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _add_multimesh(mesh: Mesh, transforms: Array, colors: Array, rough: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic_specular = 0.15
	mmi.material_override = m
	add_child(mmi)


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.2
	return m


func _add_plane(pos: Vector3, sz: Vector2, m: Material) -> void:
	var pm := PlaneMesh.new()
	pm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = pos
	mi.material_override = m
	add_child(mi)


func _add_box(pos: Vector3, sz: Vector3, col: Color, rough: float) -> void:
	add_child(_make_box_mi(pos, sz, col, rough))


func _make_box_mi(pos: Vector3, sz: Vector3, col: Color, rough: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(col, rough, 0.0)
	return mi


func _add_cyl(pos: Vector3, rad: float, h: float, col: Color, rough: float) -> void:
	add_child(_make_cyl_mi(pos, rad, h, col, rough))


func _make_cyl_mi(pos: Vector3, rad: float, h: float, col: Color, rough: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = rad
	mesh.bottom_radius = rad
	mesh.height = h
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(col, rough, 0.0)
	return mi


func _add_sphere(pos: Vector3, rad: float, col: Color, rough: float, glow: bool) -> void:
	add_child(_make_sphere_mi(pos, rad, col, rough, glow))


func _make_sphere_mi(pos: Vector3, rad: float, col: Color, rough: float, glow: bool) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = rad
	mesh.height = rad * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	var m := _mat(col, rough, 0.0)
	if glow:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.2
	mi.material_override = m
	return mi


func _pill_style(bg: Color, radius: int, bottom: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color("#3B2818")
	sb.set_border_width_all(2)
	sb.border_width_bottom = bottom
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _pill_btn(text: String, bg: Color, hover_bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var sb := _pill_style(bg, 14, 5)
	var sbh := sb.duplicate()
	sbh.bg_color = hover_bg
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(cb)
	return b
