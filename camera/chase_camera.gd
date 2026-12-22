class_name ChaseCamera
extends Camera3D
## 追尾鏡頭。橫向只跟一部分，撞擊時震一下，加速時拉廣角。

var truck: Truck
var _shake := 0.0
var _pull := 0.0


func _ready() -> void:
	fov = Game.cfg.cam_fov
	far = 320.0
	current = true
	Events.npc_hit.connect(func(_p: Vector3, _pts: int, _b: bool) -> void: _shake = Game.cfg.shake_time)
	Events.truck_landed.connect(func() -> void: _shake = Game.cfg.shake_time * 2.5)
	Events.fever_started.connect(func() -> void: _shake = Game.cfg.shake_time * 2.5)
	Events.strike.connect(func(_p: Vector3, _pts: int) -> void: _shake = Game.cfg.shake_time * 2.0)
	_snap()


func _snap() -> void:
	if truck:
		position = _wanted()
		_aim()


func _wanted() -> Vector3:
	var cfg := Game.cfg
	return Vector3(truck.position.x * cfg.cam_follow_x, cfg.cam_height + _pull * 2.0 + truck.position.y * 0.6, truck.position.z + cfg.cam_back + _pull * 2.5)


func _aim() -> void:
	var cfg := Game.cfg
	var look_x := lerpf(position.x, truck.position.x, 0.5)
	look_at(Vector3(look_x, 1.0 + truck.position.y * 0.6, truck.position.z - cfg.cam_look_ahead), Vector3.UP)


func _physics_process(delta: float) -> void:
	if truck == null:
		return
	var cfg := Game.cfg
	# 暴走時車變大，鏡頭往後拉
	_pull = move_toward(_pull, 1.0 if Game.is_fever() else 0.0, 3.0 * delta)
	var want := _wanted()
	position.x = lerpf(position.x, want.x, clampf(6.0 * delta, 0.0, 1.0))
	position.y = want.y
	position.z = want.z
	_aim()

	var target_fov := cfg.cam_fov_boost if truck.is_smashing() else cfg.cam_fov
	fov = lerpf(fov, target_fov, clampf(5.0 * delta, 0.0, 1.0))

	if _shake > 0.0:
		_shake -= delta
		var a := cfg.shake_amp * minf(maxf(_shake, 0.0) / cfg.shake_time, 2.0)
		h_offset = randf_range(-a, a)
		v_offset = randf_range(-a, a)
	else:
		h_offset = 0.0
		v_offset = 0.0
