class_name Npc
extends Node3D
## 路人。平常走路，卡車逼近時先驚嚇、再往旁邊撲。
## 會被物件池重複使用：外觀只建一次，每次上場前呼叫 prepare()。

enum State { WALK, ALERT, DODGE }
enum Kind { RESIDENT, OFFICE, JOGGER, COURIER, TARGET }

const SKINS := ["f2c9a0", "e0ac7e", "c98d62", "f7d7b8"]
const HAIRS := ["3a2a20", "1f1f24", "8a5a2b", "d9b25a", "b5452f"]

var kind: Kind = Kind.RESIDENT
var shirt := Color.WHITE
var skin := Color.WHITE
var hair := Color.BLACK
## 0 短髮、1 包子頭、2 馬尾。每個節點建立時抽一次
var hair_style := 0
## 這次上場實際顯示的髮型（訂單角色戴帽子，一律短髮）
var shown_style := 0
var points := 100
## 訂單角色用：是哪一種（對應 Game.ORDERS）
var order_id := 0
var move_dir := Vector3.ZERO
var move_speed := 1.5
var crossing := false
var state: State = State.WALK
## 卡車是否已經開過這個人（用來判定擦身）
var passed := false
## 排隊或跳舞的人：0 不是、1 排隊、2 跳舞
var group := 0

var _timer := 0.0
var _dodge_dir := 1.0
var _visual: Node3D
var _body: MeshInstance3D
var _head: Node3D
var _tie: MeshInstance3D
var _case: MeshInstance3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _scooter: Node3D
var _bang: Label3D
var _marker: Label3D
var _props: Array[Node3D] = []
var _t := randf() * 10.0


func _ready() -> void:
	skin = Color(SKINS[randi() % SKINS.size()])
	hair = Color(HAIRS[randi() % HAIRS.size()])
	hair_style = randi() % 3
	_visual = Node3D.new()
	add_child(_visual)
	_body = Greybox.capsule(0.3, 0.95, shirt, Vector3(0, 0.9, 0))
	_visual.add_child(_body)
	# 上班族的領帶
	_tie = Greybox.box(Vector3(0.09, 0.4, 0.04), Color("c0392b"), Vector3(0, 1.02, -0.3))
	_visual.add_child(_tie)
	# 手腳各掛在一個轉軸上，走路時前後擺
	for sx: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(sx * 0.15, 0.6, 0)
		leg.add_child(Greybox.capsule(0.11, 0.6, Color("34384a"), Vector3(0, -0.3, 0)))
		leg.add_child(Greybox.box(Vector3(0.2, 0.12, 0.32), Color("f5f5f5"), Vector3(0, -0.55, -0.05)))
		_visual.add_child(leg)
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.38, 1.24, 0)
		arm.add_child(Greybox.capsule(0.09, 0.55, skin, Vector3(0, -0.24, 0)))
		_visual.add_child(arm)
		_arms.append(arm)
	# 上班族的公事包，拿在右手
	_case = Greybox.box(Vector3(0.12, 0.32, 0.42), Color("6b4a2e"), Vector3(0.06, -0.62, 0))
	_arms[1].add_child(_case)
	_head = Greybox.head(0.38, skin, hair)
	_head.position = Vector3(0, 1.62, 0)
	_visual.add_child(_head)

	# 外送員的機車與保溫箱
	_scooter = Node3D.new()
	_scooter.add_child(Greybox.box(Vector3(0.35, 0.35, 1.5), Color("e8483a"), Vector3(0, 0.4, 0)))
	_scooter.add_child(Greybox.box(Vector3(0.55, 0.5, 0.5), Color("2fae66"), Vector3(0, 0.95, 0.6)))
	for z: float in [-0.6, 0.6]:
		var w := Greybox.cylinder(0.24, 0.12, Color("1a1a1a"), Vector3(0, 0.24, z))
		w.rotation.z = PI / 2.0
		_scooter.add_child(w)
	_visual.add_child(_scooter)

	# 訂單角色的配件：魔法帽、披風、皇冠
	var hat := Node3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.42
	cone.height = 0.8
	hat.add_child(Greybox.mesh(cone, Color("6a3fb8"), Vector3(0, 2.3, 0)))
	hat.add_child(Greybox.cylinder(0.6, 0.06, Color("6a3fb8"), Vector3(0, 1.93, 0)))
	var cape := Node3D.new()
	cape.add_child(Greybox.box(Vector3(0.7, 0.95, 0.08), Color("d83a3a"), Vector3(0, 0.95, 0.34)))
	cape.add_child(Greybox.box(Vector3(0.1, 0.9, 0.1), Color("d9dde5"), Vector3(0.45, 1.1, -0.1)))
	var crown := Node3D.new()
	crown.add_child(Greybox.cylinder(0.26, 0.22, Color("ffd21f"), Vector3(0, 2.08, 0)))
	crown.add_child(Greybox.box(Vector3(0.75, 0.5, 0.6), Color("ff9fd0"), Vector3(0, 0.45, 0)))
	_props = [hat, cape, crown]
	for p in _props:
		_visual.add_child(p)

	_marker = Label3D.new()
	_marker.text = "▼"
	_marker.font_size = 300
	_marker.outline_size = 40
	_marker.modulate = Color("ffd21f")
	_marker.outline_modulate = Color("202020")
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.position = Vector3(0, 3.6, 0)
	add_child(_marker)

	_bang = Label3D.new()
	_bang.text = "!!"
	_bang.font_size = 160
	_bang.outline_size = 30
	_bang.modulate = Color("ffd21f")
	_bang.outline_modulate = Color("202020")
	_bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bang.no_depth_test = true
	_bang.position = Vector3(0.35, 2.4, 0)
	add_child(_bang)


## 每次上場前呼叫（要在 add_child 之後）。把上一輪留下的狀態清乾淨。
func prepare() -> void:
	state = State.WALK
	passed = false
	_timer = 0.0
	_bang.visible = false
	_visual.scale = Vector3.ONE
	_visual.rotation = Vector3.ZERO
	_marker.position.y = 3.6
	_visual.position = Vector3.ZERO
	_body.material_override = Greybox.mat(shirt)
	_scooter.visible = kind == Kind.COURIER
	shown_style = 0 if kind == Kind.TARGET else hair_style
	Greybox.style_head(_head, shown_style, kind == Kind.COURIER, kind == Kind.JOGGER)
	_tie.visible = kind == Kind.OFFICE
	_case.visible = kind == Kind.OFFICE
	_marker.visible = kind == Kind.TARGET
	for i in _props.size():
		_props[i].visible = kind == Kind.TARGET and i == order_id
	_face(move_dir)


func on_road() -> bool:
	return absf(position.x) < Game.cfg.road_half_width + 0.3


func tick(delta: float, truck: Truck) -> void:
	var cfg := Game.cfg
	_t += delta
	var ahead := truck.position.z - Truck.HALF_LENGTH - position.z  # 正值 = 在車頭前方
	var dx := position.x - truck.position.x
	var moving := false
	var is_target := kind == Kind.TARGET
	var alert_dist := cfg.order_alert_distance if is_target else cfg.alert_distance
	var react := cfg.order_reaction if is_target else cfg.reaction_time * (1.6 if kind == Kind.OFFICE or group > 0 else 1.0)
	var dodge := cfg.order_dodge_speed if is_target else cfg.dodge_speed
	if is_target:
		_marker.position.y = 3.6 + sin(_t * 6.0) * 0.2

	# 磁鐵傳送門：把前方的人往車頭前面吸
	var magnet := Game.perk("magnet")
	if magnet > 0 and ahead > -1.0 and ahead < 16.0 and absf(dx) < 2.5 + magnet * 1.2 and not truck.is_airborne():
		position.x = move_toward(position.x, truck.position.x, (2.0 + 2.5 * magnet) * delta)

	match state:
		State.WALK:
			if move_speed > 0.0 and move_dir != Vector3.ZERO:
				position += move_dir * move_speed * delta
				moving = true
			if crossing and absf(position.x) > cfg.road_half_width + 1.5 and signf(position.x) == signf(move_dir.x):
				crossing = false
				move_dir = Vector3(0, 0, -1.0 if randf() < 0.5 else 1.0)
				_face(move_dir)
			if ahead > 0.0 and ahead < alert_dist and absf(dx) < cfg.alert_lane_width and on_road():
				state = State.ALERT
				_timer = react
				_bang.visible = true
		State.ALERT:
			_timer -= delta
			_visual.scale.y = 1.0 + sin(_t * 60.0) * 0.04
			if _timer <= 0.0:
				state = State.DODGE
				_visual.scale.y = 1.0
				_dodge_dir = signf(dx) if absf(dx) > 0.05 else (1.0 if randf() < 0.5 else -1.0)
				_face(Vector3(_dodge_dir, 0, 0))
		State.DODGE:
			position.x += _dodge_dir * dodge * delta
			moving = true
			if absf(position.x) > cfg.road_half_width + 1.5:
				state = State.WALK
				move_speed = 0.0
				_bang.visible = false

	var on_foot := kind != Kind.COURIER
	_visual.position.y = absf(sin(_t * 11.0)) * 0.09 if moving and on_foot else 0.0
	_visual.rotation.x = -0.35 if state == State.DODGE and on_foot else 0.0

	# 手腳：走路前後擺，騎車時手往前握把手，驚嚇和撲開時手舉高
	var swing := sin(_t * 11.0) * 0.6 if moving and on_foot else 0.0
	var arm_pose := 0.0
	if not on_foot:
		arm_pose = 1.1
	elif state != State.WALK:
		arm_pose = 2.7
	if group == 2 and state == State.WALK:
		# 廣場舞：大家同一個節拍，手輪流舉、左右搖
		var beat := Game.run_time * 7.0
		_visual.position.y = absf(sin(beat)) * 0.18
		_visual.rotation.z = sin(beat) * 0.15
		_arms[0].rotation.x = 1.5 + sin(beat) * 1.3
		_arms[1].rotation.x = 1.5 - sin(beat) * 1.3
		return
	_visual.rotation.z = 0.0
	for i in 2:
		var s := swing if i == 0 else -swing
		_legs[i].rotation.x = s
		_arms[i].rotation.x = arm_pose if arm_pose != 0.0 else -s


func _face(dir: Vector3) -> void:
	if _visual and dir.length_squared() > 0.001:
		_visual.rotation.y = atan2(-dir.x, -dir.z)
