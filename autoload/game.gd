extends Node
## 一局的狀態：分數、連擊、通緝、攔截條，以及測試用統計。

enum State { PLAYING, OVER }

const SAVE_PATH := "user://save.cfg"
## 轉生訂單的角色。color 是衣服顏色。
const ORDERS := [
	{"name": "魔法學徒", "color": "8f5bd6"},
	{"name": "勇者候補", "color": "3f7fe0"},
	{"name": "落難公主", "color": "ff7fb8"},
]

var cfg: GameConfig = load("res://config/game_config.tres")

## 自動測試時關掉，免得測試分數蓋掉玩家的最高紀錄
var save_enabled := true
## 長時間測試用：攔截條不會滿
var invincible := false
var state: State = State.PLAYING
## 操作方式：false = 左半螢幕拖曳，true = 左下兩顆方向鍵
var control_buttons := false
## 手機震動回饋
var vibration := true
## 目前的訂單。order_id = -1 表示正在等下一張
var order_id := -1
var order_progress := 0
var order_goal := 1
var orders_done := 0
## 測試用：上次按重來的時間點（毫秒）與重來次數
var restart_ms := 0
var restart_count := 0
var run_time := 0.0
var score := 0
var best := 0
var combo := 0
var hits := 0
var isekai_count := 0
var near_misses := 0
var police_downed := 0
var active_ragdolls := 0

## 0 到 100
var wanted := 0.0
## 0 到 5 星
var wanted_level := 0
## 0 到 1，滿了就結束
var bust := 0.0

# 測試統計
var stat_min_y := 99.0
var stat_max_dist := 0.0
var stat_bad_values := 0
var stat_peak_ragdolls := 0
var stat_peak_level := 0

var _combo_left := 0.0
var _since_hit := 0.0
var _stopping := false
var _order_wait := 4.0
var _last_order := -1


func _ready() -> void:
	Events.isekai_done.connect(func(_p: Vector3) -> void: isekai_count += 1)
	var f := ConfigFile.new()
	if f.load(SAVE_PATH) == OK:
		best = int(f.get_value("score", "best", 0))
		control_buttons = bool(f.get_value("settings", "buttons", false))
		vibration = bool(f.get_value("settings", "vibration", true))
	Events.npc_hit.connect(func(_p: Vector3, _pts: int, boosted: bool) -> void: buzz(35 if boosted else 20))
	Events.police_down.connect(func(_p: Vector3, _pts: int) -> void: buzz(45))
	Events.obstacle_smashed.connect(func(_p: Vector3, _pts: int) -> void: buzz(45))
	Events.truck_slowed.connect(func() -> void: buzz(70))
	Events.game_over.connect(func() -> void: buzz(220))
	_order_wait = cfg.order_first_delay


func save() -> void:
	if not save_enabled:
		return
	var f := ConfigFile.new()
	f.set_value("score", "best", best)
	f.set_value("settings", "buttons", control_buttons)
	f.set_value("settings", "vibration", vibration)
	f.save(SAVE_PATH)


## 手機震一下。電腦上與自動測試時不做事。
func buzz(ms: int) -> void:
	if vibration and save_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


## 重新開始一局。最高分保留。
func reset() -> void:
	state = State.PLAYING
	run_time = 0.0
	score = 0
	combo = 0
	hits = 0
	isekai_count = 0
	near_misses = 0
	police_downed = 0
	active_ragdolls = 0
	wanted = 0.0
	wanted_level = 0
	bust = 0.0
	_combo_left = 0.0
	_since_hit = 0.0
	_stopping = false
	order_id = -1
	order_progress = 0
	order_goal = 1
	orders_done = 0
	_order_wait = cfg.order_first_delay
	Engine.time_scale = 1.0


func set_paused(value: bool) -> void:
	if state != State.PLAYING:
		value = false
	if get_tree().paused == value:
		return
	get_tree().paused = value
	Events.paused_changed.emit(value)


func restart() -> void:
	restart_ms = Time.get_ticks_msec()
	restart_count += 1
	get_tree().paused = false
	reset()
	get_tree().reload_current_scene()


## 0 到 1：這一局的難度進度，跟著時間走
func difficulty() -> float:
	return clampf(run_time / cfg.difficulty_ramp_time, 0.0, 1.0)


func add_bonus(points: int) -> void:
	score += points
	Events.score_changed.emit(score, combo)


func is_playing() -> bool:
	return state == State.PLAYING


func _process(delta: float) -> void:
	if _combo_left > 0.0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			combo = 0
			Events.score_changed.emit(score, combo)


func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return
	run_time += delta
	_since_hit += delta
	var change := cfg.wanted_per_second
	if _since_hit > cfg.wanted_decay_delay:
		change -= cfg.wanted_decay
	add_wanted(change * delta)

	if order_id < 0:
		_order_wait -= delta
		if _order_wait <= 0.0:
			_start_order()


func _start_order() -> void:
	var pick := randi() % ORDERS.size()
	if pick == _last_order:
		pick = (pick + 1) % ORDERS.size()
	_last_order = pick
	order_id = pick
	order_progress = 0
	# 前兩張只要送一個人，之後要送兩個
	order_goal = 1 if orders_done < 2 else 2
	Events.order_changed.emit()


## 送到訂單角色。回傳這一下拿到的分數。
func add_order_hit(boosted: bool) -> int:
	var pts := add_hit(cfg.order_points, boosted)
	add_wanted(cfg.order_wanted)
	order_progress += 1
	if order_progress >= order_goal:
		var done_name: String = ORDERS[order_id]["name"]
		orders_done += 1
		score += cfg.order_bonus
		order_id = -1
		_order_wait = cfg.order_next_delay
		Events.order_completed.emit(done_name, cfg.order_bonus)
		Events.score_changed.emit(score, combo)
	Events.order_changed.emit()
	return pts


func add_wanted(amount: float) -> void:
	wanted = clampf(wanted + amount, 0.0, 100.0)
	var level := 0
	if wanted >= 100.0:
		level = 5
	elif wanted >= cfg.wanted_first:
		level = clampi(1 + int(wanted / 25.0), 1, 4)
	if level != wanted_level:
		wanted_level = level
		stat_peak_level = maxi(stat_peak_level, level)
		Events.wanted_level_changed.emit(level)


func add_hit(base_points: int, boosted: bool) -> int:
	combo = mini(combo + 1, cfg.combo_max) if _combo_left > 0.0 else 1
	_combo_left = cfg.combo_window
	var pts := base_points * combo
	if boosted:
		pts = int(pts * cfg.boost_score_mult)
	score += pts
	hits += 1
	_since_hit = 0.0
	add_wanted(cfg.wanted_per_hit)
	Events.score_changed.emit(score, combo)
	return pts


func add_near_miss(pos: Vector3) -> void:
	score += cfg.near_miss_points
	near_misses += 1
	Events.near_miss.emit(pos, cfg.near_miss_points)
	Events.score_changed.emit(score, combo)


func add_police_down(pos: Vector3, with_reward: bool) -> void:
	police_downed += 1
	if with_reward:
		score += cfg.police_points
		add_wanted(cfg.wanted_per_police)
		Events.police_down.emit(pos, cfg.police_points)
		Events.score_changed.emit(score, combo)


## 每個物理幀由警察系統呼叫。near = 貼身的警車數。
func update_bust(near: int, delta: float) -> void:
	if state != State.PLAYING:
		return
	if near >= 2:
		bust += cfg.bust_rate_multi * delta
	elif near == 1:
		bust += cfg.bust_rate_one * delta
	else:
		bust -= cfg.bust_decay * delta
	bust = clampf(bust, 0.0, 0.9 if invincible else 1.0)
	if bust >= 1.0:
		_end_run()


func _end_run() -> void:
	state = State.OVER
	Engine.time_scale = 1.0
	if score > best:
		best = score
		save()
	Events.game_over.emit()


## 撞擊瞬間的短暫停格。不疊加。
func hit_stop() -> void:
	if _stopping or cfg.hit_stop <= 0.0 or state != State.PLAYING:
		return
	_stopping = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(cfg.hit_stop, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false


func note_part(pos: Vector3, truck_pos: Vector3) -> void:
	if not pos.is_finite():
		stat_bad_values += 1
		return
	stat_min_y = minf(stat_min_y, pos.y)
	stat_max_dist = maxf(stat_max_dist, pos.distance_to(truck_pos))
