class_name Truck
extends AnimatableBody3D
## 卡車。自己算位移，不用車輛物理。往 -Z 前進。

const HALF_LENGTH := 2.8

var speed := 0.0
## 不含加速與掉速的基礎車速，警車的極速以這個為準
var base_speed := 0.0
## 玩家想要卡車去的橫向位置。觸控和鍵盤都只改這個值。
var target_x := 0.0
var lateral_velocity := 0.0
## 按鈕模式用：HUD 的方向鍵把這個設成 -1 / 0 / 1
var touch_axis := 0.0

var _elapsed := 0.0
var _boost_left := 0.0
var _cooldown_left := 0.0
var _slow_left := 0.0
var _visual: Node3D
var _dust: Array[CPUParticles3D] = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	sync_to_physics = false
	_build()


func is_boosting() -> bool:
	return _boost_left > 0.0


## 0 = 可以用，1 = 剛用完
func cooldown_ratio() -> float:
	return clampf(_cooldown_left / Game.cfg.boost_cooldown, 0.0, 1.0)


func cooldown_left() -> float:
	return _cooldown_left


## 撞到攔路的東西，掉速一小段時間
func slow() -> void:
	_slow_left = Game.cfg.slow_time
	Events.truck_slowed.emit()


func try_boost() -> bool:
	if not Game.is_playing():
		return false
	if _boost_left > 0.0 or _cooldown_left > 0.0:
		return false
	_boost_left = Game.cfg.boost_duration
	Events.boost_started.emit()
	return true


func _physics_process(delta: float) -> void:
	var cfg := Game.cfg
	if not Game.is_playing():
		# 被攔下：煞車停住，停下來之後輪胎不再冒煙
		speed = move_toward(speed, 0.0, 45.0 * delta)
		if speed < 2.0:
			for p in _dust:
				p.emitting = false
		position.z -= speed * delta
		return
	_elapsed += delta

	if _boost_left > 0.0:
		_boost_left -= delta
		if _boost_left <= 0.0:
			_cooldown_left = cfg.boost_cooldown
			Events.boost_ended.emit()
	elif _cooldown_left > 0.0:
		_cooldown_left -= delta

	base_speed = lerpf(cfg.start_speed, cfg.max_speed, clampf(_elapsed / cfg.time_to_max_speed, 0.0, 1.0))
	speed = base_speed * (cfg.boost_mult if is_boosting() else 1.0)
	if _slow_left > 0.0:
		_slow_left -= delta
		speed *= lerpf(1.0, cfg.slow_factor, clampf(_slow_left / cfg.slow_time, 0.0, 1.0))

	# 鍵盤（電腦測試用）
	var axis := Input.get_axis("ui_left", "ui_right") + touch_axis
	if Input.is_physical_key_pressed(KEY_A):
		axis -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		axis += 1.0
	target_x += clampf(axis, -1.0, 1.0) * cfg.lateral_max_speed * delta

	var limit := cfg.road_half_width - cfg.truck_half_width
	target_x = clampf(target_x, -limit, limit)

	var want := (target_x - position.x) / maxf(cfg.lateral_smoothing, 0.001)
	lateral_velocity = clampf(want, -cfg.lateral_max_speed, cfg.lateral_max_speed)
	position.x += lateral_velocity * delta
	position.z -= speed * delta

	# 假的車身動態：轉向時車頭偏、車身側傾，加速時車頭抬
	var k := lateral_velocity / cfg.lateral_max_speed
	var blend := clampf(10.0 * delta, 0.0, 1.0)
	_visual.rotation.y = lerpf(_visual.rotation.y, -k * 0.2, blend)
	_visual.rotation.z = lerpf(_visual.rotation.z, -k * 0.1, blend)
	_visual.rotation.x = lerpf(_visual.rotation.x, 0.05 if is_boosting() else 0.0, blend)
	_visual.position.y = sin(_elapsed * 22.0) * 0.015


func _build() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 2.8, HALF_LENGTH * 2.0)
	cs.shape = shape
	cs.position.y = 1.6
	add_child(cs)

	_visual = Node3D.new()
	add_child(_visual)
	var white := Color("f4f4f0")
	var yellow := Color("f2c230")
	var dark := Color("2b2b30")
	# 貨廂
	_visual.add_child(Greybox.box(Vector3(2.2, 2.3, 4.0), white, Vector3(0, 1.85, 0.8)))
	# 底盤
	_visual.add_child(Greybox.box(Vector3(2.1, 0.35, 5.4), yellow, Vector3(0, 0.55, 0)))
	# 車頭
	_visual.add_child(Greybox.box(Vector3(2.1, 1.6, 1.5), white, Vector3(0, 1.5, -2.0)))
	_visual.add_child(Greybox.box(Vector3(1.9, 0.7, 0.05), Color("7fc8f0"), Vector3(0, 1.85, -2.76)))
	# 車尾熊頭標誌的位置先放一塊色塊
	_visual.add_child(Greybox.box(Vector3(0.6, 0.6, 0.04), Color("c98a4b"), Vector3(0, 1.9, 2.81)))
	# 尾燈
	for sx: float in [-1.0, 1.0]:
		_visual.add_child(Greybox.mesh(_box_mesh(Vector3(0.35, 0.2, 0.05)), Color("ff3b30"), Vector3(sx * 0.8, 0.62, 2.71), true))
	# 輪子
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.9, 1.7]:
			var w := Greybox.cylinder(0.45, 0.35, dark, Vector3(sx * 1.05, 0.45, z))
			w.rotation.z = PI / 2.0
			_visual.add_child(w)

	# 輪胎煙塵
	for sx: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.position = Vector3(sx * 1.0, 0.2, 2.8)
		p.amount = 14
		p.lifetime = 0.7
		p.local_coords = false
		p.direction = Vector3(0, 1, 0.3)
		p.spread = 35.0
		p.gravity = Vector3(0, 1.0, 0)
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.5
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.3
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = Greybox.mat(Color(0.93, 0.93, 0.9, 1.0), true)
		p.mesh = sm
		add_child(p)
		_dust.append(p)


func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m
