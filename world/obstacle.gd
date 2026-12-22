class_name Obstacle
extends Node3D
## 路上的障礙。三種外觀建一次，上場前用 prepare() 切換。
## 不是物理物件，碰撞由 ObstacleManager 用方塊範圍自己算。

enum Kind { PARKED_CAR, BARRIER, GARBAGE_TRUCK, RAMP }

const CAR_COLORS := ["d9534f", "4f8fd9", "e8c84a", "6abf69", "9a7bd1", "e7e7e7"]

var kind: Kind = Kind.PARKED_CAR
var half_w := 1.0
var half_l := 2.2
## 往前開的速度（只有垃圾車會動）
var speed := 0.0
var knocked := false

## 跳台：卡車已經從這裡跳過了
var used := false

const RAMP_HEIGHT := 1.3

var _looks: Array[Node3D] = []
var _car_body: MeshInstance3D
var _vel := Vector3.ZERO
var _spin := Vector3.ZERO


func _ready() -> void:
	# 路邊停的車
	var car := Node3D.new()
	_car_body = Greybox.box(Vector3(1.9, 0.7, 4.3), Color("d9534f"), Vector3(0, 0.65, 0))
	car.add_child(_car_body)
	car.add_child(Greybox.box(Vector3(1.7, 0.6, 2.2), Color("9fd8f5"), Vector3(0, 1.3, 0.1)))
	_wheels(car, 0.9, 1.4, 0.36)

	# 施工路障：紅白相間的橫桿
	var barrier := Node3D.new()
	for i in 5:
		var c := Color("ff5a2e") if i % 2 == 0 else Color("f5f5f5")
		barrier.add_child(Greybox.box(Vector3(0.56, 0.35, 0.18), c, Vector3(-1.12 + i * 0.56, 0.95, 0)))
	for sx: float in [-1.0, 1.0]:
		barrier.add_child(Greybox.box(Vector3(0.14, 1.1, 0.5), Color("44464d"), Vector3(sx * 1.25, 0.55, 0)))
		barrier.add_child(Greybox.sphere(0.14, Color("ffb020"), Vector3(sx * 1.25, 1.22, 0)))

	# 垃圾車
	var gt := Node3D.new()
	gt.add_child(Greybox.box(Vector3(2.3, 2.3, 4.2), Color("3f9d6b"), Vector3(0, 1.75, 0.8)))
	gt.add_child(Greybox.box(Vector3(2.2, 1.7, 1.6), Color("f0f0e8"), Vector3(0, 1.45, -2.1)))
	gt.add_child(Greybox.box(Vector3(2.2, 0.35, 5.8), Color("2c2e33"), Vector3(0, 0.5, 0)))
	_wheels(gt, 1.05, 2.0, 0.45)

	# 跳台：往前升高的斜坡，上面有箭頭
	var ramp := Node3D.new()
	var prism := PrismMesh.new()
	prism.left_to_right = 1.0
	prism.size = Vector3(5.0, RAMP_HEIGHT, 3.2)
	var wedge := Greybox.mesh(prism, Color("ff8a1f"), Vector3(0, RAMP_HEIGHT * 0.5, 0))
	wedge.rotation.y = PI / 2.0
	ramp.add_child(wedge)
	var deck := Node3D.new()
	deck.position.y = RAMP_HEIGHT * 0.5 + 0.04
	deck.rotation.x = atan2(RAMP_HEIGHT, 5.0)
	for i in 3:
		for sx: float in [-1.0, 1.0]:
			var bar := Greybox.box(Vector3(1.3, 0.04, 0.38), Color("fff7d6"), Vector3(sx * 0.42, 0, 1.4 - i * 1.4))
			bar.rotation.y = -sx * 0.7
			deck.add_child(bar)
	ramp.add_child(deck)

	_looks = [car, barrier, gt, ramp]
	for l in _looks:
		add_child(l)


func _wheels(parent: Node3D, x: float, z: float, r: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var w := Greybox.cylinder(r, 0.3, Color("1a1a1a"), Vector3(sx * x, r, sz * z))
			w.rotation.z = PI / 2.0
			parent.add_child(w)


## 每次上場前呼叫（要在 add_child 之後）。
func prepare() -> void:
	knocked = false
	used = false
	rotation = Vector3.ZERO
	_vel = Vector3.ZERO
	for i in _looks.size():
		_looks[i].visible = i == kind
	match kind:
		Kind.PARKED_CAR:
			half_w = 0.95
			half_l = 2.15
			speed = 0.0
			_car_body.material_override = Greybox.mat(Color(CAR_COLORS[randi() % CAR_COLORS.size()]))
		Kind.BARRIER:
			half_w = 1.35
			half_l = 0.3
			speed = 0.0
		Kind.GARBAGE_TRUCK:
			half_w = 1.15
			half_l = 2.9
			speed = Game.cfg.garbage_truck_speed
		Kind.RAMP:
			half_w = 1.6
			half_l = 2.5
			speed = 0.0


## 跳台在這個位置的高度，不在上面就是 0。
func ramp_height(pos: Vector3) -> float:
	if kind != Kind.RAMP or absf(pos.x - position.x) > half_w + 0.6 or absf(pos.z - position.z) > half_l:
		return 0.0
	return RAMP_HEIGHT * (position.z + half_l - pos.z) / (half_l * 2.0)


## 被撞飛。回傳 true 表示已經掉到地面以下，可以回收了。
func tick(delta: float) -> bool:
	if not knocked:
		position.z -= speed * delta
		return false
	_vel.y -= 28.0 * delta
	position += _vel * delta
	rotation += _spin * delta
	return position.y < -3.0


func knock(side: float, forward_speed: float, hard: bool) -> void:
	knocked = true
	var power := 1.4 if hard else 1.0
	_vel = Vector3(side * randf_range(5.0, 8.0) * power, randf_range(7.0, 10.0) * power, -forward_speed * 0.9)
	_spin = Vector3(randf_range(-4, 4), randf_range(-5, 5), side * -6.0)
