class_name PoliceManager
extends Node3D
## 警察系統：依星級生成警車、追逐 AI、攔路警車、貼身判定。
## 警車不是物理物件，位置全部自己算，所以數量多也很省。

const SIDE_GAP := 2.6      # 並排時車身中心的橫向距離
const CONTACT_X := 2.15    # 橫向小於這個算碰到
const CONTACT_Z := 5.0     # 縱向小於這個算碰到
const BEHIND_Z := 6.2      # 跟在正後方時的距離
const BLOCK_X := 3.2       # 攔路警車是橫著停的，所以比較寬
const BLOCK_Z := 3.8

var truck: Truck
var obstacles: ObstacleManager
var chasers: Array[PoliceCar] = []
var blockers: Array[PoliceCar] = []
## 貼身的警車數，給 HUD 與測試看
var near_count := 0
var stat_rammed := 0
var stat_shoved := 0

var _respawn_wait := 0.0


func _ready() -> void:
	Events.quake.connect(_on_quake)


func _on_quake(pos: Vector3, radius: float) -> void:
	for list: Array[PoliceCar] in [chasers, blockers]:
		for i in range(list.size() - 1, -1, -1):
			var car := list[i]
			var flat := car.position - pos
			flat.y = 0.0
			if flat.length() > radius + PoliceCar.HALF_LENGTH:
				continue
			list.remove_at(i)
			car.wreck(1.0 if car.position.x >= pos.x else -1.0, truck.speed)
			Game.add_police_down(car.position, true)
			_respawn_wait = Game.cfg.police_respawn_delay


## 最近的追逐警車離卡車多遠，給警笛音量用
func nearest_distance() -> float:
	var best := 999.0
	for car in chasers:
		best = minf(best, car.position.distance_to(truck.position))
	return best


var _blocker_wait := 3.0


func _physics_process(delta: float) -> void:
	if truck == null:
		return
	var cfg := Game.cfg
	if not Game.is_playing():
		_stop_all(delta)
		return

	var level := Game.wanted_level
	_respawn_wait -= delta
	if chasers.size() < cfg.police_count[level] and _respawn_wait <= 0.0:
		_spawn_chaser()
		_respawn_wait = 1.0

	var edge := cfg.road_half_width + 0.2
	# 暴走時卡車變大，接觸範圍跟著變大；飛在空中時誰都碰不到
	var contact_x := CONTACT_X + (truck.grow - 1.0) * cfg.truck_half_width
	var contact_z := CONTACT_Z + (truck.grow - 1.0) * Truck.HALF_LENGTH
	var in_air := truck.position.y > 1.2
	near_count = 0
	for i in range(chasers.size() - 1, -1, -1):
		var car := chasers[i]
		var dx := car.position.x - truck.position.x
		var dz := car.position.z - truck.position.z  # 正值 = 在卡車後面

		# 目標位置：前兩台分別靠左右並排，其餘跟在後面。1 星只跟不貼。
		var slot_x := truck.position.x
		var slot_z := BEHIND_Z + maxf(0.0, float(i - 2)) * 5.5
		if level <= 1:
			slot_z = cfg.police_catchup_distance
		elif i < 2:
			# 第一台走自己所在的那一側，第二台走另一側；那一側沒路就換邊
			var side := _side_of(i)
			if absf(truck.position.x + side * SIDE_GAP) > edge:
				side = -side
			car.side = side
			slot_x = truck.position.x + side * SIDE_GAP
			slot_z = 0.3

		# 降星後多出來的警車：放慢落後，離遠了就收隊
		var retreating := i >= cfg.police_count[level]
		if retreating:
			slot_x = car.position.x
			slot_z = 80.0
			if dz > 38.0:
				car.queue_free()
				chasers.remove_at(i)
				continue

		# 前方近距離有障礙會試著閃，但看得不遠，來不及就會撞上
		if obstacles:
			for o in obstacles.obstacles:
				var o_ahead := car.position.z - o.position.z
				var need := o.half_w + PoliceCar.HALF_WIDTH + 0.3
				if not o.knocked and o.kind != Obstacle.Kind.RAMP and o_ahead > 0.0 and o_ahead < cfg.police_obstacle_lookahead + o.half_l \
						and absf(car.position.x - o.position.x) < need:
					slot_x = o.position.x + (1.0 if car.position.x >= o.position.x else -1.0) * need
					break

		# 前進速度
		var gap := dz - slot_z  # 正值 = 還沒到位
		var top := truck.base_speed * (0.6 if retreating else cfg.police_speed[level])
		if gap > cfg.police_catchup_distance and not retreating:
			top += cfg.police_catchup_bonus
		var want := minf(truck.speed + clampf(gap * 2.0, -10.0, 12.0), top)
		car.speed = move_toward(car.speed, want, 14.0 * delta)
		var new_z := car.position.z - car.speed * delta
		# 正後方有卡車擋著就超不過去
		# （只管真的在後面的車。已經並排的車被卡車擠到時，走下面的碰撞處理）
		if not in_air and absf(dx) < CONTACT_X and dz >= CONTACT_Z:
			new_z = maxf(new_z, truck.position.z + CONTACT_Z + 0.1)
		car.position.z = new_z
		dz = car.position.z - truck.position.z

		# 橫向
		car.position.x = move_toward(car.position.x, slot_x, cfg.police_lateral_speed * delta)
		# 警車之間保持距離
		for j in i:
			var other := chasers[j]
			if absf(other.position.z - car.position.z) < 4.8 and absf(other.position.x - car.position.x) < 2.2:
				car.position.z += 6.0 * delta
		dx = car.position.x - truck.position.x
		# 開過跳台時跟著升高，離開後落下
		var ramp := obstacles.ramp_height(car.position) if obstacles else 0.0
		car.position.y = ramp if ramp > 0.0 else move_toward(car.position.y, 0.0, 6.0 * delta)

		# 跟卡車碰到
		if not in_air and absf(dx) < contact_x and absf(dz) < contact_z:
			var side := signf(dx) if absf(dx) > 0.01 else (1.0 if randf() < 0.5 else -1.0)
			if truck.is_smashing():
				_wreck(car, side, true)
				chasers.remove_at(i)
				continue
			# 被卡車擠開；擠到路邊就撞柵欄出局
			car.position.x = truck.position.x + side * CONTACT_X
			if absf(car.position.x) > cfg.road_half_width + 0.9:
				_wreck(car, side, true)
				chasers.remove_at(i)
				continue

		car.rotation.y = lerpf(car.rotation.y, clampf((car.position.x - slot_x) * 0.08, -0.25, 0.25), clampf(8.0 * delta, 0.0, 1.0))

		# 貼身判定：車身之間的空隙
		var gx := maxf(0.0, absf(dx) - CONTACT_X)
		var gz := maxf(0.0, absf(dz) - CONTACT_Z)
		if not in_air and not Game.is_fever() and Vector2(gx, gz).length() < cfg.bust_range:
			near_count += 1

	_update_blockers(delta, level)
	Game.update_bust(near_count, delta)


func _side_of(index: int) -> float:
	if index == 1 and chasers[0].side != 0.0:
		return -chasers[0].side
	var car := chasers[index]
	if car.side != 0.0:
		return car.side
	return 1.0 if car.position.x >= truck.position.x else -1.0


func _spawn_chaser() -> void:
	var cfg := Game.cfg
	var car := PoliceCar.new()
	car.position = Vector3(randf_range(-4.0, 4.0), 0, truck.position.z + cfg.police_spawn_behind + chasers.size() * 6.0)
	car.speed = truck.speed
	add_child(car)
	chasers.append(car)


## 給其他系統用（例如警車撞上障礙）
func knock_out(car: PoliceCar, side: float, reward: bool) -> void:
	var i := chasers.find(car)
	if i < 0:
		return
	chasers.remove_at(i)
	car.wreck(side, car.speed)
	Game.add_police_down(car.position, reward)
	_respawn_wait = Game.cfg.police_respawn_delay


func _wreck(car: PoliceCar, side: float, reward: bool) -> void:
	if truck.is_smashing():
		stat_rammed += 1
	else:
		stat_shoved += 1
	car.wreck(side, truck.speed)
	Game.add_police_down(car.position, reward)
	_respawn_wait = Game.cfg.police_respawn_delay


## 4 星起，前方定時出現攔路警車。5 星一次兩台，中間留一個缺口。
func _update_blockers(delta: float, level: int) -> void:
	var cfg := Game.cfg
	if level >= 4:
		_blocker_wait -= delta
		if _blocker_wait <= 0.0:
			_blocker_wait = cfg.blocker_interval_5 if level >= 5 else cfg.blocker_interval_4
			if level >= 5:
				# 兩台固定不動，缺口大約 1.5 個車身寬
				var hole := randf_range(-1.0, 1.0)
				_spawn_blocker(hole - 4.2, false)
				_spawn_blocker(hole + 4.2, false)
			else:
				_spawn_blocker(0.0, true)

	var contact_grow := (truck.grow - 1.0) * Truck.HALF_LENGTH * 0.5
	for i in range(blockers.size() - 1, -1, -1):
		var car := blockers[i]
		car.speed = truck.base_speed * cfg.blocker_speed_ratio
		car.position.z -= car.speed * delta
		if car.tracks:
			var limit := cfg.road_half_width - 0.8
			var want_x := clampf(truck.position.x, -limit, limit)
			car.position.x = move_toward(car.position.x, want_x, cfg.blocker_track_speed * delta)
		var dx := car.position.x - truck.position.x
		var dz := car.position.z - truck.position.z
		if truck.position.y < 1.2 and absf(dx) < BLOCK_X + contact_grow and absf(dz) < BLOCK_Z + contact_grow:
			var side := signf(dx) if absf(dx) > 0.01 else 1.0
			if truck.is_smashing():
				car.wreck(side, truck.speed)
				Game.add_police_down(car.position, true)
			else:
				car.wreck(side, truck.speed * 0.6)
				Game.add_police_down(car.position, false)
				truck.slow()
			blockers.remove_at(i)
		elif dz > 20.0:
			car.queue_free()
			blockers.remove_at(i)


func _spawn_blocker(x: float, tracks: bool) -> void:
	var car := PoliceCar.new()
	car.mode = PoliceCar.Mode.BLOCK
	car.tracks = tracks
	var limit := Game.cfg.road_half_width - 0.8
	if tracks:
		x = truck.position.x
	car.position = Vector3(clampf(x, -limit, limit), 0, truck.position.z - 95.0)
	car.rotation.y = PI / 2.0  # 橫著擋
	add_child(car)
	blockers.append(car)


func _stop_all(delta: float) -> void:
	for car in chasers:
		car.speed = move_toward(car.speed, 0.0, 30.0 * delta)
		car.position.z -= car.speed * delta
		# 不要衝過頭壓到卡車
		if absf(car.position.x - truck.position.x) < CONTACT_X:
			car.position.z = maxf(car.position.z, truck.position.z + CONTACT_Z)
	for car in blockers:
		car.speed = 0.0
