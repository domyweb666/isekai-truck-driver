class_name ChaseCamera
extends Camera3D
## 追尾鏡頭。橫向只跟一部分，撞擊時震一下，加速時拉廣角。

var truck: Truck
var _shake := 0.0


func _ready() -> void:
	fov = Game.cfg.cam_fov
	far = 320.0
	current = true
	Events.npc_hit.connect(func(_p: Vector3, _pts: int, _b: bool) -> void: _shake = Game.cfg.shake_time)
	_snap()


func _snap() -> void:
	if truck:
		position = _wanted()
		_aim()


func _wanted() -> Vector3:
	var cfg := Game.cfg
	return Vector3(truck.position.x * cfg.cam_follow_x, cfg.cam_height, truck.position.z + cfg.cam_back)


func _aim() -> void:
	var cfg := Game.cfg
	var look_x := lerpf(position.x, truck.position.x, 0.5)
	look_at(Vector3(look_x, 1.0, truck.position.z - cfg.cam_look_ahead), Vector3.UP)


func _physics_process(delta: float) -> void:
	if truck == null:
		return
	var cfg := Game.cfg
	var want := _wanted()
	position.x = lerpf(position.x, want.x, clampf(6.0 * delta, 0.0, 1.0))
	position.y = want.y
	position.z = want.z
	_aim()

	var target_fov := cfg.cam_fov_boost if truck.is_boosting() else cfg.cam_fov
	fov = lerpf(fov, target_fov, clampf(5.0 * delta, 0.0, 1.0))

	if _shake > 0.0:
		_shake -= delta
		var a := cfg.shake_amp * maxf(_shake, 0.0) / cfg.shake_time
		h_offset = randf_range(-a, a)
		v_offset = randf_range(-a, a)
	else:
		h_offset = 0.0
		v_offset = 0.0
