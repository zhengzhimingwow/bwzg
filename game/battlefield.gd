class_name Battlefield
extends Control

signal hud_updated()
signal general_selected(unit: Dictionary)
signal wave_banner(text: String)
signal game_over(victory: bool)

# 状态
var gold: int = 260
var gate_hp: int = 20
var max_gate_hp: int = 20
var current_wave_idx: int = -1
var wave_active: bool = false
var is_paused: bool = false
var speed_mult: float = 1.0
var auto_skill: bool = false
var game_ended: bool = false

# 选中的建造武将 & 选中的已上阵武将
var placing_general_id: String = ""
var selected_pad_idx: int = -1
var hover_pos: Vector2 = Vector2(-999, -999)

# 实体列表
var units: Array[Dictionary] = []        # 已部署武将
var enemies: Array[Dictionary] = []      # 场上敌军
var projectiles: Array[Dictionary] = []  # 投射物
var fire_zones: Array[Dictionary] = []   # 周瑜赤壁火海
var vfx: Array[Dictionary] = []          # 刀气/落雷/冲击波/贯穿光束
var float_texts: Array[Dictionary] = []  # 伤害飘字
var spawn_queue: Array[Dictionary] = []  # 当前波次待出兵队列

var _wave_timer: float = 0.0
var _between_wave_cd: float = 6.0
var _shake_time: float = 0.0
var _shake_amp: float = 0.0
var _next_uid: int = 1
var _last_upgrade_ms: int = 0
var _float_upg_rect: Rect2 = Rect2()
var _upcoming_plan: Dictionary = {}
var _sfx: Sound8Bit
var _anim_time: float = 0.0
var _ambient_leaves: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = GameData.MAP_SIZE
	size = GameData.MAP_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sfx = Sound8Bit.new()
	add_child(_sfx)
	for i in range(16):
		_ambient_leaves.append({
			"pos": Vector2(randf() * GameData.MAP_SIZE.x, randf() * GameData.MAP_SIZE.y),
			"vx": randf_range(16.0, 32.0),
			"vy": randf_range(5.0, 14.0),
			"phase": randf() * TAU,
			"col": Color("#FEF08A") if (i % 3 == 0) else Color("#BBF7D0")
		})
	_prepare_upcoming_plan(0)
	hud_updated.emit()


func _prepare_upcoming_plan(next_idx: int) -> void:
	if next_idx >= 0 and next_idx < GameData.WAVES.size():
		_upcoming_plan = GameData.generate_wave_plan(next_idx)
	else:
		_upcoming_plan = {}


func reset_battle() -> void:
	gold = 260
	gate_hp = 20
	current_wave_idx = -1
	wave_active = false
	is_paused = false
	speed_mult = 1.0
	game_ended = false
	placing_general_id = ""
	selected_pad_idx = -1
	_shake_time = 0.0
	_shake_amp = 0.0
	_float_upg_rect = Rect2()
	units.clear()
	enemies.clear()
	projectiles.clear()
	fire_zones.clear()
	vfx.clear()
	float_texts.clear()
	spawn_queue.clear()
	_wave_timer = 0.0
	_between_wave_cd = 6.0
	_prepare_upcoming_plan(0)
	hud_updated.emit()
	general_selected.emit({})
	queue_redraw()


func start_next_wave() -> void:
	if game_ended or wave_active:
		return
	if current_wave_idx + 1 >= GameData.WAVES.size():
		return

	# 提前出兵奖励少量军粮
	if not wave_active and current_wave_idx >= 0 and _between_wave_cd > 1.0:
		var bonus: int = int(ceil(_between_wave_cd * 3.0))
		gold += bonus
		_spawn_float_text(Vector2(570, 70), "提前出兵 +%d 粮" % bonus, Color("#FACC15"))

	current_wave_idx += 1
	wave_active = true
	_wave_timer = 0.0
	spawn_queue.clear()

	if _upcoming_plan.is_empty():
		_prepare_upcoming_plan(current_wave_idx)
	var plan: Dictionary = _upcoming_plan
	_upcoming_plan = {}

	for sp_v in plan.get("spawns", []):
		spawn_queue.append(sp_v)

	wave_banner.emit(str(plan.get("title", "")))
	hud_updated.emit()


func is_general_deployed(gen_id: String) -> bool:
	for u in units:
		if str(u["id"]) == gen_id:
			return true
	return false


func select_deployed_general(gen_id: String) -> bool:
	for u in units:
		if str(u["id"]) == gen_id:
			placing_general_id = ""
			selected_pad_idx = int(u["pad_idx"])
			general_selected.emit(u)
			queue_redraw()
			return true
	return false


func select_placing_general(gen_id: String) -> void:
	if not gen_id.is_empty() and is_general_deployed(gen_id):
		select_deployed_general(gen_id)
		return
	placing_general_id = gen_id
	selected_pad_idx = -1
	general_selected.emit({})
	queue_redraw()


func upgrade_selected_unit() -> bool:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_upgrade_ms < 280:
		return false
	var unit := _get_unit_on_pad(selected_pad_idx)
	if unit.is_empty():
		return false
	var lvl: int = int(unit["level"])
	if lvl >= 4:
		return false
	var upg_cost: int = get_upgrade_cost(unit)
	if gold < upg_cost:
		return false

	_last_upgrade_ms = now_ms
	gold -= upg_cost
	unit["level"] = lvl + 1
	unit["damage"] = float(unit["damage"]) * 1.48
	unit["range"] = float(unit["range"]) * 1.07
	unit["attack_rate"] = float(unit["attack_rate"]) * 1.14
	unit["invested"] = int(unit["invested"]) + upg_cost
	_sfx.play_deploy()
	_spawn_float_text(unit["pos"] + Vector2(0, -28), "破境 Lv.%d!" % int(unit["level"]), Color("#D97706"))
	hud_updated.emit()
	general_selected.emit(unit)
	queue_redraw()
	return true


func sell_selected_unit() -> void:
	var idx: int = _find_unit_index_on_pad(selected_pad_idx)
	if idx < 0:
		return
	var unit: Dictionary = units[idx]
	var refund: int = int(round(float(unit["invested"]) * 0.85))
	gold += refund
	_spawn_float_text(unit["pos"], "撤防 +%d 粮" % refund, Color("#15803D"))
	units.remove_at(idx)
	selected_pad_idx = -1
	hud_updated.emit()
	general_selected.emit({})
	queue_redraw()


func cast_selected_skill() -> bool:
	var unit := _get_unit_on_pad(selected_pad_idx)
	if unit.is_empty():
		return false
	return _cast_skill(unit)


func get_upgrade_cost(unit: Dictionary) -> int:
	var base_cost: int = int(GameData.GENERALS[str(unit["id"])]["cost"])
	var lvl: int = int(unit["level"])
	var mult: float = 0.85 if lvl == 1 else (1.45 if lvl == 2 else 2.2)
	return int(round(float(base_cost) * mult))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_pos = event.position
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			placing_general_id = ""
			selected_pad_idx = -1
			general_selected.emit({})
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(event.position)


func _handle_click(pos: Vector2) -> void:
	# 优先检测是否点击了选中武将头顶的快捷「升阶」按钮
	if selected_pad_idx >= 0 and _float_upg_rect.size.x > 0.0 and _float_upg_rect.has_point(pos):
		upgrade_selected_unit()
		return

	var pad_idx: int = _find_pad_at(pos)
	if pad_idx < 0:
		selected_pad_idx = -1
		general_selected.emit({})
		queue_redraw()
		return

	var existing := _get_unit_on_pad(pad_idx)
	if not existing.is_empty():
		# 点击已上阵武将 -> 选中查看/升级/放技能
		placing_general_id = ""
		selected_pad_idx = pad_idx
		general_selected.emit(existing)
		queue_redraw()
		return

	# 空高台：如果正在放置武将则部署
	if not placing_general_id.is_empty():
		_deploy_general(placing_general_id, pad_idx)


func _deploy_general(gen_id: String, pad_idx: int) -> void:
	if not GameData.GENERALS.has(gen_id):
		return
	if is_general_deployed(gen_id):
		_spawn_float_text(GameData.DEPLOY_PADS[pad_idx], "该名将已在阵中!", Color("#B91C1C"))
		placing_general_id = ""
		return
	var cfg: Dictionary = GameData.GENERALS[gen_id]
	var cost: int = int(cfg["cost"])
	if gold < cost:
		_spawn_float_text(GameData.DEPLOY_PADS[pad_idx], "军粮不足!", Color("#F87171"))
		return

	gold -= cost
	var pad_pos: Vector2 = GameData.DEPLOY_PADS[pad_idx]
	var unit := {
		"uid": _next_uid,
		"id": gen_id,
		"name": str(cfg["name"]),
		"pad_idx": pad_idx,
		"pos": pad_pos,
		"level": 1,
		"damage": float(cfg["damage"]),
		"attack_rate": float(cfg["attack_rate"]),
		"range": float(cfg["range"]),
		"splash_radius": float(cfg["splash_radius"]),
		"attack_type": str(cfg["attack_type"]),
		"proj_color": Color(str(cfg["proj_color"])),
		"cooldown": 0.0,
		"energy": 35.0,
		"max_energy": float(cfg["skill_energy"]),
		"invested": cost,
		"kills": 0,
		"facing": 1.0,
		"attack_anim": 0.0
	}
	_next_uid += 1
	units.append(unit)
	selected_pad_idx = pad_idx
	placing_general_id = ""
	_sfx.play_deploy()
	_spawn_float_text(pad_pos + Vector2(0, -24), "%s 出阵!" % str(cfg["name"]), Color("#FEF08A"))
	hud_updated.emit()
	general_selected.emit(unit)
	queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta
	for leaf in _ambient_leaves:
		var lp: Vector2 = leaf["pos"]
		lp.x += float(leaf["vx"]) * delta
		lp.y += (float(leaf["vy"]) + sin(_anim_time * 2.5 + float(leaf["phase"])) * 8.0) * delta
		if lp.x > GameData.MAP_SIZE.x + 10.0:
			lp.x = -10.0
		if lp.y > GameData.MAP_SIZE.y + 10.0:
			lp.y = -10.0
		leaf["pos"] = lp

	if game_ended or is_paused:
		queue_redraw()
		return

	var dt: float = delta * speed_mult
	if _shake_time > 0.0:
		_shake_time = max(0.0, _shake_time - delta)

	_update_spawning(dt)
	_update_fire_zones(dt)
	_update_enemies(dt)
	_update_units(dt)
	_update_projectiles(dt)
	_update_vfx(dt)

	queue_redraw()


func _update_spawning(dt: float) -> void:
	if not wave_active:
		if current_wave_idx >= 0 and current_wave_idx + 1 < GameData.WAVES.size():
			_between_wave_cd -= dt
			if _between_wave_cd <= 0.0:
				start_next_wave()
		return

	_wave_timer += dt
	var i: int = spawn_queue.size() - 1
	while i >= 0:
		var item: Dictionary = spawn_queue[i]
		if _wave_timer >= float(item["time"]):
			_spawn_enemy(str(item["enemy_id"]), int(item["lane"]), float(item["hp_scale"]))
			spawn_queue.remove_at(i)
		i -= 1

	if spawn_queue.is_empty() and enemies.is_empty():
		wave_active = false
		if current_wave_idx + 1 >= GameData.WAVES.size():
			game_ended = true
			game_over.emit(true)
		else:
			var clear_bonus: int = 35 + current_wave_idx * 10
			gold += clear_bonus
			_between_wave_cd = 8.0
			_prepare_upcoming_plan(current_wave_idx + 1)
			_spawn_float_text(Vector2(570, 90), "击退敌军! 赏军粮 +%d" % clear_bonus, Color("#86EFAC"))
			hud_updated.emit()


func _spawn_enemy(enemy_id: String, lane_idx: int, hp_scale: float, custom_pos: Vector2 = Vector2(-999, -999), custom_wp: int = 1, custom_prog: float = 0.0) -> void:
	var cfg: Dictionary = GameData.ENEMIES[enemy_id]
	var lane: Array = GameData.LANES[lane_idx]
	var max_hp: float = float(cfg["hp"]) * hp_scale
	var start_pos: Vector2 = custom_pos if custom_pos.x > -900.0 else lane[0]
	enemies.append({
		"uid": _next_uid,
		"id": enemy_id,
		"name": str(cfg["name"]),
		"lane": lane_idx,
		"wp_idx": custom_wp,
		"pos": start_pos,
		"hp": max_hp,
		"max_hp": max_hp,
		"hp_scale": hp_scale,
		"speed": float(cfg["speed"]),
		"armor": float(cfg["armor"]),
		"reward": int(cfg["reward"]),
		"gate_dmg": int(cfg["gate_dmg"]),
		"scale": int(cfg["scale"]),
		"is_boss": bool(cfg.get("is_boss", false)),
		"is_drummer": bool(cfg.get("is_drummer", false)),
		"split_into": str(cfg.get("split_into", "")),
		"split_count": int(cfg.get("split_count", 0)),
		"aura_cd": 2.2,
		"haste_timer": 0.0,
		"progress": custom_prog,
		"stun_timer": 0.0,
		"slow_timer": 0.0,
		"slow_factor": 1.0,
		"burn_timer": 0.0,
		"burn_dps": 0.0,
		"armor_shred": 0.0,
		"hit_flash": 0.0,
		"bob_phase": randf() * TAU
	})
	_next_uid += 1


func _update_fire_zones(dt: float) -> void:
	var i: int = fire_zones.size() - 1
	while i >= 0:
		var fz: Dictionary = fire_zones[i]
		fz["timer"] = float(fz["timer"]) - dt
		fz["tick"] = float(fz["tick"]) - dt
		if float(fz["tick"]) <= 0.0:
			fz["tick"] = 0.4
			var fpos: Vector2 = fz["pos"]
			var frad: float = float(fz["radius"])
			var fdmg: float = float(fz["dps"]) * 0.4
			for e in enemies.duplicate():
				if (e["pos"] as Vector2).distance_to(fpos) <= frad:
					_damage_enemy(e, fdmg, true, Color("#FB923C"), null)
					e["burn_timer"] = max(float(e["burn_timer"]), 2.5)
					e["burn_dps"] = max(float(e["burn_dps"]), float(fz["dps"]) * 0.45)
		if float(fz["timer"]) <= 0.0:
			fire_zones.remove_at(i)
		i -= 1


func _update_enemies(dt: float) -> void:
	var i: int = enemies.size() - 1
	while i >= 0:
		var e: Dictionary = enemies[i]
		e["hit_flash"] = max(0.0, float(e["hit_flash"]) - dt * 5.0)
		e["bob_phase"] = float(e["bob_phase"]) + dt * 9.0

		# 持续灼烧
		if float(e["burn_timer"]) > 0.0:
			e["burn_timer"] = float(e["burn_timer"]) - dt
			e["hp"] = float(e["hp"]) - float(e["burn_dps"]) * dt

		if float(e["hp"]) <= 0.0:
			_on_enemy_killed(e, null)
			enemies.remove_at(i)
			i -= 1
			continue

		if float(e["slow_timer"]) > 0.0:
			e["slow_timer"] = float(e["slow_timer"]) - dt
			if float(e["slow_timer"]) <= 0.0:
				e["slow_factor"] = 1.0

		if float(e["haste_timer"]) > 0.0:
			e["haste_timer"] = max(0.0, float(e["haste_timer"]) - dt)

		if float(e["stun_timer"]) > 0.0:
			e["stun_timer"] = float(e["stun_timer"]) - dt
			i -= 1
			continue

		# 战鼓手协同技能：每 2.8 秒擂鼓，给周围 125px 内友军回血 10% + 加速 25%
		if bool(e.get("is_drummer", false)):
			e["aura_cd"] = float(e["aura_cd"]) - dt
			if float(e["aura_cd"]) <= 0.0:
				e["aura_cd"] = 2.8
				var dpos: Vector2 = e["pos"]
				vfx.append({"type": "ring", "pos": dpos, "max_r": 125.0, "color": Color("#FACC15"), "t": 0.0, "dur": 0.45})
				for ally in enemies:
					if (ally["pos"] as Vector2).distance_to(dpos) <= 125.0:
						ally["hp"] = min(float(ally["max_hp"]), float(ally["hp"]) + float(ally["max_hp"]) * 0.10)
						ally["haste_timer"] = max(float(ally["haste_timer"]), 2.5)
				_spawn_float_text(dpos + Vector2(0, -26), "擂鼓助威!", Color("#FDE047"))

		# 沿路径移动
		var lane: Array = GameData.LANES[int(e["lane"])]
		var wp_idx: int = int(e["wp_idx"])
		var target_wp: Vector2 = lane[wp_idx]
		var cur_pos: Vector2 = e["pos"]
		var haste_mult: float = 1.25 if float(e["haste_timer"]) > 0.0 else 1.0
		var move_speed: float = float(e["speed"]) * float(e["slow_factor"]) * haste_mult
		var step: float = move_speed * dt
		var to_wp: Vector2 = target_wp - cur_pos
		var dist: float = to_wp.length()

		if dist <= step:
			e["pos"] = target_wp
			e["progress"] = float(e["progress"]) + dist
			wp_idx += 1
			if wp_idx >= lane.size():
				# 攻破城门
				gate_hp = max(0, gate_hp - int(e["gate_dmg"]))
				_sfx.play_gate_hit()
				_trigger_shake(0.25, 7.0)
				_spawn_float_text(Vector2(1060, 320), "城门 -%d" % int(e["gate_dmg"]), Color("#EF4444"))
				enemies.remove_at(i)
				hud_updated.emit()
				if gate_hp <= 0:
					game_ended = true
					game_over.emit(false)
				i -= 1
				continue
			e["wp_idx"] = wp_idx
		else:
			e["pos"] = cur_pos + to_wp.normalized() * step
			e["progress"] = float(e["progress"]) + step
		i -= 1


func _update_units(dt: float) -> void:
	for u in units:
		u["attack_anim"] = max(0.0, float(u["attack_anim"]) - dt * 5.0)
		u["cooldown"] = max(0.0, float(u["cooldown"]) - dt)

		# 自动充能 + 满能量自动释放（若开启自动放技）
		if wave_active and not enemies.is_empty():
			u["energy"] = min(float(u["max_energy"]), float(u["energy"]) + dt * 4.5)

		if auto_skill and float(u["energy"]) >= float(u["max_energy"]):
			if not _find_target(u).is_empty():
				_cast_skill(u)

		if float(u["cooldown"]) <= 0.0:
			var target := _find_target(u)
			if not target.is_empty():
				_perform_attack(u, target)


func _find_target(u: Dictionary) -> Dictionary:
	var upos: Vector2 = u["pos"]
	var urange: float = float(u["range"])
	var best: Dictionary = {}
	var best_score: float = -1.0
	var is_sniper: bool = (str(u["attack_type"]) == "sniper")

	for e in enemies:
		var d: float = upos.distance_to(e["pos"])
		if d <= urange:
			var score: float = (float(e["hp"]) if is_sniper else float(e["progress"]))
			if bool(e["is_boss"]) and is_sniper:
				score += 5000.0
			if score > best_score:
				best_score = score
				best = e
	return best


func _perform_attack(u: Dictionary, target: Dictionary) -> void:
	u["cooldown"] = 1.0 / float(u["attack_rate"])
	u["attack_anim"] = 1.0
	u["energy"] = min(float(u["max_energy"]), float(u["energy"]) + 11.0)
	var upos: Vector2 = u["pos"]
	var tpos: Vector2 = target["pos"]
	var atk_type: String = str(u["attack_type"])
	u["facing"] = 1.0 if tpos.x >= upos.x else -1.0

	_sfx.play_attack(atk_type)

	# 近战名将（关羽/张飞/赵云）：直接挥出武器刀光/枪芒打在敌人身上！
	if atk_type == "cleave" or atk_type == "heavy" or atk_type == "rapid":
		vfx.append({
			"type": "melee",
			"weapon": atk_type,
			"p0": upos + Vector2(0, -6),
			"p1": tpos,
			"color": u["proj_color"],
			"t": 0.0,
			"dur": 0.24 if atk_type != "rapid" else 0.16
		})
		var splash: float = float(u["splash_radius"])
		var dmg: float = float(u["damage"])
		if splash > 0.0:
			for e in enemies.duplicate():
				if (e["pos"] as Vector2).distance_to(tpos) <= splash:
					_apply_attack_effects(e, atk_type, dmg)
					_damage_enemy(e, dmg, false, Color.WHITE, u)
		else:
			_apply_attack_effects(target, atk_type, dmg)
			_damage_enemy(target, dmg, false, Color.WHITE, u)
		return

	# 远程名将（黄忠羽箭 / 诸葛亮雷球 / 周瑜火箭）：发射带方向的实体投射物
	var start_p := upos + Vector2(10.0 * float(u["facing"]), -8.0)
	projectiles.append({
		"pos": start_p,
		"dir": (tpos - start_p).normalized(),
		"target_uid": int(target["uid"]),
		"last_pos": tpos,
		"speed": 560.0 if atk_type == "sniper" else 390.0,
		"damage": float(u["damage"]),
		"splash": float(u["splash_radius"]),
		"attack_type": atk_type,
		"color": u["proj_color"],
		"source_unit": u
	})


func _cast_skill(u: Dictionary) -> bool:
	if float(u["energy"]) < float(u["max_energy"]):
		return false
	var gen_id: String = str(u["id"])
	var upos: Vector2 = u["pos"]
	var urange: float = float(u["range"])

	# 近身/范围绝技必须确认技能范围内确有敌军，防止误按 Space 空放
	var aoe_mult := 0.0
	match gen_id:
		"guanyu": aoe_mult = 1.25
		"zhangfei": aoe_mult = 1.38
		"zhaoyun": aoe_mult = 1.45
		"zhugeliang": aoe_mult = 1.60
	if aoe_mult > 0.0:
		var has_in_range := false
		for e in enemies:
			if upos.distance_to(e["pos"]) <= urange * aoe_mult:
				has_in_range = true
				break
		if not has_in_range:
			_spawn_float_text(upos + Vector2(0, -28), "射程内无敌军!", Color("#FCA5A5"))
			return false

	var target := _find_target(u)
	if target.is_empty() and not enemies.is_empty():
		target = enemies[0]
	if target.is_empty():
		return false

	u["energy"] = 0.0
	u["attack_anim"] = 1.5
	_sfx.play_skill()
	_trigger_shake(0.22, 5.5)

	var dmg: float = float(u["damage"])
	var skill_name: String = str(GameData.GENERALS[gen_id]["skill_name"])
	_spawn_float_text(upos + Vector2(0, -34), "【%s】!" % skill_name, Color("#FEF08A"))

	match gen_id:
		"guanyu":
			# 青龙横扫：超大范围青色刀气 + 破甲
			var rad: float = urange * 1.25
			vfx.append({"type": "ring", "pos": upos, "max_r": rad, "color": Color("#22D3EE"), "t": 0.0, "dur": 0.45})
			for e in enemies.duplicate():
				if upos.distance_to(e["pos"]) <= rad:
					e["armor_shred"] = 10.0
					_damage_enemy(e, dmg * 3.8, true, Color("#22D3EE"), u)

		"zhangfei":
			# 当阳怒吼：大范围眩晕 2.4 秒
			var rad: float = urange * 1.38
			vfx.append({"type": "ring", "pos": upos, "max_r": rad, "color": Color("#F59E0B"), "t": 0.0, "dur": 0.50})
			for e in enemies.duplicate():
				if upos.distance_to(e["pos"]) <= rad:
					e["stun_timer"] = max(float(e["stun_timer"]), 2.4)
					_damage_enemy(e, dmg * 2.2, false, Color("#FACC15"), u)

		"huangzhong":
			# 百步穿杨：贯穿整条直线的必暴金箭
			var dir: Vector2 = ((target["pos"] as Vector2) - upos).normalized()
			var end_p: Vector2 = upos + dir * 950.0
			vfx.append({"type": "beam", "p0": upos, "p1": end_p, "color": Color("#FACC15"), "t": 0.0, "dur": 0.42})
			for e in enemies.duplicate():
				var epos: Vector2 = e["pos"]
				var proj: float = (epos - upos).dot(dir)
				if proj >= 0.0:
					var perp: float = abs((epos - upos).cross(dir))
					if perp <= 34.0:
						_damage_enemy(e, dmg * 4.5, true, Color("#FDE047"), u)

		"zhugeliang":
			# 八卦天雷：5 道天雷轰击敌群 + 强减速
			var hits: int = 0
			for e in enemies.duplicate():
				if hits >= 5:
					break
				if upos.distance_to(e["pos"]) <= urange * 1.6:
					var epos: Vector2 = e["pos"]
					vfx.append({"type": "bolt", "pos": epos, "color": Color("#38BDF8"), "t": 0.0, "dur": 0.42})
					e["slow_timer"] = max(float(e["slow_timer"]), 4.0)
					e["slow_factor"] = 0.5
					_damage_enemy(e, dmg * 2.6, true, Color("#38BDF8"), u)
					hits += 1

		"zhaoyun":
			# 七进七出：银色枪影高速连斩 6 次，动态索敌避免打空已死目标
			for s in range(6):
				var live_in_range: Array[Dictionary] = []
				for e in enemies:
					if float(e["hp"]) > 0.0 and upos.distance_to(e["pos"]) <= urange * 1.45:
						live_in_range.append(e)
				if live_in_range.is_empty():
					break
				var t_e: Dictionary = live_in_range[s % live_in_range.size()]
				vfx.append({"type": "beam", "p0": upos, "p1": t_e["pos"], "color": Color("#F1F5F9"), "t": 0.0, "dur": 0.25})
				_damage_enemy(t_e, dmg * 2.2, true, Color("#E2E8F0"), u)

		"zhouyu":
			# 火烧赤壁：目标区域铺设持续 6 秒火海
			var fpos: Vector2 = target["pos"]
			fire_zones.append({
				"pos": fpos,
				"radius": 92.0,
				"timer": 6.0,
				"tick": 0.0,
				"dps": dmg * 1.85
			})
			vfx.append({"type": "ring", "pos": fpos, "max_r": 95.0, "color": Color("#F97316"), "t": 0.0, "dur": 0.45})

	# 仅当释放绝技的武将正是当前选中武将时才刷新侧栏，避免抢走玩家焦点
	if int(u["pad_idx"]) == selected_pad_idx:
		general_selected.emit(u)
	return true


func _update_projectiles(dt: float) -> void:
	var i: int = projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = projectiles[i]
		var target := _find_enemy_by_uid(int(p["target_uid"]))
		var dest: Vector2 = target["pos"] if not target.is_empty() else p["last_pos"]
		p["last_pos"] = dest
		var cur: Vector2 = p["pos"]
		var to_dest: Vector2 = dest - cur
		var step: float = float(p["speed"]) * dt

		if to_dest.length() <= step + 8.0:
			_on_projectile_hit(p, target, dest)
			projectiles.remove_at(i)
		else:
			var ndir: Vector2 = to_dest.normalized()
			p["dir"] = ndir
			p["pos"] = cur + ndir * step
		i -= 1


func _on_projectile_hit(p: Dictionary, target: Dictionary, hit_pos: Vector2) -> void:
	var dmg: float = float(p["damage"])
	var splash: float = float(p["splash"])
	var atk_type: String = str(p["attack_type"])
	var src_unit = p["source_unit"]

	if splash > 0.0:
		vfx.append({"type": "ring", "pos": hit_pos, "max_r": splash, "color": p["color"], "t": 0.0, "dur": 0.22})
		for e in enemies.duplicate():
			if (e["pos"] as Vector2).distance_to(hit_pos) <= splash:
				_apply_attack_effects(e, atk_type, dmg)
				_damage_enemy(e, dmg, false, Color.WHITE, src_unit)
	elif not target.is_empty():
		_apply_attack_effects(target, atk_type, dmg)
		_damage_enemy(target, dmg, atk_type == "sniper", Color("#FDE047") if atk_type == "sniper" else Color.WHITE, src_unit)


func _apply_attack_effects(e: Dictionary, atk_type: String, dmg: float) -> void:
	if atk_type == "thunder":
		e["slow_timer"] = max(float(e["slow_timer"]), 2.0)
		e["slow_factor"] = min(float(e["slow_factor"]), 0.65)
	elif atk_type == "heavy":
		e["slow_timer"] = max(float(e["slow_timer"]), 0.8)
		e["slow_factor"] = min(float(e["slow_factor"]), 0.75)
	elif atk_type == "fire":
		e["burn_timer"] = max(float(e["burn_timer"]), 3.0)
		e["burn_dps"] = max(float(e["burn_dps"]), dmg * 0.4)


func _damage_enemy(e: Dictionary, raw_dmg: float, ignore_armor: bool, txt_col: Color, src_unit) -> void:
	if float(e["hp"]) <= 0.0:
		return
	var eff_armor: float = 0.0 if ignore_armor else max(0.0, float(e["armor"]) - float(e["armor_shred"]))
	var final_dmg: float = max(4.0, raw_dmg - eff_armor)
	e["hp"] = float(e["hp"]) - final_dmg
	e["hit_flash"] = 1.0
	_spawn_float_text((e["pos"] as Vector2) + Vector2(randf_range(-10, 10), -22), "-%d" % int(round(final_dmg)), txt_col)

	if float(e["hp"]) <= 0.0:
		_on_enemy_killed(e, src_unit)
		var idx: int = enemies.find(e)
		if idx >= 0:
			enemies.remove_at(idx)


func _on_enemy_killed(e: Dictionary, src_unit) -> void:
	gold += int(e["reward"])
	_sfx.play_kill()
	if src_unit is Dictionary:
		src_unit["kills"] = int(src_unit["kills"]) + 1

	# 运兵车被击毁：原地跳出 3 名曹军刀兵协同继续冲锋！
	var split_id: String = str(e.get("split_into", ""))
	var split_cnt: int = int(e.get("split_count", 0))
	if not split_id.is_empty() and split_cnt > 0:
		var epos: Vector2 = e["pos"]
		_spawn_float_text(epos + Vector2(0, -28), "车破伏兵出! +%d" % split_cnt, Color("#FB923C"))
		for k in range(split_cnt):
			var off := Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 12.0))
			_spawn_enemy(split_id, int(e["lane"]), float(e.get("hp_scale", 1.0)), epos + off, int(e["wp_idx"]), float(e["progress"]))

	hud_updated.emit()


func _update_vfx(dt: float) -> void:
	var i: int = vfx.size() - 1
	while i >= 0:
		vfx[i]["t"] = float(vfx[i]["t"]) + dt
		if float(vfx[i]["t"]) >= float(vfx[i]["dur"]):
			vfx.remove_at(i)
		i -= 1

	var j: int = float_texts.size() - 1
	while j >= 0:
		var ft: Dictionary = float_texts[j]
		ft["t"] = float(ft["t"]) + dt
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(0, -28.0 * dt)
		if float(ft["t"]) >= float(ft["dur"]):
			float_texts.remove_at(j)
		j -= 1


func _spawn_float_text(pos: Vector2, text: String, col: Color) -> void:
	if float_texts.size() > 40:
		float_texts.pop_front()
	float_texts.append({"pos": pos, "text": text, "color": col, "t": 0.0, "dur": 0.75})


func _trigger_shake(dur: float, amp: float) -> void:
	_shake_time = max(_shake_time, dur)
	_shake_amp = max(_shake_amp, amp)


func _find_pad_at(pos: Vector2) -> int:
	for idx in range(GameData.DEPLOY_PADS.size()):
		if GameData.DEPLOY_PADS[idx].distance_to(pos) <= 28.0:
			return idx
	return -1


func _get_unit_on_pad(pad_idx: int) -> Dictionary:
	for u in units:
		if int(u["pad_idx"]) == pad_idx:
			return u
	return {}


func _find_unit_index_on_pad(pad_idx: int) -> int:
	for i in range(units.size()):
		if int(units[i]["pad_idx"]) == pad_idx:
			return i
	return -1


func _find_enemy_by_uid(uid: int) -> Dictionary:
	for e in enemies:
		if int(e["uid"]) == uid:
			return e
	return {}


# ==================== 《植物大战僵尸》风 2D 手绘卡通渲染 ====================

var _shake_off: Vector2 = Vector2.ZERO


func _draw() -> void:
	_shake_off = Vector2.ZERO
	if _shake_time > 0.0:
		_shake_off = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
	draw_set_transform(_shake_off, 0.0, Vector2.ONE)

	_draw_terrain()
	_draw_pads()
	_draw_fire_zones()
	_draw_units()
	_draw_enemies()
	_draw_projectiles()
	_draw_vfx()
	_draw_float_texts()


func _draw_terrain() -> void:
	CartoonRenderer.draw_map(self, _anim_time)

	# 战前路线预警：在西侧即将出兵的随机路线入口亮起脉冲提示牌
	if not wave_active and not _upcoming_plan.is_empty():
		var lane_tags: Dictionary = _upcoming_plan.get("lane_tags", {})
		var lane_ys := [115.0, 350.0, 585.0]
		var font := ThemeDB.fallback_font
		var pulse: float = 0.72 + 0.28 * sin(_anim_time * 6.5)
		for li_v in lane_tags.keys():
			var li: int = int(li_v)
			var tags: Array = lane_tags[li_v]
			var txt := "▶ " + "+".join(tags)
			var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var rect := Rect2(82.0, lane_ys[li] - 13.0, tw + 18.0, 24.0)
			draw_rect(rect.grow(2.0), Color(0.23, 0.16, 0.09, pulse))
			draw_rect(rect, Color(0.92, 0.28, 0.22, pulse))
			draw_string(font, Vector2(rect.position.x + 9.0, rect.position.y + 16.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FFFDF5"))


func _draw_pads() -> void:
	var placing: bool = not placing_general_id.is_empty()
	for idx in range(GameData.DEPLOY_PADS.size()):
		var p: Vector2 = GameData.DEPLOY_PADS[idx]
		var occupied: bool = not _get_unit_on_pad(idx).is_empty()
		var hovered: bool = (p.distance_to(hover_pos) <= 28.0)

		CartoonRenderer.draw_pad(self, p, occupied, idx == selected_pad_idx, placing, hovered, _anim_time)

		# 放置时的射程预览
		if hovered and placing and not occupied:
			var cfg: Dictionary = GameData.GENERALS[placing_general_id]
			var r: float = float(cfg["range"])
			draw_circle(p, r, Color(0.80, 0.65, 0.32, 0.14))
			draw_arc(p, r, 0.0, TAU, 48, Color(0.90, 0.76, 0.45, 0.85), 2.0, true)


func _draw_fire_zones() -> void:
	for fz in fire_zones:
		var pos: Vector2 = fz["pos"]
		var rad: float = float(fz["radius"])
		var pulse: float = 0.90 + 0.10 * sin(_anim_time * 12.0)
		draw_circle(pos, rad * pulse, Color(0.98, 0.42, 0.08, 0.30))
		draw_arc(pos, rad * pulse, 0.0, TAU, 36, Color("#F97316"), 3.0, true)


func _draw_units() -> void:
	var font := ThemeDB.fallback_font
	_float_upg_rect = Rect2()
	var selected_unit_for_btn: Dictionary = {}

	var sorted_units := units.duplicate()
	sorted_units.sort_custom(func(a, b): return float((a["pos"] as Vector2).y) < float((b["pos"] as Vector2).y))

	for u in sorted_units:
		var pos: Vector2 = u["pos"]
		var is_sel: bool = (int(u["pad_idx"]) == selected_pad_idx)
		if is_sel:
			selected_unit_for_btn = u
			var r: float = float(u["range"])
			draw_circle(pos, r, Color(0.90, 0.76, 0.42, 0.12))
			draw_arc(pos, r, 0.0, TAU, 56, Color(0.92, 0.78, 0.40, 0.85), 2.2, true)

		# 满怒气脚下金光脉冲环
		var e_ratio: float = clamp(float(u["energy"]) / float(u["max_energy"]), 0.0, 1.0)
		if e_ratio >= 1.0:
			var pulse_r: float = 31.0 + sin(_anim_time * 8.0) * 3.0
			draw_arc(pos + Vector2(0, 4.0), pulse_r, 0.0, TAU, 32, Color("#FACC15"), 2.8, true)

		CartoonRenderer.draw_character(
			self,
			str(u["id"]),
			pos,
			0.96,
			_anim_time,
			float(u["attack_anim"]),
			float(u["facing"]),
			Color.WHITE,
			_shake_off
		)

		# 动态测宽居中名字与星级铭牌
		var stars := "★".repeat(int(u["level"]))
		var label_txt := "%s%s" % [str(u["name"]), stars]
		var txt_w: float = font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var box_w: float = txt_w + 12.0
		var box_rect := Rect2(pos.x - box_w * 0.5, pos.y - 84.0, box_w, 17.0)
		draw_rect(box_rect, Color(0.24, 0.14, 0.07, 0.90))
		draw_rect(box_rect, Color("#E5A93B"), false, 1.4)
		draw_string(font, Vector2(pos.x - txt_w * 0.5, pos.y - 71.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#FEF3C7"))

		# 技能能量条
		var bar_pos := pos + Vector2(-20, 16)
		draw_rect(Rect2(bar_pos, Vector2(40, 6)), Color("#24150B"))
		var bar_col := Color("#FACC15") if e_ratio >= 1.0 else Color("#38BDF8")
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2(38.0 * e_ratio, 4)), bar_col)

	# 选中武将头顶快捷「升阶」悬浮按钮（画在最上层避免被其他武将遮挡）
	if not selected_unit_for_btn.is_empty():
		var lvl: int = int(selected_unit_for_btn["level"])
		if lvl < 4:
			var upos: Vector2 = selected_unit_for_btn["pos"]
			var cost: int = get_upgrade_cost(selected_unit_for_btn)
			var can_afford: bool = gold >= cost
			var btn_txt := "▲ 升阶 %d粮" % cost
			var bw: float = max(88.0, font.get_string_size(btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 18.0)
			var bh: float = 25.0
			var bx: float = clamp(upos.x - bw * 0.5, 6.0, GameData.MAP_SIZE.x - bw - 6.0)
			var by: float = max(6.0, upos.y - 112.0)
			_float_upg_rect = Rect2(bx, by, bw, bh)
			var hovered: bool = _float_upg_rect.has_point(hover_pos)

			var bg_c := Color("#16A34A") if can_afford else Color("#3D2B1F")
			if can_afford and hovered:
				bg_c = Color("#22C55E")
			var border_c := Color("#FDE047") if can_afford else Color("#6B5544")
			var txt_c := Color("#FFFFFF") if can_afford else Color("#A89584")

			draw_rect(_float_upg_rect.grow(1.8), CartoonRenderer.OUTLINE)
			draw_rect(_float_upg_rect, bg_c)
			draw_rect(_float_upg_rect, border_c, false, 1.5)
			var tw: float = font.get_string_size(btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(bx + (bw - tw) * 0.5, by + 17.0), btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, txt_c)


func _draw_enemies() -> void:
	# 按 Y 坐标排序，营造 2.5D 自然前后遮挡层次
	var sorted_enemies := enemies.duplicate()
	sorted_enemies.sort_custom(func(a, b): return float((a["pos"] as Vector2).y) < float((b["pos"] as Vector2).y))

	for e in sorted_enemies:
		var pos: Vector2 = e["pos"]
		var is_boss: bool = bool(e["is_boss"])
		var sc: float = 1.18 if is_boss else 0.92
		var bob: float = abs(sin(float(e["bob_phase"]))) * (2.0 if str(e["id"]) == "chariot" else 4.0)

		# 战鼓加速疾风环
		if float(e["haste_timer"]) > 0.0:
			draw_arc(pos + Vector2(0, 6.0), 22.0 * sc, 0.0, TAU, 20, Color("#FDE047", 0.78), 2.2, true)

		var tint := Color.WHITE
		if float(e["hit_flash"]) > 0.1:
			tint = Color(1.75, 1.75, 1.75, 1.0)
		elif float(e["slow_timer"]) > 0.0:
			tint = Color("#93C5FD")
		elif float(e["burn_timer"]) > 0.0:
			tint = Color("#FDBA74")

		CartoonRenderer.draw_character(
			self,
			str(e["id"]),
			pos + Vector2(0, -bob),
			sc,
			_anim_time,
			0.0,
			1.0,
			tint,
			_shake_off
		)

		var head_y: float = -102.0 * sc if is_boss else -62.0 * sc

		# PvZ 风格头顶旋转眩晕小金星
		if float(e["stun_timer"]) > 0.0:
			var star_c := pos + Vector2(0, head_y - 6.0)
			for k in range(3):
				var a: float = _anim_time * 6.0 + float(k) * (TAU / 3.0)
				var sp := star_c + Vector2(cos(a) * 14.0, sin(a) * 5.0)
				draw_circle(sp, 3.8, CartoonRenderer.OUTLINE)
				draw_circle(sp, 2.4, Color("#FDE047"))

		# 血条
		var bw: float = 64.0 if is_boss else 36.0
		var bh: float = 7.0 if is_boss else 5.5
		var hp_ratio: float = clamp(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
		var bpos := pos + Vector2(-bw * 0.5, head_y - 10.0)
		draw_rect(Rect2(bpos, Vector2(bw, bh)), Color("#24150B"))
		draw_rect(Rect2(bpos + Vector2(1, 1), Vector2((bw - 2.0) * hp_ratio, bh - 2.0)), Color("#DC2626") if is_boss else Color("#EF4444"))


func _draw_projectiles() -> void:
	for p in projectiles:
		CartoonRenderer.draw_projectile(self, p)


func _draw_vfx() -> void:
	for fx in vfx:
		var ftype: String = str(fx["type"])
		if ftype == "melee":
			CartoonRenderer.draw_melee_strike(self, fx)
			continue
		var p_ratio: float = clamp(float(fx["t"]) / float(fx["dur"]), 0.0, 1.0)
		var col: Color = fx["color"]
		col.a = 1.0 - p_ratio
		if ftype == "ring":
			var r: float = lerpf(12.0, float(fx["max_r"]), p_ratio)
			draw_arc(fx["pos"], r, 0.0, TAU, 36, col, 3.5)
		elif ftype == "beam":
			draw_line(fx["p0"], fx["p1"], col, 6.0 * (1.0 - p_ratio * 0.5))
		elif ftype == "bolt":
			var bp: Vector2 = fx["pos"]
			var pts := PackedVector2Array([
				bp + Vector2(0, -140), bp + Vector2(-12, -90), bp + Vector2(10, -45), bp
			])
			draw_polyline(pts, col, 4.0)
			draw_circle(bp, 18.0 * (1.0 - p_ratio), col)

	# 战场随风飘落的微尘与落叶（增加古战场氛围）
	for leaf in _ambient_leaves:
		var lp: Vector2 = leaf["pos"]
		var lc: Color = leaf["col"]
		lc.a = 0.65
		draw_rect(Rect2(lp, Vector2(4, 3)), lc)


func _draw_float_texts() -> void:
	var font := ThemeDB.fallback_font
	for ft in float_texts:
		var col: Color = ft["color"]
		col.a = clamp(1.0 - float(ft["t"]) / float(ft["dur"]), 0.0, 1.0)
		draw_string(font, ft["pos"], str(ft["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
