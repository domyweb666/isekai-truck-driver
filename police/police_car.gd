class_name PoliceCar
extends Node3D
## 一台警車。位置由 PoliceManager 算，這裡只管外觀、警燈、被撞飛的動畫。

enum Mode { CHASE, BLOCK, WRECK }

const HALF_LENGTH := 2.3
const HALF_WIDTH := 1.0
## 模型要轉幾度車頭才朝 -Z
const MODEL_YAW := 90.0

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
	add_child(Models.make(Models.POLICE_CAR, Vector3(2.1, 2.0, 4.4), MODEL_YAW))
	# 模型上的警燈不會亮，疊兩塊會發光的方塊輪流閃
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
