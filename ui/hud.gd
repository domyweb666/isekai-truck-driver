class_name Hud
extends CanvasLayer
## HUD、暫停選單、結算畫面與觸控輸入。
## 觸控自己處理、不用 Button：手機上第二根手指按 Button 收不到事件，左手拖曳時右手就按不到加速。

const MARGIN := 56.0
const BOOST_SIZE := 250.0
const STEER_SIZE := 210.0
const PAUSE_SIZE := 110.0
const BAR_W := 620.0
const BAR_H := 30.0
const ORDER_W := 440.0
const ORDER_H := 150.0
const MENU_W := 640.0
const MENU_H := 120.0
const CARD := Vector2(480, 520)
const FEVER_W := 360.0

var truck: Truck
var police: PoliceManager
## 測試用：左、上、右、下各縮多少（畫面座標）。全 0 就問系統。
var safe_override := Vector4.ZERO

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
var _pause_btn: Panel
var _steer_left: Panel
var _steer_right: Panel
var _order: Panel
var _order_avatar: Panel
var _order_avatar_style: StyleBoxFlat
var _order_name: Label
var _order_progress: Label
var _fever_bg: ColorRect
var _fever_fill: ColorRect
var _fever_text: Label
var _perk_list: Label
var _pick: ColorRect
var _pick_title: Label
var _pick_cards: Array[Panel] = []
var _pick_names: Array[Label] = []
var _pick_levels: Array[Label] = []
var _pick_descs: Array[Label] = []
var _pick_ids := []
var _pick_time := 0.0
## 大事件的字在這個時間點之前不會被普通分數蓋掉
var _popup_lock := 0.0
var _stamp_next := 0.0
var _menu: ColorRect
var _menu_title: Label
var _menu_rows: Array[Panel] = []
var _menu_labels: Array[Label] = []
var _over: ColorRect
var _over_title: Label
var _over_body: Label
var _over_hint: Label
var _over_time := 0.0
var _steer_idx := -1
var _held := {}  # 按鈕模式：觸控編號 -> 方向
var _stamp_tween: Tween
var _popup_tween: Tween
var _t := 0.0
var _safe_bottom := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_vignette = _rect(Color(1, 0, 0, 0))
	for i in 4:
		_markers.append(_rect(Color("ff2d2d")))
		_markers[i].size = Vector2(90, 18)
		_markers[i].visible = false

	_pause_btn = _panel(Color(0.1, 0.1, 0.14, 0.7), 24, Vector2(PAUSE_SIZE, PAUSE_SIZE))
	_center_label(_pause_btn, "II", 64)
	_score = _label("0", 84, Color.WHITE)
	_combo = _label("", 56, Color("ffd21f"))
	_info = _label("", 30, Color(1, 1, 1, 0.75))
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	# 轉生訂單面板
	_order = _panel(Color(0.1, 0.1, 0.14, 0.75), 28, Vector2(ORDER_W, ORDER_H))
	var title := _label("轉生訂單", 32, Color("ffd21f"))
	title.reparent(_order)
	title.position = Vector2(24, 8)
	_order_avatar = Panel.new()
	_order_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order_avatar_style = StyleBoxFlat.new()
	_order_avatar_style.set_corner_radius_all(42)
	_order_avatar_style.set_border_width_all(6)
	_order_avatar_style.border_color = Color.WHITE
	_order_avatar.add_theme_stylebox_override("panel", _order_avatar_style)
	_order_avatar.size = Vector2(84, 84)
	_order_avatar.position = Vector2(24, 54)
	_order.add_child(_order_avatar)
	_order_name = _label("", 44, Color.WHITE)
	_order_name.reparent(_order)
	_order_name.position = Vector2(126, 50)
	_order_progress = _label("", 40, Color("7fe0ff"))
	_order_progress.reparent(_order)
	_order_progress.position = Vector2(126, 98)

	# 暴走條與已拿到的加給
	_fever_bg = _rect(Color(0.1, 0.1, 0.13, 0.75))
	_fever_fill = _rect(Color("c86bff"))
	_fever_text = _label("暴走", 34, Color.WHITE)
	_perk_list = _label("", 32, Color.WHITE)
	_perk_list.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# 加速鈕與方向鍵
	_boost = _panel(Color("ff4a2e"), int(BOOST_SIZE / 2.0), Vector2(BOOST_SIZE, BOOST_SIZE), 10)
	_boost_style = _boost.get_theme_stylebox("panel")
	_boost_label = _center_label(_boost, "加速", 72)
	_steer_left = _panel(Color(1, 1, 1, 0.28), int(STEER_SIZE / 2.0), Vector2(STEER_SIZE, STEER_SIZE), 8)
	_center_label(_steer_left, "◀", 90)
	_steer_right = _panel(Color(1, 1, 1, 0.28), int(STEER_SIZE / 2.0), Vector2(STEER_SIZE, STEER_SIZE), 8)
	_center_label(_steer_right, "▶", 90)

	# 暫停選單
	_menu = _rect(Color(0.05, 0.05, 0.1, 0.78))
	_menu.visible = false
	_menu_title = _label("暫停", 130, Color.WHITE)
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_title.reparent(_menu)
	for i in 5:
		var row := _panel(Color(0.2, 0.22, 0.3, 0.95), 30, Vector2(MENU_W, MENU_H), 6)
		row.reparent(_menu)
		_menu_rows.append(row)
		_menu_labels.append(_center_label(row, "", 60))
	_menu_labels[0].text = "繼續"
	_menu_labels[1].text = "重新開始"

	# 選能力卡
	_pick = _rect(Color(0.08, 0.04, 0.16, 0.8))
	_pick.visible = false
	_pick_title = _label("轉生局加給，選一張", 84, Color("ffd21f"))
	_pick_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pick_title.reparent(_pick)
	for i in 3:
		var card := _panel(Color("6a3fb8"), 36, CARD, 8)
		card.reparent(_pick)
		_pick_cards.append(card)
		for spec: Array in [[_pick_names, 60, 60.0, 90.0], [_pick_levels, 44, 160.0, 70.0], [_pick_descs, 42, 270.0, 220.0]]:
			var l := _center_label(card, "", spec[1])
			l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			l.position = Vector2(30, spec[2])
			l.size = Vector2(CARD.x - 60.0, spec[3])
			spec[0].append(l)

	# 結算畫面
	_over = _rect(Color(0.05, 0.05, 0.1, 0.72))
	_over.visible = false
	_over_title = _label("被攔下了", 150, Color("ff5a5a"))
	_over_body = _label("", 58, Color.WHITE)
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
	Events.bowled.connect(_on_bowled)
	Events.strike.connect(func(_p: Vector3, pts: int) -> void: _show_popup("全倒！+%d" % pts, Color("ff7fb8"), 1.0, true))
	Events.fever_started.connect(func() -> void: _show_popup("暴走！全部撞飛", Color("e7a8ff"), 1.2, true))
	Events.truck_jumped.connect(func() -> void: _show_popup("起飛 +%d" % Game.cfg.jump_points, Color("ffb020")))
	Events.zone_changed.connect(func(i: int) -> void: _show_popup("進入%s" % Game.ZONES[i]["name"], Color.WHITE, 1.2, true))
	Events.perk_offered.connect(_on_perk_offered)
	Events.perk_taken.connect(_on_perk_taken)
	Events.truck_slowed.connect(func() -> void: _show_popup("撞上了！掉速", Color("ff8a5a")))
	Events.obstacle_smashed.connect(func(_p: Vector3, pts: int) -> void: _show_popup("撞飛 +%d" % pts, Color("ffd21f")))
	Events.order_changed.connect(_refresh_order)
	Events.order_completed.connect(_on_order_done)
	Events.paused_changed.connect(_on_paused)
	Events.game_over.connect(_on_game_over)
	get_viewport().size_changed.connect(_layout)
	_on_level(Game.wanted_level)
	_refresh_order()
	_refresh_controls()
	_layout()


func _notification(what: int) -> void:
	# 切到別的 App 或接電話時自動暫停
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if Game.save_enabled and Game.is_playing():
			Game.set_paused(true)


# ---------- 建立元件的小工具 ----------

func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _panel(color: Color, radius: int, panel_size: Vector2, border := 0) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = Color.WHITE
	p.add_theme_stylebox_override("panel", sb)
	p.size = panel_size
	add_child(p)
	return p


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


func _center_label(parent: Control, text: String, font_size: int) -> Label:
	var l := _label(text, font_size, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.reparent(parent)
	l.position = Vector2.ZERO
	l.size = parent.size
	return l


## 瀏海、圓角、Home 條佔掉的範圍，換算成畫面座標：左、上、右、下。
func _safe_insets(vs: Vector2) -> Vector4:
	if safe_override != Vector4.ZERO:
		return safe_override
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return Vector4.ZERO
	var k := vs / win
	return Vector4(
		maxf(safe.position.x, 0.0) * k.x,
		maxf(safe.position.y, 0.0) * k.y,
		maxf(win.x - safe.end.x, 0.0) * k.x,
		maxf(win.y - safe.end.y, 0.0) * k.y)


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var inset := _safe_insets(vs)
	var left := inset.x + MARGIN
	var top := inset.y
	var right := vs.x - inset.z - MARGIN
	var bottom := vs.y - inset.w
	_safe_bottom = inset.w
	_vignette.size = vs
	_pause_btn.position = Vector2(left, top + MARGIN * 0.5)
	_score.position = Vector2(left + PAUSE_SIZE + 28.0, top + MARGIN * 0.5)
	_combo.position = Vector2(left + PAUSE_SIZE + 28.0, top + MARGIN * 0.5 + 100.0)
	_info.size = Vector2(vs.x, 40.0)
	_info.position = Vector2(0, bottom - 50.0)
	_stars.size = Vector2(vs.x, 80.0)
	_stars.position = Vector2(0, top + MARGIN * 0.4)
	_bar_bg.size = Vector2(BAR_W + 12.0, BAR_H + 12.0)
	_bar_bg.position = Vector2((vs.x - BAR_W) * 0.5 - 6.0, top + 114.0)
	_bar_fill.position = _bar_bg.position + Vector2(6, 6)
	_bar_text.size = Vector2(vs.x, 50.0)
	_bar_text.position = Vector2(0, top + 160.0)
	_stamp.size = Vector2(vs.x, 150.0)
	_stamp.position = Vector2(0, top + 230.0)
	_stamp.pivot_offset = _stamp.size * 0.5
	_popup.size = Vector2(vs.x, 90.0)
	_popup.position = Vector2(0, top + 380.0)
	_order.position = Vector2(right - ORDER_W, top + MARGIN * 0.5)
	_perk_list.size = Vector2(ORDER_W + 200.0, 120.0)
	_perk_list.position = Vector2(right - ORDER_W - 200.0, top + MARGIN * 0.5 + ORDER_H + 10.0)
	_fever_bg.size = Vector2(FEVER_W + 10.0, 38.0)
	_fever_bg.position = Vector2(left, top + MARGIN * 0.5 + 190.0)
	_fever_fill.position = _fever_bg.position + Vector2(5, 5)
	_fever_text.position = _fever_bg.position + Vector2(12, -8)
	_pick.size = vs
	_pick_title.size = Vector2(vs.x, 120.0)
	_pick_title.position = Vector2(0, vs.y * 0.1)
	for i in _pick_cards.size():
		_pick_cards[i].position = Vector2(vs.x * 0.5 + (i - 1) * (CARD.x + 44.0) - CARD.x * 0.5, vs.y * 0.29)
	_boost.position = Vector2(right - BOOST_SIZE, bottom - BOOST_SIZE - MARGIN)
	_steer_left.position = Vector2(left, bottom - STEER_SIZE - MARGIN)
	_steer_right.position = Vector2(left + STEER_SIZE + 36.0, bottom - STEER_SIZE - MARGIN)
	_menu.size = vs
	_menu_title.size = Vector2(vs.x, 180.0)
	_menu_title.position = Vector2(0, vs.y * 0.08)
	for i in _menu_rows.size():
		_menu_rows[i].position = Vector2((vs.x - MENU_W) * 0.5, vs.y * 0.27 + i * (MENU_H + 16.0))
	_over.size = vs
	_over_title.size = Vector2(vs.x, 200.0)
	_over_title.position = Vector2(0, vs.y * 0.1)
	_over_body.size = Vector2(vs.x, 400.0)
	_over_body.position = Vector2(0, vs.y * 0.33)
	_over_hint.size = Vector2(vs.x, 100.0)
	_over_hint.position = Vector2(0, vs.y * 0.82)


func _refresh_controls() -> void:
	_steer_left.visible = Game.control_buttons
	_steer_right.visible = Game.control_buttons
	_menu_labels[2].text = "操作方式：" + ("方向鍵" if Game.control_buttons else "拖曳")
	_menu_labels[3].text = "震動：" + ("開" if Game.vibration else "關")
	_menu_labels[4].text = "聲音：" + ("開" if Game.sound else "關")
	_held.clear()
	_steer_idx = -1
	if truck:
		truck.touch_axis = 0.0


func _refresh_order() -> void:
	if Game.order_id < 0:
		_order_avatar.visible = false
		_order_name.text = "等待新訂單…"
		_order_name.position.x = 24.0
		_order_progress.text = ""
		return
	var o: Dictionary = Game.ORDERS[Game.order_id]
	_order_avatar.visible = true
	_order_avatar_style.bg_color = Color(o["color"])
	_order_name.text = o["name"]
	_order_name.position.x = 126.0
	_order_progress.text = "已送 %d / %d" % [Game.order_progress, Game.order_goal]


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

	if _pick.visible:
		_pick_time += delta
	_popup_lock -= delta
	_stamp_next -= delta
	if Game.is_fever():
		var total := Game.cfg.fever_time + 2.0 * Game.perk("rage")
		_fever_fill.size = Vector2(FEVER_W * clampf(Game.fever_left / total, 0.0, 1.0), 28.0)
		_fever_fill.color = Color("ff5fd0") if fmod(_t * 6.0, 1.0) < 0.5 else Color("ffd21f")
	else:
		_fever_fill.size = Vector2(FEVER_W * Game.fever, 28.0)
		_fever_fill.color = Color("c86bff")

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
		m.position = Vector2(vs.x * 0.5 + dx * 70.0 - 45.0, vs.y - _safe_bottom - 26.0)
		m.color = Color("ff2d2d") if fmod(_t * 4.0 + i * 0.5, 1.0) < 0.5 else Color("2d6bff")
		m.color.a = clampf(1.2 - dz / 35.0, 0.25, 1.0)

	_info.text = "%d km/h   已轉生 %d   擦身 %d   %d FPS" % [
		int(truck.speed * 3.6), Game.isekai_count, Game.near_misses, int(Engine.get_frames_per_second())]


# ---------- 輸入 ----------

func _input(event: InputEvent) -> void:
	if truck == null:
		return
	var tap: bool = event is InputEventScreenTouch and event.pressed
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode

	# 結算畫面：等一下下再接受點擊，免得手指還按著就誤觸重來
	if not Game.is_playing():
		if _over_time >= 0.4 and (tap or key in [KEY_SPACE, KEY_ENTER]):
			Game.restart()
		return

	if Game.choosing:
		_pick_input(event, tap, key)
		return

	if get_tree().paused:
		if key in [KEY_ESCAPE, KEY_P]:
			Game.set_paused(false)
		elif tap:
			if _menu_rows[0].get_global_rect().has_point(event.position):
				Game.set_paused(false)
			elif _menu_rows[1].get_global_rect().has_point(event.position):
				Game.restart()
			elif _menu_rows[2].get_global_rect().has_point(event.position):
				Game.control_buttons = not Game.control_buttons
				Game.save()
				_refresh_controls()
			elif _menu_rows[3].get_global_rect().has_point(event.position):
				Game.vibration = not Game.vibration
				Game.save()
				_refresh_controls()
				Game.buzz(40)
			elif _menu_rows[4].get_global_rect().has_point(event.position):
				Game.sound = not Game.sound
				Game.save()
				Audio.apply_setting()
				_refresh_controls()
		return

	if key in [KEY_ESCAPE, KEY_P]:
		Game.set_paused(true)
	elif key == KEY_SPACE:
		truck.try_boost()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _pause_btn.get_global_rect().grow(16.0).has_point(event.position):
				Game.set_paused(true)
			elif _boost.get_global_rect().grow(20.0).has_point(event.position):
				truck.try_boost()
			elif Game.control_buttons:
				if _steer_left.get_global_rect().grow(18.0).has_point(event.position):
					_held[event.index] = -1.0
				elif _steer_right.get_global_rect().grow(18.0).has_point(event.position):
					_held[event.index] = 1.0
				_apply_held()
			elif _steer_idx == -1 and event.position.x < get_viewport().get_visible_rect().size.x * 0.6:
				_steer_idx = event.index
		else:
			if event.index == _steer_idx:
				_steer_idx = -1
			if _held.erase(event.index):
				_apply_held()
	elif event is InputEventScreenDrag and event.index == _steer_idx:
		var w := get_viewport().get_visible_rect().size.x
		truck.target_x += event.relative.x / w * Game.cfg.drag_meters_per_screen


## 選卡時：點卡片或按 1、2、3。剛跳出來的瞬間不收，免得連點加速時誤選。
## 按著方向的手指不用放開，選完可以接著開。
func _pick_input(event: InputEvent, tap: bool, key: int) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		if event.index == _steer_idx:
			_steer_idx = -1
		if _held.erase(event.index):
			_apply_held()
	if _pick_time < 0.4:
		return
	for i in _pick_ids.size():
		if key == KEY_1 + i or (tap and _pick_cards[i].get_global_rect().has_point(event.position)):
			Game.take_perk(_pick_ids[i])
			return


func _on_perk_offered(options: Array) -> void:
	_pick_ids = options
	_pick_time = 0.0
	for i in _pick_cards.size():
		_pick_cards[i].visible = i < options.size()
		if i >= options.size():
			continue
		var p: Dictionary = Game.PERKS[options[i]]
		var lv := Game.perk(options[i])
		var sb := _pick_cards[i].get_theme_stylebox("panel") as StyleBoxFlat
		sb.bg_color = Color(p["color"]).darkened(0.45)
		sb.border_color = Color(p["color"])
		_pick_names[i].text = p["name"]
		_pick_levels[i].text = "新能力" if lv == 0 else "%d 級升 %d 級" % [lv, lv + 1]
		_pick_descs[i].text = p["desc"]
	_pick.visible = true
	_pick.move_to_front()


func _on_perk_taken(id: String) -> void:
	_pick.visible = false
	var parts := PackedStringArray()
	for k: String in Game.perks:
		parts.append("%s %d" % [Game.PERKS[k]["short"], Game.perks[k]])
	# 四個一行
	var text := ""
	for i in parts.size():
		text += parts[i] + ("\n" if i % 4 == 3 else "　")
	_perk_list.text = text.strip_edges()
	_show_popup("拿到%s" % Game.PERKS[id]["name"], Color(Game.PERKS[id]["color"]), 0.9, true)


func _on_bowled(_pos: Vector3, chain: int, points: int) -> void:
	if chain >= 2:
		_show_popup("連撞 %d 人 +%d" % [chain, points], Color("ffb0e0"), 0.6)
	else:
		_show_popup("撞倒 +%d" % points, Color("ffd0ee"))


func _apply_held() -> void:
	var axis := 0.0
	for idx: int in _held:
		axis += _held[idx]
	truck.touch_axis = clampf(axis, -1.0, 1.0)
	_steer_left.modulate = Color(1.6, 1.6, 1.6) if axis < 0.0 else Color.WHITE
	_steer_right.modulate = Color(1.6, 1.6, 1.6) if axis > 0.0 else Color.WHITE


# ---------- 事件 ----------

func _on_paused(paused: bool) -> void:
	_menu.visible = paused
	if paused:
		_menu.move_to_front()
		_stamp.modulate.a = 0.0
		_popup.modulate.a = 0.0
		_held.clear()
		_steer_idx = -1
		truck.touch_axis = 0.0
		_apply_held()


func _on_score(score: int, combo: int) -> void:
	_score.text = str(score)
	_combo.text = "%d 連擊 ×%d" % [combo, Game.multiplier()] if combo >= 2 else ""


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


func _on_order_done(order_name: String, bonus: int) -> void:
	_show_popup("%s 送達！訂單獎金 +%d" % [order_name, bonus], Color("ffd21f"), 1.0, true)
	_order.pivot_offset = _order.size * 0.5
	_order.scale = Vector2(1.2, 1.2)
	create_tween().tween_property(_order, "scale", Vector2.ONE, 0.3)


func _show_popup(text: String, color: Color, hold := 0.5, big := false) -> void:
	if _popup_lock > 0.0 and not big:
		return
	if big:
		_popup_lock = hold
	_popup.text = text
	_popup.add_theme_color_override("font_color", color)
	_popup.modulate.a = 1.0
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup_tween.tween_interval(hold)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.25)


func _on_isekai(_pos: Vector3) -> void:
	# 一次送走一整排人時，印章不要一直蓋住畫面
	if _stamp_next > 0.0:
		return
	_stamp_next = 1.2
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
	_held.clear()
	truck.touch_axis = 0.0
	_stamp.modulate.a = 0.0
	_popup.modulate.a = 0.0
	var record := "　新紀錄！" if Game.score >= Game.best and Game.score > 0 else ""
	var t := Game.title_index(Game.score)
	var next := "已經是最高職稱"
	if t + 1 < Game.TITLES.size():
		next = "再 %d 分升%s" % [Game.TITLES[t + 1][0] - Game.score, Game.TITLES[t + 1][1]]
	_over_body.text = "職稱 %s\n分數 %d%s　最高 %d\n%s\n送走 %d 人　訂單 %d 張　一球最多撞倒 %d 人\n警車出局 %d 台　暴走 %d 次　撐了 %d 秒" % [
		Game.TITLES[t][1], Game.score, record, Game.best, next, Game.hits, Game.orders_done, Game.best_chain,
		Game.police_downed, Game.fevers, int(Game.run_time)]
	_over.visible = true
	_over.move_to_front()
