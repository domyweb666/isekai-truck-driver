class_name NpcSpawner
extends Node3D
## 在卡車前方生成路人、判定撞擊與擦身、回收開過的人。
## 路人密度與種類比例跟著遊戲時間變化（生成表在 GameConfig 的「生成表」群組）。

const RESIDENT_SHIRTS := ["ff8fa3", "7fd1ff", "ffd166", "9be28a", "c9a0ff", "ff9f5a"]

var truck: Truck
var pool: Pool
var obstacles: ObstacleManager
var npcs: Array[Npc] = []
var _next_z := -45.0
## 卡車開過這個位置之後，才會再出下一個訂單角色
var _target_ready_z := 0.0
var stat_targets_spawned := 0
## 生成時為了避開障礙而挪開的次數
var stat_moved := 0
var stat_groups := 0
## 場上飛著的布娃娃
var rags: Array[Ragdoll] = []
## 人群佔住的路段（x = 遠端 z、y = 近端 z），這裡面不放障礙
var group_zones: Array[Vector2] = []
var _next_group := 0.0


func _ready() -> void:
	_next_group = -Game.cfg.group_first
	Events.quake.connect(_on_quake)


func _physics_process(delta: float) -> void:
	if truck == null or not Game.is_playing():
		return
	var cfg := Game.cfg
	var ramp := Game.difficulty()
	var gap_scale := lerpf(1.0, cfg.npc_gap_end_scale, ramp)
	while _next_z > truck.position.z - cfg.spawn_ahead:
		if _next_z < _next_group and _spawn_group(_next_z):
			_next_group = _next_z - randf_range(cfg.group_gap_min, cfg.group_gap_max)
			_next_z = group_zones.back().x - 4.0
			continue
		_spawn(_next_z, ramp)
		_next_z -= randf_range(cfg.spawn_gap_min, cfg.spawn_gap_max) * gap_scale

	# 有訂單、而且場上沒有還沒開過的訂單角色，就在前方放一個
	if Game.order_id >= 0 and truck.position.z < _target_ready_z and not _has_live_target():
		_spawn_target(truck.position.z - cfg.spawn_ahead)
		_target_ready_z = truck.position.z - randf_range(cfg.order_spawn_gap_min, cfg.order_spawn_gap_max)

	while not group_zones.is_empty() and group_zones[0].x > truck.position.z + 20.0:
		group_zones.pop_front()

	var reach_x := truck.hit_half_width() + cfg.npc_radius
	var grounded := truck.position.y < 1.4
	for i in range(npcs.size() - 1, -1, -1):
		var n := npcs[i]
		n.tick(delta, truck)
		var dx := absf(n.position.x - truck.position.x)
		var dz := n.position.z - truck.position.z  # 負值 = 在卡車前面
		if grounded and dx < reach_x and dz > -(truck.half_length() + 0.5) and dz < truck.half_length():
			_hit(n)
			npcs.remove_at(i)
			continue
		if not n.passed and dz > 0.0:
			n.passed = true
			if grounded and dx < reach_x + cfg.near_miss_margin:
				Game.add_near_miss(n.position)
		if dz > 18.0:
			pool.give("npc", n)
			npcs.remove_at(i)
	_bowl()


## 飛在空中的人碰到路人，就把路人也撞飛。被撞飛的人還能繼續撞下一個。
func _bowl() -> void:
	var cfg := Game.cfg
	var radius := cfg.bowl_radius * (1.0 + 0.35 * Game.perk("bouncy"))
	for r in range(rags.size() - 1, -1, -1):
		var rag := rags[r]
		if not rag.is_flying():
			rags.remove_at(r)
			continue
		var c := rag.center()
		var v := rag.flight_velocity()
		if c.y > cfg.bowl_height or v.length_squared() < 36.0:
			continue
		for i in range(npcs.size() - 1, -1, -1):
			var n := npcs[i]
			if absf(n.position.x - c.x) > radius or absf(n.position.z - c.z) > radius:
				continue
			npcs.remove_at(i)
			var vel := v * cfg.bowl_transfer
			vel.x += signf(n.position.x - c.x) * randf_range(0.5, 3.0)
			vel.y = randf_range(cfg.bowl_up_min, cfg.bowl_up_max) + Game.perk("bouncy")
			_knock_by_chain(n, vel, rag.chain)


func _knock_by_chain(n: Npc, vel: Vector3, chain: Dictionary) -> void:
	chain["count"] += 1
	var count: int = chain["count"]
	var boosted: bool = chain["boosted"]
	Game.bowled += 1
	Game.best_chain = maxi(Game.best_chain, count)
	var pts := 0
	if n.kind == Npc.Kind.TARGET:
		pts = Game.add_order_hit(boosted)
	else:
		pts = Game.add_hit(n.points * mini(count, 5), boosted)
	Events.bowled.emit(n.position, count, pts)
	if count == Game.cfg.strike_count:
		Game.strikes += 1
		Game.add_bonus(Game.cfg.strike_bonus)
		Events.strike.emit(n.position, Game.cfg.strike_bonus)
	_launch(n, vel, chain, n.position)


func _on_quake(pos: Vector3, radius: float) -> void:
	var chain := {"count": 0, "boosted": false}
	for i in range(npcs.size() - 1, -1, -1):
		var n := npcs[i]
		var away := n.position - pos
		away.y = 0.0
		if away.length() > radius + truck.half_length() * 0.5:
			continue
		npcs.remove_at(i)
		var vel := away.normalized() * randf_range(4.0, 8.0)
		vel.y = randf_range(8.0, 11.0)
		vel.z -= truck.speed
		_knock_by_chain(n, vel, chain)


func in_group_zone(z: float, margin: float) -> bool:
	for g in group_zones:
		if z > g.x - margin and z < g.y + margin:
			return true
	return false


## 在 z 往前擺一組人：保齡球瓶、排隊人龍或廣場舞。路上有障礙就不擺，回傳 false。
func _spawn_group(z: float) -> bool:
	var spots: Array[Vector2] = []  # x = 橫向位置、y = 往前幾公尺
	var pick := randi() % 3
	var cx := randf_range(-2.0, 2.0)
	match pick:
		0:
			for row in 4:
				for k in row + 1:
					spots.append(Vector2(cx + (k - row * 0.5) * 1.5, row * 1.7))
		1:
			cx = [-4.0, -1.5, 1.5, 4.0][randi() % 4]
			for k in 9:
				spots.append(Vector2(cx, k * 1.8))
		2:
			for row in 3:
				for k in 3:
					spots.append(Vector2(cx + (k - 1) * 1.7, row * 2.0))
	var depth := spots.back().y as float
	if obstacles:
		for o in obstacles.obstacles:
			if o.position.z < z + 9.0 and o.position.z > z - depth - 9.0:
				return false
	for s in spots:
		var n := pool.take("npc") as Npc
		if n == null:
			n = Npc.new()
		n.group = 2 if pick == 2 else 1
		n.kind = Npc.Kind.OFFICE if pick == 1 else Npc.Kind.RESIDENT
		n.shirt = Color("ff5fa8") if pick == 2 else (Color("eef0f5") if pick == 1 else Color("fff3d0"))
		n.points = 100
		n.crossing = false
		n.move_speed = 0.0
		n.move_dir = Vector3(0, 0, -1) if pick == 1 else Vector3(0, 0, 1)
		n.position = Vector3(s.x, 0, z - s.y)
		add_child(n)
		n.prepare()
		npcs.append(n)
	group_zones.append(Vector2(z - depth, z))
	stat_groups += 1
	return true


func _has_live_target() -> bool:
	for n in npcs:
		if n.kind == Npc.Kind.TARGET and not n.passed:
			return true
	return false


func _spawn_target(z: float) -> void:
	var n := pool.take("npc") as Npc
	if n == null:
		n = Npc.new()
	n.kind = Npc.Kind.TARGET
	n.order_id = Game.order_id
	n.shirt = Color(Game.ORDERS[Game.order_id]["color"])
	n.points = Game.cfg.order_points
	n.crossing = false
	n.group = 0
	# 走在路中間，往前走
	n.position = Vector3(randf_range(-3.5, 3.5), 0, z)
	n.move_dir = Vector3(0, 0, -1)
	n.move_speed = 2.0
	n.position.z = _clear_z(n.position)
	add_child(n)
	n.prepare()
	npcs.append(n)
	stat_targets_spawned += 1


## 生成點壓到障礙就往前挪，回傳挪好的 z。
func _clear_z(pos: Vector3) -> float:
	if obstacles == null:
		return pos.z
	var margin := Game.cfg.npc_radius + 0.4
	for i in 4:
		if not obstacles.overlaps(pos, margin):
			break
		pos.z -= 3.5
		if i == 0:
			stat_moved += 1
	return pos.z


func _pick_kind(ramp: float) -> Npc.Kind:
	var cfg := Game.cfg
	# 外送員與慢跑者隨時間變多
	var w_courier := lerpf(cfg.courier_weight_start, cfg.courier_weight_end, ramp)
	var w_jogger := lerpf(cfg.jogger_weight_start, cfg.jogger_weight_end, ramp)
	var r := randf() * (2.0 + w_courier + w_jogger)
	if r < w_courier:
		return Npc.Kind.COURIER
	if r < w_courier + w_jogger:
		return Npc.Kind.JOGGER
	return Npc.Kind.RESIDENT if randf() < 0.5 else Npc.Kind.OFFICE


func _spawn(z: float, ramp: float) -> void:
	var cfg := Game.cfg
	var n := pool.take("npc") as Npc
	if n == null:
		n = Npc.new()
	n.kind = _pick_kind(ramp)
	n.points = 100
	n.crossing = false
	n.group = 0
	match n.kind:
		Npc.Kind.RESIDENT:
			n.shirt = Color(RESIDENT_SHIRTS[randi() % RESIDENT_SHIRTS.size()])
		Npc.Kind.OFFICE:
			n.shirt = Color("eef0f5")
		Npc.Kind.JOGGER:
			n.shirt = Color("ff5a36")
			n.points = 150
		Npc.Kind.COURIER:
			n.shirt = Color("2fae66")
			n.points = 200

	var side := -1.0 if randf() < 0.5 else 1.0
	var r := randf()
	if n.kind == Npc.Kind.JOGGER:
		# 沿著路邊跑
		n.position = Vector3(side * (cfg.road_half_width - 1.2), 0, z)
		n.move_dir = Vector3(0, 0, -1.0 if randf() < 0.5 else 1.0)
		n.move_speed = 3.5
	elif n.kind == Npc.Kind.COURIER:
		# 騎車快速橫越馬路
		n.position = Vector3(-side * (cfg.road_half_width + 1.0), 0, z)
		n.move_dir = Vector3(side, 0, 0)
		n.move_speed = randf_range(3.0, 4.5)
		n.crossing = true
	elif r < 0.55:
		# 過馬路，起點隨機落在路上某處
		n.position = Vector3(randf_range(-cfg.road_half_width, cfg.road_half_width), 0, z)
		n.move_dir = Vector3(side, 0, 0)
		n.move_speed = randf_range(1.2, 2.0)
		n.crossing = true
	elif r < 0.8:
		# 站在路中間（看手機）
		n.position = Vector3(randf_range(-cfg.road_half_width + 1.0, cfg.road_half_width - 1.0), 0, z)
		n.move_speed = 0.0
		n.move_dir = Vector3(0, 0, 1)
	else:
		# 人行道散步
		n.position = Vector3(side * (cfg.road_half_width + 1.8), 0.08, z)
		n.move_dir = Vector3(0, 0, -1.0 if randf() < 0.5 else 1.0)
		n.move_speed = 1.4
	n.position.z = _clear_z(n.position)
	add_child(n)
	n.prepare()
	npcs.append(n)


func _hit(n: Npc) -> void:
	var cfg := Game.cfg
	var boosted := truck.is_smashing()
	var is_target := n.kind == Npc.Kind.TARGET
	var pts := Game.add_order_hit(boosted) if is_target else Game.add_hit(n.points, boosted)

	var up := randf_range(cfg.launch_up_min, cfg.launch_up_max)
	if boosted:
		up *= cfg.launch_boost_up_mult
	var off := clampf((n.position.x - truck.position.x) / (truck.hit_half_width() + cfg.npc_radius), -1.0, 1.0)
	# 正中撞到就低空直飛，像保齡球；擦邊撞到才高高飛起
	if absf(off) < cfg.bowl_center:
		up = randf_range(cfg.bowl_up_min, cfg.bowl_up_max)
	var side := off * cfg.launch_side + randf_range(-1.5, 1.5) + truck.lateral_velocity * 0.5
	var vel := Vector3(side, up, -truck.speed * cfg.launch_forward_mult).limit_length(cfg.launch_max_speed)

	# 生在車頭前面一點，避免一出生就卡在車身裡
	var at := Vector3(n.position.x, 0.05, minf(n.position.z, truck.position.z - truck.half_length() - 0.45))
	_launch(n, vel, {"count": 0, "boosted": boosted}, at)
	_burst(n.position + Vector3(0, 1.2, 0))
	Events.npc_hit.emit(n.position, pts, boosted)
	Game.hit_stop()


## 把路人換成布娃娃丟出去。
func _launch(n: Npc, vel: Vector3, chain: Dictionary, at: Vector3) -> void:
	var full := Game.active_ragdolls < Game.cfg.max_full_ragdolls
	var rag := pool.take("rag_full" if full else "rag_fake") as Ragdoll
	if rag == null:
		rag = Ragdoll.new()
		rag.full = full
		rag.pool = pool
	rag.shirt = n.shirt
	rag.skin = n.skin
	rag.hair = n.hair
	rag.hair_style = n.shown_style
	rag.helmet = n.kind == Npc.Kind.COURIER
	rag.band = n.kind == Npc.Kind.JOGGER
	rag.tie = n.kind == Npc.Kind.OFFICE
	rag.velocity = vel
	rag.truck = truck
	rag.gold = n.kind == Npc.Kind.TARGET
	rag.chain = chain
	rag.position = at
	rag.reset_pose()
	add_child(rag)
	rag.launch()
	if not rags.has(rag):
		rags.append(rag)
	pool.give("npc", n)


func _burst(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 12
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3(0, -12, 0)
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 10.0
	var m := BoxMesh.new()
	m.size = Vector3(0.22, 0.22, 0.22)
	m.material = Greybox.mat(Color("ffe14d"), true)
	p.mesh = m
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
