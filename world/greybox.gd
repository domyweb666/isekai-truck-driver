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


## 大頭加兩顆眼睛，臉朝 -Z。
static func head(radius: float, skin: Color, hair: Color) -> Node3D:
	var h := Node3D.new()
	h.add_child(sphere(radius, skin))
	h.add_child(sphere(radius * 0.98, hair, Vector3(0, radius * 0.22, radius * 0.18)))
	for sx: float in [-1.0, 1.0]:
		h.add_child(sphere(radius * 0.13, Color("202020"), Vector3(sx * radius * 0.38, 0.02, -radius * 0.9)))
	return h
