class_name Ragdoll
extends Node3D
## 被撞後的布娃娃。灰盒版用剛體加關節，之後換成骨架模型時改用 PhysicalBoneSimulator3D。
## full = false 時是「假彈飛」：整個人一顆剛體，給超過上限的遠處角色用。
##
## 會被物件池重複使用，流程是：
##   reset_pose()（還沒進場景樹時把各部位擺回站姿）→ add_child → launch()

const LAYER := 4          # 第 3 層：布娃娃
const MASK := 1 | 2 | 16  # 地面、卡車、障礙。布娃娃彼此不碰撞

var shirt := Color.WHITE
var skin := Color("f2c9a0")
var hair := Color("3a2a20")
## 跟被撞的路人一致的髮型與配件
var hair_style := 0
var helmet := false
var band := false
var tie := false
var velocity := Vector3.ZERO
var full := true
## 訂單角色：傳送門是金色的
var gold := false
var truck: Truck
var pool: Pool

## 這一球的共用計數 {"count": 撞倒幾個, "boosted": 加速中撞的}。被撞倒的人沿用同一份
var chain := {}

var _bodies: Array[RigidBody3D] = []
var _visuals: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _shirt_meshes: Array[MeshInstance3D] = []
var _skin_meshes: Array[MeshInstance3D] = []
var _hair_meshes: Array[MeshInstance3D] = []
var _torso: RigidBody3D
var _head_node: Node3D
var _tie: MeshInstance3D
var _age := 0.0
var _sucking := false
var _suck_t := 0.0
var _done := true
var _portal: Portal


func _ready() -> void:
	if full:
		_build_full()
	else:
		_build_fake()
	for b in _bodies:
		_rest.append(b.transform)


## 還在飛、還能撞倒別人
func is_flying() -> bool:
	return not _done and not _sucking


func center() -> Vector3:
	return _torso.global_position


func flight_velocity() -> Vector3:
	return _torso.linear_velocity


func pool_key() -> String:
	return "rag_full" if full else "rag_fake"


## 進場景樹之前呼叫。新建的節點還沒有部位，這裡不會做任何事。
func reset_pose() -> void:
	for i in _bodies.size():
		_bodies[i].freeze = false
		_bodies[i].transform = _rest[i]
		_visuals[i].scale = Vector3.ONE


## 進場景樹之後呼叫：上色、給初速、開始計時。
func launch() -> void:
	_age = 0.0
	_sucking = false
	_suck_t = 0.0
	_done = false
	_portal = null
	for m in _shirt_meshes:
		m.material_override = Greybox.mat(shirt)
	for m in _skin_meshes:
		m.material_override = Greybox.mat(skin)
	for m in _hair_meshes:
		m.material_override = Greybox.mat(hair)
	Greybox.style_head(_head_node, hair_style, helmet, band)
	_tie.visible = tie
	for b in _bodies:
		b.linear_velocity = velocity + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		b.angular_velocity = Vector3.ZERO
	_torso.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	if full:
		Game.active_ragdolls += 1
		Game.stat_peak_ragdolls = maxi(Game.stat_peak_ragdolls, Game.active_ragdolls)


func _physics_process(delta: float) -> void:
	if _done:
		return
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
	if gold:
		_portal.ring_color = Color("ffd21f")
	_portal.position = Vector3(center.x, maxf(center.y - 0.5, 0.4), center.z)
	# 傳送門跟著人往前飄，不會一開就被卡車甩到鏡頭後面
	_portal.drift = Vector3(0, 0, forward_speed * 0.9)
	get_parent().add_child(_portal)


func _finish() -> void:
	_done = true
	if full:
		Game.active_ragdolls -= 1
	Events.isekai_done.emit(_torso.global_position)
	if pool:
		pool.give(pool_key(), self)
	else:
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


func _head() -> Node3D:
	var h := Greybox.head(0.38, skin, hair)
	_skin_meshes.append(h.get_child(0))
	for m: MeshInstance3D in h.get_meta("hair_meshes"):
		_hair_meshes.append(m)
	_head_node = h
	return h


func _add_tie(torso_mesh: Node3D) -> void:
	_tie = Greybox.box(Vector3(0.09, 0.4, 0.04), Color("c0392b"), Vector3(0, 0.07, -0.3))
	torso_mesh.add_child(_tie)


func _build_full() -> void:
	var torso_shape := BoxShape3D.new()
	torso_shape.size = Vector3(0.6, 0.7, 0.42)
	var torso_mesh := Greybox.capsule(0.3, 0.95, shirt)
	_shirt_meshes.append(torso_mesh)
	_add_tie(torso_mesh)
	_torso = _part(torso_shape, torso_mesh, Vector3(0, 0.95, 0), 6.0)

	var head_shape := SphereShape3D.new()
	head_shape.radius = 0.38
	var head := _part(head_shape, _head(), Vector3(0, 1.66, 0), 2.0)
	_pin(_torso, head, Vector3(0, 1.3, 0))

	for sx: float in [-1.0, 1.0]:
		var arm_mesh := Greybox.capsule(0.09, 0.55, skin)
		_skin_meshes.append(arm_mesh)
		var arm := _part(_capsule_shape(0.09, 0.55), arm_mesh, Vector3(sx * 0.4, 0.98, 0), 0.8)
		_pin(_torso, arm, Vector3(sx * 0.36, 1.24, 0))
		var leg_mesh := Greybox.capsule(0.11, 0.62, Color("34384a"))
		leg_mesh.add_child(Greybox.box(Vector3(0.2, 0.12, 0.32), Color("f5f5f5"), Vector3(0, -0.26, -0.05)))
		var leg := _part(_capsule_shape(0.11, 0.62), leg_mesh, Vector3(sx * 0.15, 0.31, 0), 1.5)
		_pin(_torso, leg, Vector3(sx * 0.15, 0.6, 0))


func _build_fake() -> void:
	var v := Node3D.new()
	var body := Greybox.capsule(0.3, 0.95, shirt)
	_shirt_meshes.append(body)
	_add_tie(body)
	v.add_child(body)
	var h := _head()
	h.position = Vector3(0, 0.72, 0)
	v.add_child(h)
	for sx: float in [-1.0, 1.0]:
		v.add_child(Greybox.capsule(0.11, 0.6, Color("34384a"), Vector3(sx * 0.15, -0.6, 0)))
	_torso = _part(_capsule_shape(0.4, 1.7), v, Vector3(0, 0.95, 0), 10.0)
