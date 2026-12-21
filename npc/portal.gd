class_name Portal
extends Node3D
## 傳送門。出現、把人吸進去、消失。

var drift := Vector3.ZERO
var ring_color := Color("c86bff")


func _ready() -> void:
	rotation.x = deg_to_rad(40.0)  # 稍微面向鏡頭
	var ring := TorusMesh.new()
	ring.inner_radius = 0.8
	ring.outer_radius = 1.1
	ring.rings = 20
	ring.ring_segments = 8
	add_child(Greybox.mesh(ring, ring_color, Vector3.ZERO, true))
	var disc := CylinderMesh.new()
	disc.top_radius = 0.85
	disc.bottom_radius = 0.85
	disc.height = 0.03
	disc.radial_segments = 20
	add_child(Greybox.mesh(disc, Color("3a1466"), Vector3.ZERO, true))
	var inner := CylinderMesh.new()
	inner.top_radius = 0.45
	inner.bottom_radius = 0.45
	inner.height = 0.05
	inner.radial_segments = 16
	add_child(Greybox.mesh(inner, Color("8f3fe0"), Vector3.ZERO, true))

	scale = Vector3.ONE * 0.01
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.15)
	tw.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	position += drift * delta
	rotate_object_local(Vector3.UP, 6.0 * delta)
