class_name GameData
extends RefCounted

# 6 位三国名将配置
const GENERALS := {
	"guanyu": {
		"id": "guanyu",
		"name": "关羽",
		"title": "武圣·青龙偃月刀",
		"cost": 100,
		"damage": 38.0,
		"attack_rate": 0.95,
		"range": 145.0,
		"splash_radius": 58.0,
		"proj_color": "#22D3EE",
		"accent": "#2E8B57",
		"skill_name": "青龙横扫",
		"skill_desc": "挥出超大青色刀气横扫射程内所有敌军，造成 3.8 倍爆发伤害并破甲",
		"skill_energy": 100.0,
		"attack_type": "cleave"
	},
	"zhangfei": {
		"id": "zhangfei",
		"name": "张飞",
		"title": "万人敌·丈八蛇矛",
		"cost": 90,
		"damage": 30.0,
		"attack_rate": 0.85,
		"range": 135.0,
		"splash_radius": 45.0,
		"proj_color": "#F59E0B",
		"accent": "#4B5563",
		"skill_name": "当阳怒吼",
		"skill_desc": "震慑周围大范围敌军，造成伤害并眩晕 2.4 秒，强力控场",
		"skill_energy": 90.0,
		"attack_type": "heavy"
	},
	"huangzhong": {
		"id": "huangzhong",
		"name": "黄忠",
		"title": "神射手·养由基弓",
		"cost": 110,
		"damage": 48.0,
		"attack_rate": 0.80,
		"range": 275.0,
		"splash_radius": 0.0,
		"proj_color": "#FACC15",
		"accent": "#D97706",
		"skill_name": "百步穿杨",
		"skill_desc": "射出贯穿战场的金色必暴神箭，对直线上所有敌军造成 4.5 倍穿透伤害",
		"skill_energy": 100.0,
		"attack_type": "sniper"
	},
	"zhugeliang": {
		"id": "zhugeliang",
		"name": "诸葛亮",
		"title": "卧龙·羽扇纶巾",
		"cost": 130,
		"damage": 26.0,
		"attack_rate": 0.90,
		"range": 205.0,
		"splash_radius": 65.0,
		"proj_color": "#60A5FA",
		"accent": "#3B82F6",
		"skill_name": "八卦天雷",
		"skill_desc": "召唤 5 道天雷连续轰击敌群并附加 4 秒 50% 强减速",
		"skill_energy": 110.0,
		"attack_type": "thunder"
	},
	"zhaoyun": {
		"id": "zhaoyun",
		"name": "赵云",
		"title": "常山·亮银龙胆枪",
		"cost": 105,
		"damage": 20.0,
		"attack_rate": 2.35,
		"range": 150.0,
		"splash_radius": 0.0,
		"proj_color": "#E2E8F0",
		"accent": "#64748B",
		"skill_name": "七进七出",
		"skill_desc": "化作银色枪影在射程内高速连斩 6 次，每次造成 2.2 倍暴击伤害",
		"skill_energy": 95.0,
		"attack_type": "rapid"
	},
	"zhouyu": {
		"id": "zhouyu",
		"name": "周瑜",
		"title": "美周郎·赤壁火攻",
		"cost": 120,
		"damage": 22.0,
		"attack_rate": 1.05,
		"range": 195.0,
		"splash_radius": 52.0,
		"proj_color": "#FB923C",
		"accent": "#DC2626",
		"skill_name": "火烧赤壁",
		"skill_desc": "在目标区域铺开持续 6 秒的大片火海，持续灼烧所有经过的敌军",
		"skill_energy": 105.0,
		"attack_type": "fire"
	}
}

# 当前上阵武将列表（谋士暂不上场，待后续单独设计计策/阵法机制）
const GENERAL_ORDER: Array[String] = [
	"guanyu", "zhangfei", "zhaoyun", "huangzhong"
]

# 敌军兵种配置（长坂坡曹军追兵）
const ENEMIES := {
	"yellow_turban": {
		"id": "yellow_turban",
		"name": "曹军步卒",
		"hp": 95.0,
		"speed": 62.0,
		"armor": 0.0,
		"reward": 14,
		"gate_dmg": 1,
		"scale": 3
	},
	"cavalry": {
		"id": "cavalry",
		"name": "虎豹骑",
		"hp": 115.0,
		"speed": 108.0,
		"armor": 2.0,
		"reward": 18,
		"gate_dmg": 1,
		"scale": 3
	},
	"shield": {
		"id": "shield",
		"name": "曹营重盾兵",
		"hp": 290.0,
		"speed": 44.0,
		"armor": 10.0,
		"reward": 26,
		"gate_dmg": 2,
		"scale": 3
	},
	"drummer": {
		"id": "drummer",
		"name": "曹军战鼓手",
		"hp": 110.0,
		"speed": 56.0,
		"armor": 1.0,
		"reward": 24,
		"gate_dmg": 1,
		"scale": 3,
		"is_drummer": true
	},
	"chariot": {
		"id": "chariot",
		"name": "运兵轒辒车",
		"hp": 340.0,
		"speed": 42.0,
		"armor": 6.0,
		"reward": 32,
		"gate_dmg": 2,
		"scale": 3,
		"split_into": "yellow_turban",
		"split_count": 3
	},
	"lubu": {
		"id": "lubu",
		"name": "虎痴·许褚",
		"hp": 1850.0,
		"speed": 52.0,
		"armor": 12.0,
		"reward": 200,
		"gate_dmg": 5,
		"scale": 4,
		"is_boss": true
	}
}

# 战场逻辑尺寸：1140 x 700，三路汇攻虎牢关城门
const MAP_SIZE := Vector2(1140, 700)

# 三条进攻路线（0=北山道, 1=中峡奇袭道, 2=南水路河道）
const LANES := [
	[
		Vector2(-20, 115), Vector2(180, 115), Vector2(260, 210),
		Vector2(470, 210), Vector2(560, 110), Vector2(790, 110),
		Vector2(890, 240), Vector2(1010, 350), Vector2(1115, 350)
	],
	[
		Vector2(-20, 350), Vector2(220, 350), Vector2(360, 310),
		Vector2(560, 350), Vector2(760, 350), Vector2(920, 350),
		Vector2(1115, 350)
	],
	[
		Vector2(-20, 585), Vector2(200, 585), Vector2(310, 495),
		Vector2(520, 495), Vector2(620, 595), Vector2(820, 595),
		Vector2(920, 455), Vector2(1010, 350), Vector2(1115, 350)
	]
]

# 18 个高台点将台坐标（覆盖单路、弯道与三路交汇咽喉）
const DEPLOY_PADS: Array[Vector2] = [
	# 北山道附近
	Vector2(140, 195), Vector2(360, 130), Vector2(465, 275),
	Vector2(665, 185), Vector2(780, 190),
	# 中路峡谷上下
	Vector2(130, 285), Vector2(280, 415), Vector2(455, 385),
	Vector2(660, 285), Vector2(660, 420), Vector2(835, 285),
	# 南水路附近
	Vector2(150, 505), Vector2(375, 575), Vector2(515, 575),
	Vector2(725, 520), Vector2(835, 425),
	# 汉津渡口前最后防线（避开斜路，覆盖三路汇合点）
	Vector2(985, 245), Vector2(985, 455)
]

# 多兵种协同编队模板（每个编队有固定战力值，保证每关总强度恒定）
const SQUADS := {
	"blade_vanguard": {
		"tag": "刀兵阵",
		"power": 100,
		"members": [
			{"enemy": "yellow_turban", "count": 6, "interval": 0.95, "delay": 0.0}
		]
	},
	"blade_drummer": {
		"tag": "鼓舞刀阵",
		"power": 140,
		"members": [
			{"enemy": "yellow_turban", "count": 4, "interval": 0.80, "delay": 0.0},
			{"enemy": "drummer", "count": 1, "interval": 1.0, "delay": 1.4},
			{"enemy": "yellow_turban", "count": 2, "interval": 0.80, "delay": 2.4}
		]
	},
	"cavalry_raid": {
		"tag": "虎豹骑",
		"power": 150,
		"members": [
			{"enemy": "cavalry", "count": 6, "interval": 0.65, "delay": 0.0}
		]
	},
	"shield_drummer": {
		"tag": "盾鼓铁壁",
		"power": 200,
		"members": [
			{"enemy": "shield", "count": 2, "interval": 1.1, "delay": 0.0},
			{"enemy": "drummer", "count": 1, "interval": 1.0, "delay": 1.6},
			{"enemy": "yellow_turban", "count": 4, "interval": 0.65, "delay": 2.2}
		]
	},
	"chariot_push": {
		"tag": "车步突击",
		"power": 210,
		"members": [
			{"enemy": "chariot", "count": 1, "interval": 1.0, "delay": 0.0},
			{"enemy": "drummer", "count": 1, "interval": 1.0, "delay": 1.1},
			{"enemy": "yellow_turban", "count": 4, "interval": 0.7, "delay": 1.8}
		]
	},
	"shield_cavalry": {
		"tag": "盾骑穿插",
		"power": 230,
		"members": [
			{"enemy": "shield", "count": 2, "interval": 1.0, "delay": 0.0},
			{"enemy": "cavalry", "count": 5, "interval": 0.55, "delay": 1.8}
		]
	},
	"elite_combined": {
		"tag": "精锐混编",
		"power": 300,
		"members": [
			{"enemy": "shield", "count": 2, "interval": 1.0, "delay": 0.0},
			{"enemy": "chariot", "count": 1, "interval": 1.0, "delay": 1.4},
			{"enemy": "drummer", "count": 1, "interval": 1.0, "delay": 2.2},
			{"enemy": "cavalry", "count": 5, "interval": 0.55, "delay": 3.0}
		]
	},
	"boss_xuchu": {
		"tag": "许褚亲卫",
		"power": 500,
		"members": [
			{"enemy": "shield", "count": 2, "interval": 0.9, "delay": 0.0},
			{"enemy": "lubu", "count": 1, "interval": 1.0, "delay": 1.8},
			{"enemy": "drummer", "count": 1, "interval": 1.0, "delay": 2.6}
		]
	}
}

# 10 波恒定战力预算配置（路线完全随机，每次开局与每波都不同，但每波总强度一致）
const WAVES := [
	{"title": "第 1 波 · 曹军先遣", "lanes": 1, "budget": 100, "pool": ["blade_vanguard"]},
	{"title": "第 2 波 · 鼓声初响", "lanes": 2, "budget": 240, "pool": ["blade_vanguard", "blade_drummer"]},
	{"title": "第 3 波 · 协同突进", "lanes": 2, "budget": 300, "pool": ["blade_drummer", "cavalry_raid"]},
	{"title": "第 4 波 · 盾鼓合围", "lanes": 2, "budget": 360, "pool": ["shield_drummer", "cavalry_raid", "blade_drummer"]},
	{"title": "第 5 波 · 轒辒车攻势", "lanes": 3, "budget": 480, "pool": ["chariot_push", "cavalry_raid", "blade_drummer"]},
	{"title": "第 6 波 · 铁壁穿插", "lanes": 3, "budget": 560, "pool": ["shield_drummer", "shield_cavalry", "blade_drummer"]},
	{"title": "第 7 波 · 三路协同", "lanes": 3, "budget": 640, "pool": ["chariot_push", "shield_cavalry", "shield_drummer"]},
	{"title": "第 8 波 · 精锐压境", "lanes": 3, "budget": 740, "pool": ["elite_combined", "shield_cavalry", "chariot_push"]},
	{"title": "第 9 波 · 决战长坂桥", "lanes": 3, "budget": 860, "pool": ["elite_combined", "shield_cavalry", "chariot_push", "shield_drummer"]},
	{"title": "第 10 波 · 虎痴许褚总攻！（最终 BOSS）", "lanes": 3, "budget": 920, "pool": ["shield_cavalry", "chariot_push", "shield_drummer"], "force_boss": true}
]

const LANE_NAMES := ["当阳山", "长坂坡", "汉水岸"]


# 动态生成单波出兵方案：严格按 budget 保持每关强度一致，随机抽取进攻路线与协同编队
static func generate_wave_plan(wave_idx: int) -> Dictionary:
	var cfg: Dictionary = WAVES[clamp(wave_idx, 0, WAVES.size() - 1)]
	var lane_count: int = int(cfg["lanes"])
	var budget: int = int(cfg["budget"])
	var pool: Array = cfg["pool"]
	var hp_scale: float = 1.0 + float(wave_idx) * 0.14

	# 随机打乱 3 条路线顺序
	var lanes: Array[int] = [0, 1, 2]
	lanes.shuffle()
	var active_lanes: Array[int] = []
	for i in range(min(lane_count, 3)):
		active_lanes.append(lanes[i])

	var chosen_squads: Array[String] = []
	var used_power: int = 0

	if bool(cfg.get("force_boss", false)):
		chosen_squads.append("boss_xuchu")
		used_power += int(SQUADS["boss_xuchu"]["power"])

	# 按恒定战力预算抽取协同编队，确保每条激活路线至少有 1 支编队
	var guard: int = 0
	while (used_power < budget or chosen_squads.size() < active_lanes.size()) and guard < 20:
		guard += 1
		var remain: int = budget - used_power
		var candidates: Array[String] = []
		for sid_v in pool:
			var sid := str(sid_v)
			if int(SQUADS[sid]["power"]) <= remain + 40:
				candidates.append(sid)
		if candidates.is_empty():
			if chosen_squads.size() < active_lanes.size():
				# 预算已满但仍有激活路线未分配编队时，补选编队池中战力最低的一支
				var lightest: String = str(pool[0])
				for sid_v in pool:
					var sid := str(sid_v)
					if int(SQUADS[sid]["power"]) < int(SQUADS[lightest]["power"]):
						lightest = sid
				chosen_squads.append(lightest)
				used_power += int(SQUADS[lightest]["power"])
				continue
			if remain >= 80:
				chosen_squads.append("blade_vanguard")
				used_power += 100
			break
		var pick: String = candidates[randi() % candidates.size()]
		chosen_squads.append(pick)
		used_power += int(SQUADS[pick]["power"])

	# 将编队轮流分配到随机选出的路线上，并汇总每路的预告标签
	var spawns: Array[Dictionary] = []
	var lane_tags: Dictionary = {}
	var lane_time_offset: Dictionary = {}

	for i in range(chosen_squads.size()):
		var sid: String = chosen_squads[i]
		var sq: Dictionary = SQUADS[sid]
		var lane_idx: int = active_lanes[i % active_lanes.size()]
		var base_delay: float = float(lane_time_offset.get(lane_idx, float(i % active_lanes.size()) * 1.4))

		if not lane_tags.has(lane_idx):
			lane_tags[lane_idx] = []
		var tag_list: Array = lane_tags[lane_idx]
		if not tag_list.has(str(sq["tag"])):
			tag_list.append(str(sq["tag"]))

		var max_end_t: float = base_delay
		for m_v in sq["members"]:
			var m: Dictionary = m_v
			var cnt: int = int(m["count"])
			var dly: float = float(m["delay"])
			var ivl: float = float(m["interval"])
			for k in range(cnt):
				var t: float = base_delay + dly + float(k) * ivl
				spawns.append({
					"time": t,
					"enemy_id": str(m["enemy"]),
					"lane": lane_idx,
					"hp_scale": hp_scale
				})
				max_end_t = max(max_end_t, t)
		lane_time_offset[lane_idx] = max_end_t + 2.4

	var route_parts: PackedStringArray = []
	for li in active_lanes:
		if lane_tags.has(li):
			route_parts.append(LANE_NAMES[li])

	return {
		"title": "%s（来袭：%s）" % [str(cfg["title"]), " + ".join(route_parts)],
		"active_lanes": active_lanes,
		"lane_tags": lane_tags,
		"spawns": spawns
	}
