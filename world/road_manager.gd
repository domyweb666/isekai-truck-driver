class_name RoadManager
extends Node3D
## 路段回收。卡車過了的路段搬到最前面重用。

const SEG_LEN := 40.0
const SEG_COUNT := 9
const HOUSE_COLORS := ["f6e3b4", "f2b8a0", "b9d8e8", "d8c2e6", "f4f0e6", "c9e2b8"]
const ROOF_COLORS := ["7a5a4a", "5c6b7a", "a04e3e", "4f5d50"]

var truck: Truck
var _segments: Array[Node3D] = []
var _front_z := 0.0


func _ready() -> void:
	for i in SEG_COUNT:
		var seg := _build_segment(i)
		seg.position.z = SEG_LEN - i * SEG_LEN
		add_child(seg)
		_segments.append(seg)
	_front_z = SEG_LEN - (SEG_COUNT - 1) * SEG_LEN


func _physics_process(_delta: float) -> void:
	if truck == null:
		return
	for seg in _segments:
		if seg.position.z - SEG_LEN * 0.5 > truck.position.z + SEG_LEN:
			_front_z -= SEG_LEN
			seg.position.z = _front_z


func _build_segment(index: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + index
	var cfg := Game.cfg
	var road_w := cfg.road_half_width * 2.0
	var seg := Node3D.new()

	# 草地、馬路、人行道
	seg.add_child(Greybox.box(Vector3(120, 0.1, SEG_LEN), Color("8fcf6a"), Vector3(0, -0.12, 0)))
	seg.add_child(Greybox.box(Vector3(road_w + 0.6, 0.1, SEG_LEN), Color("4a4d55"), Vector3(0, -0.05, 0)))
	for sx: float in [-1.0, 1.0]:
		seg.add_child(Greybox.box(Vector3(3.0, 0.16, SEG_LEN), Color("d9d6cf"), Vector3(sx * (cfg.road_half_width + 1.8), 0.0, 0)))
		seg.add_child(Greybox.box(Vector3(0.15, 0.02, SEG_LEN), Color("f5f5f5"), Vector3(sx * (cfg.road_half_width - 0.15), 0.01, 0)))
		# 白柵欄
		seg.add_child(Greybox.box(Vector3(0.1, 0.9, SEG_LEN - 6.0), Color("ffffff"), Vector3(sx * (cfg.road_half_width + 3.8), 0.45, 0)))

	# 車道虛線
	for lane_x: float in [-3.0, 0.0, 3.0]:
		var z := -SEG_LEN * 0.5 + 2.0
		while z < SEG_LEN * 0.5:
			seg.add_child(Greybox.box(Vector3(0.18, 0.02, 3.0), Color("f5f5f5"), Vector3(lane_x, 0.01, z)))
			z += 8.0

	# 房子與樹
	for sx: float in [-1.0, 1.0]:
		for slot in 2:
			var z := -10.0 + slot * 20.0 + rng.randf_range(-2.0, 2.0)
			var w := rng.randf_range(6.0, 8.0)
			var h := rng.randf_range(3.5, 5.0)
			var x := sx * (cfg.road_half_width + 10.0 + rng.randf_range(0.0, 2.0))
			var wall := Color(HOUSE_COLORS[rng.randi() % HOUSE_COLORS.size()])
			var roof := Color(ROOF_COLORS[rng.randi() % ROOF_COLORS.size()])
			seg.add_child(Greybox.box(Vector3(w, h, 8.0), wall, Vector3(x, h * 0.5, z)))
			var pm := PrismMesh.new()
			pm.size = Vector3(w + 0.8, 2.4, 8.8)
			seg.add_child(Greybox.mesh(pm, roof, Vector3(x, h + 1.2, z)))
			# 門
			seg.add_child(Greybox.box(Vector3(0.1, 2.0, 1.1), Color("6b4a3a"), Vector3(x - sx * (w * 0.5 + 0.02), 1.0, z)))
		for t in 3:
			var tz := -SEG_LEN * 0.5 + 6.0 + t * 13.0 + rng.randf_range(-2.0, 2.0)
			var tx := sx * (cfg.road_half_width + 5.2 + rng.randf_range(0.0, 1.0))
			seg.add_child(Greybox.cylinder(0.22, 2.2, Color("7a5536"), Vector3(tx, 1.1, tz)))
			seg.add_child(Greybox.sphere(rng.randf_range(1.3, 1.8), Color("5fb04a"), Vector3(tx, 3.1, tz)))
	return seg
