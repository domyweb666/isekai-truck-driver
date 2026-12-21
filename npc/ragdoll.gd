class_name Ragdoll
extends Node3D
## 被撞後的布娃娃。灰盒版用剛體加關節，之後換成骨架模型時改用 PhysicalBoneSimulator3D。
## full = false 時是「假彈飛」：整個人一顆剛體，給超過上限的遠處角色用。

const LAYER := 4          # 第 3 層：布娃娃
const MASK := 1 | 2 | 16  # 地面、卡車、障礙。布娃娃彼此不碰撞

var shirt := Color.WHITE
var skin := Color("f2c9a0")
var hair := Color("3a2a20")
var velocity := Vector3.ZERO
var full := true
var truck: Truck

var _bodies: Array[RigidBody3D] = []
var _visuals: Array[Node3D] = []
var _torso: RigidBody3D
var _age := 0.0
var _sucking := false
var _suck_t := 0.0
var _portal: Portal


func _ready() -> void:
	if full:
		_build_full()
		Game.active_ragdolls += 1
		Game.stat_peak_ragdolls = maxi(Game.stat_peak_ragdolls, Game.active_ragdolls)
	else:
		_build_fake()
	for b in _bodies:
		b.linear_velocity = velocity + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	_torso.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))


func _physics_process(delta: float) -> void:
	_age += delta
	if _sucking:
		_suck_t += delta / Game.cfg.suck_time
		var k := clampf(_suck_t, 0.0, 1.0)
		var target := _portal.global_position if is_instance_valid(_portal) else _torso.global_position
		for i in _bodies.size():
			_bodies[i].global_position = _bodies[i].global_position.lerp(target, k)
			_visuals[i].scale = Vector3.ONE * maxf(0.05, 1.0 - k)
		if _suck_t >= 1.0:
			_finish()
		return

	if truck:
		for b in _bodies:
			Game.note_part(b.global_position, truck.global_position)
	if _age >= Game.cfg.portal_delay:
		_start_suck()


func _start_suck() -> void:
	_sucking = true
	var center := _torso.global_position
	var forward_speed := _torso.linear_velocity.z
	for b in _bodies:
		b.freeze = true
	_portal = Portal.new()
	_portal.position = Vector3(center.x, maxf(center.y - 0.5, 0.4), center.z)
	# 傳送門跟著人往前飄，不會一開就被卡車甩到鏡頭後面
	_portal.drift = Vector3(0, 0, forward_speed * 0.9)
	get_parent().add_child(_portal)


func _finish() -> void:
	if full:
		Game.active_ragdolls -= 1
	Events.isekai_done.emit(_torso.global_position)
	queue_free()


func _part(shape: Shape3D, visual: Node3D, pos: Vector3, mass: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.position = pos
	b.mass = mass
	b.collision_layer = LAYER
	b.collision_mask = MASK
	b.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.4
	pm.friction = 0.8
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.add_child(visual)
	add_child(b)
	_bodies.append(b)
	_visuals.append(visual)
	return b


func _pin(a: RigidBody3D, b: RigidBody3D, anchor: Vector3) -> void:
	var j := PinJoint3D.new()
	j.position = anchor
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)


func _capsule_shape(radius: float, height: float) -> CapsuleShape3D:
	var s := CapsuleShape3D.new()
	s.radius = radius
	s.height = height
	return s


func _build_full() -> void:
	var torso_shape := BoxShape3D.new()
	torso_shape.size = Vector3(0.6, 0.7, 0.42)
	_torso = _part(torso_shape, Greybox.capsule(0.3, 0.95, shirt), Vector3(0, 0.95, 0), 6.0)

	var head_shape := SphereShape3D.new()
	head_shape.radius = 0.38
	var head := _part(head_shape, Greybox.head(0.38, skin, hair), Vector3(0, 1.66, 0), 2.0)
	_pin(_torso, head, Vector3(0, 1.3, 0))

	for sx: float in [-1.0, 1.0]:
		var arm := _part(_capsule_shape(0.09, 0.55), Greybox.capsule(0.09, 0.55, skin), Vector3(sx * 0.4, 0.98, 0), 0.8)
		_pin(_torso, arm, Vector3(sx * 0.36, 1.24, 0))
		var leg := _part(_capsule_shape(0.11, 0.62), Greybox.capsule(0.11, 0.62, Color("34384a")), Vector3(sx * 0.15, 0.31, 0), 1.5)
		_pin(_torso, leg, Vector3(sx * 0.15, 0.6, 0))


func _build_fake() -> void:
	var v := Node3D.new()
	v.add_child(Greybox.capsule(0.3, 0.95, shirt))
	var h := Greybox.head(0.38, skin, hair)
	h.position = Vector3(0, 0.72, 0)
	v.add_child(h)
	for sx: float in [-1.0, 1.0]:
		v.add_child(Greybox.capsule(0.11, 0.6, Color("34384a"), Vector3(sx * 0.15, -0.6, 0)))
	_torso = _part(_capsule_shape(0.4, 1.7), v, Vector3(0, 0.95, 0), 10.0)
