extends Node
## 一局的狀態：分數、連擊、布娃娃數量，以及測試用統計。

var cfg: GameConfig = load("res://config/game_config.tres")

var score := 0
var combo := 0
var hits := 0
var isekai_count := 0
var near_misses := 0
var active_ragdolls := 0

# 測試統計
var stat_min_y := 99.0
var stat_max_dist := 0.0
var stat_bad_values := 0
var stat_peak_ragdolls := 0

var _combo_left := 0.0
var _stopping := false


func _ready() -> void:
	Events.isekai_done.connect(func(_p: Vector3) -> void: isekai_count += 1)


func _process(delta: float) -> void:
	if _combo_left > 0.0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			combo = 0
			Events.score_changed.emit(score, combo)


func add_hit(base_points: int, boosted: bool) -> int:
	combo = mini(combo + 1, cfg.combo_max) if _combo_left > 0.0 else 1
	_combo_left = cfg.combo_window
	var pts := base_points * combo
	if boosted:
		pts = int(pts * cfg.boost_score_mult)
	score += pts
	hits += 1
	Events.score_changed.emit(score, combo)
	return pts


func add_near_miss(pos: Vector3) -> void:
	score += cfg.near_miss_points
	near_misses += 1
	Events.near_miss.emit(pos, cfg.near_miss_points)
	Events.score_changed.emit(score, combo)


## 撞擊瞬間的短暫停格。不疊加。
func hit_stop() -> void:
	if _stopping or cfg.hit_stop <= 0.0:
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
