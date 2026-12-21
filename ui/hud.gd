class_name Hud
extends CanvasLayer
## HUD 與觸控輸入。
## 觸控自己處理、不用 Button：手機上第二根手指按 Button 收不到事件，左手拖曳時右手就按不到加速。

const MARGIN := 56.0
const BOOST_SIZE := 250.0

var truck: Truck

var _score: Label
var _combo: Label
var _info: Label
var _stamp: Label
var _popup: Label
var _boost: Panel
var _boost_label: Label
var _boost_style: StyleBoxFlat
var _steer_idx := -1
var _stamp_tween: Tween
var _popup_tween: Tween


func _ready() -> void:
	_score = _label("0", 84, Color.WHITE)
	_combo = _label("", 56, Color("ffd21f"))
	_info = _label("", 30, Color(1, 1, 1, 0.75))
	_stamp = _label("轉生成功！", 110, Color("ff4d4d"))
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.modulate.a = 0.0
	_popup = _label("", 64, Color.WHITE)
	_popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup.modulate.a = 0.0

	_boost = Panel.new()
	_boost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_style = StyleBoxFlat.new()
	_boost_style.bg_color = Color("ff4a2e")
	_boost_style.set_corner_radius_all(int(BOOST_SIZE / 2.0))
	_boost_style.set_border_width_all(10)
	_boost_style.border_color = Color("ffffff")
	_boost.add_theme_stylebox_override("panel", _boost_style)
	_boost.size = Vector2(BOOST_SIZE, BOOST_SIZE)
	add_child(_boost)
	_boost_label = _label("加速", 72, Color.WHITE)
	_boost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boost_label.size = Vector2(BOOST_SIZE, BOOST_SIZE)
	_boost_label.reparent(_boost)
	_boost_label.position = Vector2.ZERO

	Events.score_changed.connect(_on_score)
	Events.npc_hit.connect(_on_hit)
	Events.isekai_done.connect(_on_isekai)
	Events.near_miss.connect(_on_near_miss)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1a1a22"))
	l.add_theme_constant_override("outline_size", maxi(6, font_size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_score.position = Vector2(MARGIN, MARGIN * 0.5)
	_combo.position = Vector2(MARGIN, MARGIN * 0.5 + 100.0)
	_info.position = Vector2(MARGIN, vs.y - MARGIN - 40.0)
	_stamp.size = Vector2(vs.x, 150.0)
	_stamp.position = Vector2(0, 150.0)
	_stamp.pivot_offset = _stamp.size * 0.5
	_popup.size = Vector2(vs.x, 90.0)
	_popup.position = Vector2(0, 300.0)
	_boost.position = Vector2(vs.x - BOOST_SIZE - MARGIN, vs.y - BOOST_SIZE - MARGIN)


func _process(_delta: float) -> void:
	if truck == null:
		return
	var cd := truck.cooldown_left()
	if truck.is_boosting():
		_boost_label.text = "衝！"
		_boost_style.bg_color = Color("ffb020")
	elif cd > 0.0:
		_boost_label.text = "%.1f" % cd
		_boost_style.bg_color = Color("6b6b75")
	else:
		_boost_label.text = "加速"
		_boost_style.bg_color = Color("ff4a2e")
	_info.text = "%d km/h   已轉生 %d   擦身 %d   %d FPS" % [
		int(truck.speed * 3.6), Game.isekai_count, Game.near_misses, int(Engine.get_frames_per_second())]


func _input(event: InputEvent) -> void:
	if truck == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _boost.get_global_rect().grow(20.0).has_point(event.position):
				truck.try_boost()
			elif _steer_idx == -1 and event.position.x < get_viewport().get_visible_rect().size.x * 0.6:
				_steer_idx = event.index
		elif event.index == _steer_idx:
			_steer_idx = -1
	elif event is InputEventScreenDrag and event.index == _steer_idx:
		var w := get_viewport().get_visible_rect().size.x
		truck.target_x += event.relative.x / w * Game.cfg.drag_meters_per_screen
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		truck.try_boost()


func _on_score(score: int, combo: int) -> void:
	_score.text = str(score)
	_combo.text = "連擊 ×%d" % combo if combo >= 2 else ""


func _on_hit(_pos: Vector3, points: int, boosted: bool) -> void:
	_show_popup(("衝撞 +%d" if boosted else "+%d") % points, Color("ffd21f") if boosted else Color.WHITE)


func _on_near_miss(_pos: Vector3, points: int) -> void:
	_show_popup("擦身 +%d" % points, Color("7fe0ff"))


func _show_popup(text: String, color: Color) -> void:
	_popup.text = text
	_popup.add_theme_color_override("font_color", color)
	_popup.modulate.a = 1.0
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup_tween.tween_interval(0.5)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.25)


func _on_isekai(_pos: Vector3) -> void:
	_stamp.modulate.a = 1.0
	_stamp.scale = Vector2(1.7, 1.7)
	_stamp.rotation = deg_to_rad(randf_range(-7.0, 7.0))
	if _stamp_tween:
		_stamp_tween.kill()
	_stamp_tween = create_tween()
	_stamp_tween.tween_property(_stamp, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_stamp_tween.tween_interval(0.45)
	_stamp_tween.tween_property(_stamp, "modulate:a", 0.0, 0.2)
