class_name Models
extends RefCounted
## 載入正式模型（Tripo 生的 GLB），縮放成遊戲裡要的尺寸。
## 模型原點在底部中央，所以擺在 y = 0 就是站在地上。

const TRUCK := "res://models/truck.glb"
const POLICE_CAR := "res://models/police_car.glb"
const HOUSE := "res://models/house.glb"

static var _cache := {}
static var _tinted := {}


## size = 擺好方向之後的寬（X）、高（Y）、長（Z），單位公尺。
## yaw_deg = 模型要先繞 Y 軸轉幾度才是遊戲要的方向，只能是 90 的倍數。
## tint = 整體染色，白色表示不染。
static func make(path: String, size: Vector3, yaw_deg := 0.0, tint := Color.WHITE) -> Node3D:
	if not _cache.has(path):
		var packed := load(path) as PackedScene
		var probe := packed.instantiate() as Node3D
		var box := _bounds(probe, Transform3D.IDENTITY, AABB(), [false])
		probe.free()
		_cache[path] = {"scene": packed, "size": box.size}
	var entry: Dictionary = _cache[path]
	var holder := Node3D.new()
	var inst := (entry["scene"] as PackedScene).instantiate() as Node3D
	inst.rotation_degrees.y = yaw_deg
	holder.add_child(inst)
	var s: Vector3 = entry["size"]
	if absi(roundi(yaw_deg)) % 180 == 90:
		s = Vector3(s.z, s.y, s.x)
	holder.scale = size / s
	if tint != Color.WHITE:
		_apply_tint(inst, path, tint)
	return holder


static func _bounds(node: Node, xf: Transform3D, box: AABB, found: Array) -> AABB:
	if node is Node3D:
		xf = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var b := xf * (node as MeshInstance3D).get_aabb()
		box = box.merge(b) if found[0] else b
		found[0] = true
	for c in node.get_children():
		box = _bounds(c, xf, box, found)
	return box


static func _apply_tint(node: Node, path: String, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var key := "%s|%d|%s" % [path, i, tint.to_html()]
			if not _tinted.has(key):
				var m := mi.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
				m.albedo_color = tint
				_tinted[key] = m
			mi.set_surface_override_material(i, _tinted[key])
	for c in node.get_children():
		_apply_tint(c, path, tint)
