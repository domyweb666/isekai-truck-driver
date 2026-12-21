class_name Hud
extends CanvasLayer
## HUD 與觸控輸入。
## 觸控自己處理、不用 Button：手機上第二根手指按 Button 收不到事件，左手拖曳時右手就按不到加速。

const MARGIN := 56.0
const BOOST_SIZE := 250.0
const BAR_W := 620.0
const BAR_H := 30.0

var truck: Truck
var police: PoliceManager

var _score: Label
var _combo: Label
var _info: Label
var _stamp: Label
var _popup: Label
var _stars: Label
var _bar_bg: ColorRect
var _bar_fill: ColorRect
var _bar_text: Label
var _vignette: ColorRect
var _markers: Array[ColorRect] = []
var _boost: Panel
var _boost_label: Label
var _boost_style: StyleBoxFlat
var _over: ColorRect
var _over_title: Label
var _over_body: Label
var _over_hint: Label
var _over_time := 0.0
var _steer_idx := -1
var _stamp_tween: Tween
var _popup_tween: Tween
var _t := 0.0


func _ready() -> void:
	_vignette = _rect(Color(1, 0, 0, 0))
	for i in 4:
		_markers.append(_rect(Color("ff2d2d")))
		_markers[i].size = Vector2(90, 18)
		_markers[i].visible = false

	_score = _label("0", 84, Color.WHITE)
	_combo = _label("", 56, Color("ffd21f"))
	_info = _label("", 30, Color(1, 1, 1, 0.75))
	_stars = _label("", 60, Color("ffd21f"))
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_bg = _rect(Color(0.1, 0.1, 0.13, 0.75))
	_bar_fill = _rect(Color("ff4040"))
	_bar_text = _label("被貼上了，快甩開！", 38, Color.WHITE)
	_bar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	_over = _rect(Color(0.05, 0.05, 0.1, 0.72))
	_over.visible = false
	_over_title = _label("被攔下了", 150, Color("ff5a5a"))
	_over_body = _label("", 64, Color.WHITE)
	_over_hint = _label("點一下再來一次", 72, Color("ffd21f"))
	for l: Label in [_over_title, _over_body, _over_hint]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.reparent(_over)

	Events.score_changed.connect(_on_score)
	Events.npc_hit.connect(_on_hit)
	Events.isekai_done.connect(_on_isekai)
	Events.near_miss.connect(_on_near_miss)
	Events.wanted_level_changed.connect(_on_level)
	Events.police_down.connect(func(_p: Vector3, pts: int) -> void: _show_popup("警車出局 +%d" % pts, Color("7fb0ff")))
	Events.truck_slowed.connect(func() -> void: _show_popup("撞上了！掉速", Color("ff8a5a")))
	Events.obstacle_smashed.connect(func(_p: Vector3, pts: int) -> void: _show_popup("撞飛 +%d" % pts, Color("ffd21f")))
	Events.game_over.connect(_on_game_over)
	get_viewport().size_changed.connect(_layout)
	_on_level(Game.wanted_level)
	_layout()


func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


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
	_vignette.size = vs
	_score.position = Vector2(MARGIN, MARGIN * 0.5)
	_combo.position = Vector2(MARGIN, MARGIN * 0.5 + 100.0)
	_info.position = Vector2(MARGIN, vs.y - MARGIN - 40.0)
	_stars.size = Vector2(vs.x, 80.0)
	_stars.position = Vector2(0, MARGIN * 0.4)
	_bar_bg.size = Vector2(BAR_W + 12.0, BAR_H + 12.0)
	_bar_bg.position = Vector2((vs.x - BAR_W) * 0.5 - 6.0, 114.0)
	_bar_fill.position = _bar_bg.position + Vector2(6, 6)
	_bar_text.size = Vector2(vs.x, 50.0)
	_bar_text.position = Vector2(0, 160.0)
	_stamp.size = Vector2(vs.x, 150.0)
	_stamp.position = Vector2(0, 230.0)
	_stamp.pivot_offset = _stamp.size * 0.5
	_popup.size = Vector2(vs.x, 90.0)
	_popup.position = Vector2(0, 380.0)
	_boost.position = Vector2(vs.x - BOOST_SIZE - MARGIN, vs.y - BOOST_SIZE - MARGIN)
	_over.size = vs
	_over_title.size = Vector2(vs.x, 200.0)
	_over_title.position = Vector2(0, vs.y * 0.16)
	_over_body.size = Vector2(vs.x, 300.0)
	_over_body.position = Vector2(0, vs.y * 0.40)
	_over_hint.size = Vector2(vs.x, 100.0)
	_over_hint.position = Vector2(0, vs.y * 0.76)


func _process(delta: float) -> void:
	if truck == null:
		return
	_t += delta
	var vs := get_viewport().get_visible_rect().size

	if not Game.is_playing():
		_over_time += delta
		_over_hint.modulate.a = 0.6 + 0.4 * sin(_t * 5.0)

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

	# 攔截條：有進度才出現
	var bust := Game.bust
	var show_bar := bust > 0.01 and Game.is_playing()
	_bar_bg.visible = show_bar
	_bar_fill.visible = show_bar
	_bar_text.visible = show_bar and police != null and police.near_count > 0
	_bar_fill.size = Vector2(BAR_W * bust, BAR_H)
	var danger := clampf((bust - 0.6) / 0.4, 0.0, 1.0)
	_vignette.color.a = danger * (0.22 + 0.1 * sin(_t * 12.0)) if Game.is_playing() else 0.0

	# 後方警車方位：畫面下緣的紅藍色塊，越近越亮
	for i in _markers.size():
		var m := _markers[i]
		m.visible = false
		if police == null or i >= police.chasers.size() or not Game.is_playing():
			continue
		var car := police.chasers[i]
		var dz := car.position.z - truck.position.z
		if dz < 7.0:
			continue  # 已經在畫面裡看得到了
		m.visible = true
		var dx := car.position.x - truck.position.x
		m.position = Vector2(vs.x * 0.5 + dx * 70.0 - 45.0, vs.y - 26.0)
		m.color = Color("ff2d2d") if fmod(_t * 4.0 + i * 0.5, 1.0) < 0.5 else Color("2d6bff")
		m.color.a = clampf(1.2 - dz / 35.0, 0.25, 1.0)

	_info.text = "%d km/h   已轉生 %d   擦身 %d   %d FPS" % [
		int(truck.speed * 3.6), Game.isekai_count, Game.near_misses, int(Engine.get_frames_per_second())]


func _input(event: InputEvent) -> void:
	if truck == null:
		return
	if not Game.is_playing():
		# 結束畫面：等一下下再接受點擊，免得手指還按著就誤觸重來
		if _over_time < 0.4:
			return
		var tap: bool = event is InputEventScreenTouch and event.pressed
		var key: bool = event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_SPACE, KEY_ENTER]
		if tap or key:
			Game.restart()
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


func _on_level(level: int) -> void:
	_stars.text = "通緝 " + "★".repeat(level) + "☆".repeat(5 - level)
	_stars.modulate = Color.WHITE if level > 0 else Color(1, 1, 1, 0.5)
	if level > 0 and is_inside_tree():
		_stars.pivot_offset = _stars.size * 0.5
		_stars.scale = Vector2(1.35, 1.35)
		create_tween().tween_property(_stars, "scale", Vector2.ONE, 0.25)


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


func _on_game_over() -> void:
	_over_time = 0.0
	_steer_idx = -1
	_stamp.modulate.a = 0.0
	_popup.modulate.a = 0.0
	var record := "　新紀錄！" if Game.score >= Game.best and Game.score > 0 else ""
	_over_body.text = "分數 %d%s\n最高 %d\n送走 %d 人　撐了 %d 秒" % [
		Game.score, record, Game.best, Game.hits, int(Game.run_time)]
	_over.visible = true
	_over.move_to_front()
