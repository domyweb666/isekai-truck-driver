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


func _physics_process(delta: float) -> void:
	if truck == null or not Game.is_playing():
		return
	var cfg := Game.cfg
	var ramp := Game.difficulty()
	var gap_scale := lerpf(1.0, cfg.npc_gap_end_scale, ramp)
	while _next_z > truck.position.z - cfg.spawn_ahead:
		_spawn(_next_z, ramp)
		_next_z -= randf_range(cfg.spawn_gap_min, cfg.spawn_gap_max) * gap_scale

	# 有訂單、而且場上沒有還沒開過的訂單角色，就在前方放一個
	if Game.order_id >= 0 and truck.position.z < _target_ready_z and not _has_live_target():
		_spawn_target(truck.position.z - cfg.spawn_ahead)
		_target_ready_z = truck.position.z - randf_range(cfg.order_spawn_gap_min, cfg.order_spawn_gap_max)

	var reach_x := cfg.truck_half_width + cfg.npc_radius
	for i in range(npcs.size() - 1, -1, -1):
		var n := npcs[i]
		n.tick(delta, truck)
		var dx := absf(n.position.x - truck.position.x)
		var dz := n.position.z - truck.position.z  # 負值 = 在卡車前面
		if dx < reach_x and dz > -(Truck.HALF_LENGTH + 0.5) and dz < Truck.HALF_LENGTH:
			_hit(n)
			npcs.remove_at(i)
			continue
		if not n.passed and dz > 0.0:
			n.passed = true
			if dx < reach_x + cfg.near_miss_margin:
				Game.add_near_miss(n.position)
		if dz > 18.0:
			pool.give("npc", n)
			npcs.remove_at(i)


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
	var boosted := truck.is_boosting()
	var is_target := n.kind == Npc.Kind.TARGET
	var pts := Game.add_order_hit(boosted) if is_target else Game.add_hit(n.points, boosted)

	var up := randf_range(cfg.launch_up_min, cfg.launch_up_max)
	if boosted:
		up *= cfg.launch_boost_up_mult
	var off := clampf((n.position.x - truck.position.x) / (cfg.truck_half_width + cfg.npc_radius), -1.0, 1.0)
	var side := off * cfg.launch_side + randf_range(-1.5, 1.5) + truck.lateral_velocity * 0.5
	var vel := Vector3(side, up, -truck.speed * cfg.launch_forward_mult).limit_length(cfg.launch_max_speed)

	var full := Game.active_ragdolls < cfg.max_full_ragdolls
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
	rag.gold = is_target
	# 生在車頭前面一點，避免一出生就卡在車身裡
	rag.position = Vector3(n.position.x, 0.05, minf(n.position.z, truck.position.z - Truck.HALF_LENGTH - 0.45))
	rag.reset_pose()
	add_child(rag)
	rag.launch()

	_burst(n.position + Vector3(0, 1.2, 0))
	Events.npc_hit.emit(n.position, pts, boosted)
	Game.hit_stop()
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
