extends Node3D
## 主場景。把各系統組起來。
## 測試用參數（放在 -- 後面）：
##   --autotest        自動駕駛：撞人、被貼上就加速、閃攔路警車。結束或 150 秒後印統計
##   --idle            完全不操作，看多久被抓
##   --ramtest         固定 2 星，只測「把警車擠去撞路邊」與「加速撞飛警車」
##   --shot=路徑.png    自動駕駛跑到指定秒數後存截圖並結束（搭配 --shot-at=秒數）
##   --cfg:名稱=數值    臨時覆蓋 GameConfig 的某個數值

var truck: Truck
var spawner: NpcSpawner
var police: PoliceManager

var _ground: StaticBody3D
var _autotest := false
var _idle := false
var _ramtest := false
var _shot_path := ""
var _shot_at := 7.0
var _time := 0.0
var _frames := 0
var _slow_frames := 0
var _reported := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest":
			_autotest = true
		elif a == "--idle":
			_autotest = true
			_idle = true
		elif a == "--ramtest":
			_autotest = true
			_ramtest = true
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			_autotest = true
		elif a.begins_with("--shot-at="):
			_shot_at = a.trim_prefix("--shot-at=").to_float()
		elif a.begins_with("--cfg:"):
			var kv := a.trim_prefix("--cfg:").split("=")
			if kv.size() == 2:
				Game.cfg.set(kv[0], kv[1].to_float())
	if _autotest:
		Game.save_enabled = false
		Game.best = 0

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fd3ff")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8e8ff")
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color("bfe6ff")
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	# 地面碰撞：一大塊厚板，跟著卡車每 100 公尺搬一次。
	# 不用 WorldBoundaryShape3D，因為 Jolt 的無限平面其實有範圍，開遠了會穿地。
	_ground = StaticBody3D.new()
	_ground.collision_layer = 1
	_ground.collision_mask = 0
	var gs := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(400, 4, 800)
	gs.shape = gshape
	gs.position.y = -2.0
	_ground.add_child(gs)
	add_child(_ground)

	truck = Truck.new()
	add_child(truck)

	var road := RoadManager.new()
	road.truck = truck
	add_child(road)

	spawner = NpcSpawner.new()
	spawner.truck = truck
	add_child(spawner)

	police = PoliceManager.new()
	police.truck = truck
	add_child(police)

	var cam := ChaseCamera.new()
	cam.truck = truck
	add_child(cam)

	var hud := Hud.new()
	hud.truck = truck
	hud.police = police
	add_child(hud)


func _process(delta: float) -> void:
	if not _autotest:
		return
	_frames += 1
	if delta > 1.0 / 50.0:
		_slow_frames += 1


func _physics_process(delta: float) -> void:
	if absf(truck.position.z - _ground.position.z) > 100.0:
		_ground.position.z = truck.position.z
	if not _autotest or _reported:
		return
	_time += delta
	if _ramtest:
		_ram_pilot()
		if _time > 60.0:
			_reported = true
			_report()
		return
	if not _idle:
		_autopilot()
	if _shot_path != "":
		if _time >= _shot_at:
			_reported = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_shot_path)
			_report()
	elif not Game.is_playing() or _time > 150.0:
		_reported = true
		_report()


## 測試用的自動駕駛，模擬一個認真玩的人。
func _autopilot() -> void:
	var cfg := Game.cfg
	var limit := cfg.road_half_width - cfg.truck_half_width

	# 1. 前方有攔路警車就閃
	for b in police.blockers:
		var ahead := truck.position.z - b.position.z
		if ahead > 0.0 and ahead < 45.0:
			var dx := truck.position.x - b.position.x
			if absf(dx) < PoliceManager.BLOCK_X + 0.6:
				if police.blockers.size() >= 2:
					# 兩台：鑽中間的缺口
					var mid := 0.0
					for o in police.blockers:
						mid += o.position.x
					truck.target_x = mid / police.blockers.size()
				else:
					var dir := signf(dx) if absf(dx) > 0.2 else (1.0 if b.position.x < 0.0 else -1.0)
					if absf(b.position.x + dir * 4.0) > limit:
						dir = -dir
					truck.target_x = b.position.x + dir * 4.2
				if Game.bust > 0.3:
					truck.try_boost()
				return

	# 2. 旁邊有警車：不加速，直接把它往路邊擠
	for car in police.chasers:
		if absf(car.position.z - truck.position.z) < 4.5 and absf(car.position.x - truck.position.x) > 1.5:
			truck.target_x = truck.position.x + signf(car.position.x - truck.position.x) * 3.0
			if Game.bust > 0.8:
				truck.try_boost()
			return
	# 警車還在後面時先忍著，等它並排再撞；快滿了才用加速逃
	if Game.bust > 0.65:
		truck.try_boost()

	# 3. 沒事就去撞人
	var best: Npc = null
	var best_ahead := 60.0
	for n in spawner.npcs:
		var ahead := truck.position.z - n.position.z
		if ahead > 4.0 and ahead < best_ahead and absf(n.position.x) < limit:
			best_ahead = ahead
			best = n
	if best:
		truck.target_x = best.position.x


## 前 30 秒不用加速，只靠擠；後 30 秒用加速撞。
func _ram_pilot() -> void:
	Game.wanted = 30.0
	Game.add_wanted(0.0)
	Game.bust = minf(Game.bust, 0.5)
	# 加速會把側邊的警車甩到後面，所以要等它完全並排才撞
	var reach := 4.0
	if _time > 30.0 and not truck.is_boosting():
		reach = 1.5
	for car in police.chasers:
		if absf(car.position.z - truck.position.z) < reach:
			truck.target_x = truck.position.x + signf(car.position.x - truck.position.x) * 3.0
			if _time > 30.0:
				truck.try_boost()
			return
	truck.target_x = 0.0


func _report() -> void:
	var mode := "ram" if _ramtest else ("idle" if _idle else "auto")
	print("AUTOTEST mode=%s over=%s run_time=%.1f hits=%d isekai=%d score=%d best=%d" % [
		mode, not Game.is_playing(), Game.run_time, Game.hits, Game.isekai_count, Game.score, Game.best])
	print("AUTOTEST police wanted=%.0f level=%d peak_level=%d downed=%d (rammed=%d shoved=%d) chasers=%d" % [
		Game.wanted, Game.wanted_level, Game.stat_peak_level, Game.police_downed, police.stat_rammed, police.stat_shoved, police.chasers.size()])
	print("AUTOTEST ragdoll min_y=%.2f max_dist=%.1f bad_values=%d peak_full=%d" % [
		Game.stat_min_y, Game.stat_max_dist, Game.stat_bad_values, Game.stat_peak_ragdolls])
	print("AUTOTEST frames=%d slow_frames=%d avg_fps=%.1f" % [_frames, _slow_frames, _frames / maxf(_time, 0.01)])
	get_tree().quit()
