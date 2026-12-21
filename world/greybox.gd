class_name Greybox
## 灰盒用的幾何小工具。之後換正式模型時，這個檔案可以整個丟掉。

static var _mats := {}


static func mat(color: Color, glow := false) -> StandardMaterial3D:
	var key := color.to_html() + ("g" if glow else "")
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


static func mesh(m: Mesh, color: Color, pos := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(color, glow)
	mi.position = pos
	return mi


static func box(size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(m, color, pos)


static func sphere(radius: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	return mesh(m, color, pos)


static func capsule(radius: float, height: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 10
	m.rings = 3
	return mesh(m, color, pos)


static func cylinder(radius: float, height: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 12
	return mesh(m, color, pos)


## 大頭：眼睛、嘴巴、腮紅，臉朝 -Z。
## 第 0 個子節點是臉、第 1 個是頭髮。包子頭、馬尾、安全帽、頭帶都先建好，用 style_head() 切換。
static func head(radius: float, skin: Color, hair: Color) -> Node3D:
	var h := Node3D.new()
	h.add_child(sphere(radius, skin))
	h.add_child(sphere(radius * 0.98, hair, Vector3(0, radius * 0.22, radius * 0.18)))
	for sx: float in [-1.0, 1.0]:
		h.add_child(sphere(radius * 0.13, Color("202020"), Vector3(sx * radius * 0.38, 0.02, -radius * 0.9)))
		h.add_child(sphere(radius * 0.13, Color("ff9a9a"), Vector3(sx * radius * 0.56, -radius * 0.2, -radius * 0.76)))
	h.add_child(box(Vector3(radius * 0.3, radius * 0.08, radius * 0.06), Color("7a3b3b"), Vector3(0, -radius * 0.3, -radius * 0.93)))

	var bun := sphere(radius * 0.42, hair, Vector3(0, radius * 1.05, radius * 0.25))
	bun.name = "Bun"
	h.add_child(bun)
	var tail := sphere(radius * 0.36, hair, Vector3(0, radius * 0.05, radius * 1.1))
	tail.name = "Tail"
	h.add_child(tail)
	var helmet := sphere(radius * 1.1, Color("2fae66"), Vector3(0, radius * 0.3, radius * 0.1))
	helmet.name = "Helmet"
	h.add_child(helmet)
	var band := cylinder(radius * 0.97, radius * 0.16, Color("ffffff"), Vector3(0, radius * 0.42, 0))
	band.name = "Band"
	h.add_child(band)
	h.set_meta("hair_meshes", [h.get_child(1), bun, tail])
	style_head(h, 0, false, false)
	return h


## hair_style：0 短髮、1 包子頭、2 馬尾。戴安全帽時包子頭收起來。
static func style_head(h: Node3D, hair_style: int, helmet: bool, band: bool) -> void:
	h.get_node("Bun").visible = hair_style == 1 and not helmet
	h.get_node("Tail").visible = hair_style == 2
	h.get_node("Helmet").visible = helmet
	h.get_node("Band").visible = band
