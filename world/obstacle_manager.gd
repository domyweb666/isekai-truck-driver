class_name ObstacleManager
extends Node3D
## 障礙的生成、回收，以及跟卡車、警車的碰撞。
## 一排只放一個障礙，所以永遠有路可以閃。

var truck: Truck
var police: PoliceManager
var spawner: NpcSpawner
var pool: Pool
var obstacles: Array[Obstacle] = []
var stat_slowed := 0
var stat_smashed := 0
var stat_police_crashed := 0
## 生成時為了不跟路人疊在一起而挪開的次數
var stat_npc_moved := 0

var _next_z := 0.0


func _ready() -> void:
	# 開局這段距離內不放障礙，讓新玩家先撞到人
	_next_z = -Game.cfg.obstacle_free_distance
	Events.quake.connect(_on_quake)


func _on_quake(pos: Vector3, radius: float) -> void:
	for o in obstacles:
		if o.knocked or o.kind == Obstacle.Kind.RAMP or o.position.distance_to(pos) > radius + o.half_l:
			continue
		o.knock(1.0 if o.position.x >= pos.x else -1.0, truck.speed, true)
		Game.add_bonus(Game.cfg.obstacle_points)
		Events.obstacle_smashed.emit(o.position, Game.cfg.obstacle_points)


## 這個位置的跳台高度，警車開過去時用
func ramp_height(pos: Vector3) -> float:
	for o in obstacles:
		var h := o.ramp_height(pos)
		if h > 0.0:
			return h
	return 0.0


func _physics_process(delta: float) -> void:
	if truck == null or not Game.is_playing():
		return
	var cfg := Game.cfg
	var gap := lerpf(cfg.obstacle_gap_start, cfg.obstacle_gap_end, Game.difficulty())
	while _next_z > truck.position.z - cfg.spawn_ahead:
		_spawn(_next_z)
		_next_z -= gap * randf_range(0.7, 1.3)

	for i in range(obstacles.size() - 1, -1, -1):
		var o := obstacles[i]
		if o.tick(delta) or o.position.z > truck.position.z + 20.0:
			pool.give("obstacle", o)
			obstacles.remove_at(i)
			continue
		if o.knocked:
			continue

		# 會動的障礙（垃圾車）開到路人身上時，把人往旁邊擠開
		if o.speed > 0.0 and spawner:
			var margin := cfg.npc_radius + 0.1
			for n in spawner.npcs:
				var ndx := n.position.x - o.position.x
				if absf(ndx) < o.half_w + margin and absf(n.position.z - o.position.z) < o.half_l + margin:
					n.position.x = o.position.x + (1.0 if ndx >= 0.0 else -1.0) * (o.half_w + margin)

		# 卡車撞上
		var dx := o.position.x - truck.position.x
		var dz := o.position.z - truck.position.z
		if o.kind == Obstacle.Kind.RAMP:
			if not o.used and not truck.is_airborne() and absf(dx) < o.half_w + 0.5 and dz > -o.half_l - 1.5 and dz < o.half_l:
				o.used = true
				truck.jump()
			continue
		if truck.position.y < 1.2 and absf(dx) < o.half_w + truck.half_width() and absf(dz) < o.half_l + truck.half_length():
			var side := signf(dx) if absf(dx) > 0.05 else (1.0 if randf() < 0.5 else -1.0)
			if truck.is_smashing():
				# 加速或暴走中：直接撞飛，不掉速
				o.knock(side, truck.speed, true)
				Game.add_bonus(cfg.obstacle_points)
				Events.obstacle_smashed.emit(o.position, cfg.obstacle_points)
				stat_smashed += 1
			else:
				o.knock(side, truck.speed * 0.6, false)
				truck.slow()
				stat_slowed += 1
			continue

		# 警車撞上：警車出局
		if police == null:
			continue
		for car in police.chasers:
			if car.position.y > 1.0:
				continue
			var cdx := o.position.x - car.position.x
			var cdz := o.position.z - car.position.z
			if absf(cdx) < o.half_w + PoliceCar.HALF_WIDTH and absf(cdz) < o.half_l + PoliceCar.HALF_LENGTH:
				police.knock_out(car, -signf(cdx) if absf(cdx) > 0.05 else 1.0, true)
				o.knock(signf(cdx) if absf(cdx) > 0.05 else -1.0, car.speed * 0.5, false)
				stat_police_crashed += 1
				break


func _spawn(z: float) -> void:
	var cfg := Game.cfg
	# 人群的位置留空，讓玩家可以整排撞下去
	if spawner and spawner.in_group_zone(z, 9.0):
		return
	var o := pool.take("obstacle") as Obstacle
	if o == null:
		o = Obstacle.new()
	var r := randf()
	var x := 0.0
	if randf() < cfg.ramp_chance:
		o.kind = Obstacle.Kind.RAMP
		x = [-3.0, 0.0, 3.0][randi() % 3]
	elif r < 0.5:
		o.kind = Obstacle.Kind.PARKED_CAR
		x = (-1.0 if randf() < 0.5 else 1.0) * (cfg.road_half_width - 1.1)
	elif r < 0.85:
		o.kind = Obstacle.Kind.BARRIER
		x = [-3.0, 0.0, 3.0][randi() % 3]
	else:
		o.kind = Obstacle.Kind.GARBAGE_TRUCK
		x = -1.5 if randf() < 0.5 else 1.5
	o.position = Vector3(x, 0, z)
	add_child(o)
	o.prepare()
	obstacles.append(o)
	# 已經站在這裡的路人往前挪到障礙前面，免得疊在一起
	if spawner:
		var margin := cfg.npc_radius + 0.4
		for n in spawner.npcs:
			if absf(n.position.x - x) < o.half_w + margin and absf(n.position.z - z) < o.half_l + margin:
				n.position.z = z - o.half_l - margin - 0.5
				stat_npc_moved += 1


## 這個位置有沒有壓在還立著的障礙上。margin = 多留的空隙。
func overlaps(pos: Vector3, margin: float) -> bool:
	for o in obstacles:
		if o.knocked:
			continue
		if absf(pos.x - o.position.x) < o.half_w + margin and absf(pos.z - o.position.z) < o.half_l + margin:
			return true
	return false
