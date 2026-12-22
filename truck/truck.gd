class_name Truck
extends AnimatableBody3D
## 卡車。自己算位移，不用車輛物理。往 -Z 前進。

const HALF_LENGTH := 2.8
## 模型要轉幾度車頭才朝 -Z
const TRUCK_YAW := 180.0

var speed := 0.0
## 不含加速與掉速的基礎車速，警車的極速以這個為準
var base_speed := 0.0
## 玩家想要卡車去的橫向位置。觸控和鍵盤都只改這個值。
var target_x := 0.0
var lateral_velocity := 0.0
## 按鈕模式用：HUD 的方向鍵把這個設成 -1 / 0 / 1
var touch_axis := 0.0

## 暴走時整台車變大的倍率
var grow := 1.0
var vertical_speed := 0.0

var _shape: BoxShape3D
var _shape_node: CollisionShape3D
var _headlight: SpotLight3D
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


func is_airborne() -> bool:
	return position.y > 0.05 or vertical_speed > 0.0


## 現在撞到障礙和警車會不會直接撞飛
func is_smashing() -> bool:
	return is_boosting() or Game.is_fever()


func half_width() -> float:
	return Game.cfg.truck_half_width * grow


func half_length() -> float:
	return HALF_LENGTH * grow


## 撞人的橫向範圍，加寬保險桿只影響這裡
func hit_half_width() -> float:
	return half_width() + 0.35 * Game.perk("bumper")


func jump() -> void:
	if is_airborne():
		return
	vertical_speed = Game.cfg.jump_boost_speed if is_smashing() else Game.cfg.jump_speed
	Game.jumps += 1
	Game.add_bonus(Game.cfg.jump_points)
	Events.truck_jumped.emit()


func set_headlight(energy: float) -> void:
	_headlight.light_energy = energy
	_headlight.visible = energy > 0.05


func _fall(delta: float) -> void:
	if not is_airborne():
		return
	vertical_speed -= Game.cfg.jump_gravity * delta
	position.y += vertical_speed * delta
	if position.y <= 0.0:
		position.y = 0.0
		vertical_speed = 0.0
		if Game.is_playing():
			Events.truck_landed.emit()
			Events.quake.emit(position, Game.cfg.land_radius + 2.5 * Game.perk("quake"))


func is_boosting() -> bool:
	return _boost_left > 0.0


## 0 = 可以用，1 = 剛用完
func cooldown_ratio() -> float:
	return clampf(_cooldown_left / boost_cooldown(), 0.0, 1.0)


func boost_cooldown() -> float:
	return Game.cfg.boost_cooldown * pow(0.7, Game.perk("turbo"))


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
	_fall(delta)
	var want_grow := cfg.fever_grow if Game.is_fever() else 1.0
	if grow != want_grow:
		grow = move_toward(grow, want_grow, 2.5 * delta)
		_visual.scale = Vector3.ONE * grow
		_shape.size = Vector3(2.2, 2.8, HALF_LENGTH * 2.0) * grow
		_shape_node.position.y = 1.6 * grow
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
			_cooldown_left = boost_cooldown()
			Events.boost_ended.emit()
			if Game.perk("quake") > 0:
				Events.quake.emit(position, 3.0 + 1.5 * Game.perk("quake"))
	elif _cooldown_left > 0.0:
		_cooldown_left -= delta

	base_speed = lerpf(cfg.start_speed, cfg.max_speed, clampf(_elapsed / cfg.time_to_max_speed, 0.0, 1.0))
	speed = base_speed * (cfg.boost_mult if is_boosting() else 1.0)
	if Game.is_fever():
		speed = maxf(speed, base_speed * cfg.fever_speed_mult)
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
	var pitch := 0.05 if is_boosting() else 0.0
	if is_airborne():
		pitch = clampf(vertical_speed * 0.035, -0.3, 0.35)
	_visual.rotation.x = lerpf(_visual.rotation.x, pitch, blend)
	for p in _dust:
		p.emitting = not is_airborne()
	_visual.position.y = sin(_elapsed * 22.0) * 0.015


func _build() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	_shape = shape
	_shape_node = cs
	shape.size = Vector3(2.2, 2.8, HALF_LENGTH * 2.0)
	cs.shape = shape
	cs.position.y = 1.6
	add_child(cs)

	_visual = Node3D.new()
	add_child(_visual)
	_visual.add_child(Models.make(Models.TRUCK, Vector3(2.4, 3.0, 5.0), TRUCK_YAW))

	_headlight = SpotLight3D.new()
	_headlight.position = Vector3(0, 1.4, -2.6)
	_headlight.rotation_degrees.x = -8.0
	_headlight.spot_range = 45.0
	_headlight.spot_angle = 32.0
	_headlight.light_color = Color("fff0c0")
	_visual.add_child(_headlight)
	set_headlight(0.0)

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

