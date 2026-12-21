extends Node3D
## 主場景。把各系統組起來。
## 測試用參數（放在 -- 後面）：
##   --autotest        自動駕駛去撞人，撞滿 25 人或 60 秒後印出統計並結束
##   --shot=路徑.png    跑幾秒後存一張截圖並結束
##   --cfg:名稱=數值    臨時覆蓋 GameConfig 的某個數值

var truck: Truck
var spawner: NpcSpawner

var _ground: StaticBody3D
var _autotest := false
var _shot_path := ""
var _time := 0.0
var _frames := 0
var _slow_frames := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest":
			_autotest = true
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			_autotest = true
		elif a.begins_with("--cfg:"):
			# 測試時臨時覆蓋數值，例如 --cfg:portal_delay=4
			var kv := a.trim_prefix("--cfg:").split("=")
			if kv.size() == 2:
				Game.cfg.set(kv[0], kv[1].to_float())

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

	var cam := ChaseCamera.new()
	cam.truck = truck
	add_child(cam)

	var hud := Hud.new()
	hud.truck = truck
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
	if not _autotest:
		return
	_time += delta
	_autopilot()
	if _shot_path != "":
		if _time > 7.0 and Game.active_ragdolls > 0 or _time > 20.0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_shot_path)
			_report()
	elif Game.hits >= 25 and Game.active_ragdolls == 0 or _time > 60.0:
		_report()


## 找前方最近、還在路上的人，把車開過去；有得用就按加速。
func _autopilot() -> void:
	var best: Npc = null
	var best_ahead := 60.0
	for n in spawner.npcs:
		var ahead := truck.position.z - n.position.z
		if ahead > 4.0 and ahead < best_ahead and absf(n.position.x) < Game.cfg.road_half_width - 1.0:
			best_ahead = ahead
			best = n
	if best:
		truck.target_x = best.position.x
	if int(_time) % 9 == 4:
		truck.try_boost()


func _report() -> void:
	set_physics_process(false)
	print("AUTOTEST time=%.1f hits=%d isekai=%d near_miss=%d score=%d" % [_time, Game.hits, Game.isekai_count, Game.near_misses, Game.score])
	print("AUTOTEST ragdoll min_y=%.2f max_dist=%.1f bad_values=%d peak_full=%d" % [Game.stat_min_y, Game.stat_max_dist, Game.stat_bad_values, Game.stat_peak_ragdolls])
	print("AUTOTEST frames=%d slow_frames=%d avg_fps=%.1f" % [_frames, _slow_frames, _frames / maxf(_time, 0.01)])
	get_tree().quit()
