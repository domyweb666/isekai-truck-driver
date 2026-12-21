class_name PoliceCar
extends Node3D
## 一台警車。位置由 PoliceManager 算，這裡只管外觀、警燈、被撞飛的動畫。

enum Mode { CHASE, BLOCK, WRECK }

const HALF_LENGTH := 2.3
const HALF_WIDTH := 1.0

var mode: Mode = Mode.CHASE
var speed := 0.0
## 攔路警車用：會不會橫移去擋卡車
var tracks := true
## 追逐警車目前打算走卡車的哪一側（-1 左、1 右、0 還沒決定）
var side := 0.0

var _red: MeshInstance3D
var _blue: MeshInstance3D
var _t := randf()
var _wreck_vel := Vector3.ZERO
var _wreck_spin := Vector3.ZERO


func _ready() -> void:
	var white := Color("f5f5f5")
	var black := Color("23252b")
	add_child(Greybox.box(Vector3(2.0, 0.75, 4.6), white, Vector3(0, 0.7, 0)))
	add_child(Greybox.box(Vector3(2.02, 0.4, 1.9), black, Vector3(0, 0.62, 0)))
	add_child(Greybox.box(Vector3(1.8, 0.65, 2.3), black, Vector3(0, 1.35, 0.2)))
	add_child(Greybox.box(Vector3(1.82, 0.4, 2.0), Color("9fd8f5"), Vector3(0, 1.38, 0.2)))
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.5, 1.5]:
			var w := Greybox.cylinder(0.38, 0.3, Color("1a1a1a"), Vector3(sx * 0.95, 0.38, z))
			w.rotation.z = PI / 2.0
			add_child(w)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.25, 0.4)
	_red = Greybox.mesh(bm, Color("ff2d2d"), Vector3(-0.4, 1.82, 0.2), true)
	_blue = Greybox.mesh(bm, Color("2d6bff"), Vector3(0.4, 1.82, 0.2), true)
	add_child(_red)
	add_child(_blue)


func _process(delta: float) -> void:
	_t += delta
	var on := fmod(_t * 4.0, 1.0) < 0.5
	_red.visible = on
	_blue.visible = not on


func _physics_process(delta: float) -> void:
	if mode != Mode.WRECK:
		return
	_wreck_vel.y -= 28.0 * delta
	position += _wreck_vel * delta
	rotation += _wreck_spin * delta
	if position.y < -3.0:
		queue_free()


## 被撞飛：往旁邊翻出去
func wreck(side: float, forward_speed: float) -> void:
	mode = Mode.WRECK
	_wreck_vel = Vector3(side * randf_range(6.0, 9.0), randf_range(9.0, 12.0), -forward_speed * 0.85)
	_wreck_spin = Vector3(randf_range(-4, 4), randf_range(-5, 5), side * -7.0)
