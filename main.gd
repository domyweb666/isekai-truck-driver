extends Node3D
## 主場景。把各系統組起來。
## 測試用參數（放在 -- 後面）：
##   --autotest        自動駕駛：撞人、被貼上就加速、閃攔路警車。結束或 150 秒後印統計
##   --idle            完全不操作，看多久被抓
##   --soak            自動駕駛連開 10 分鐘（不會被抓），每分鐘印記憶體與節點數。
##                     搭配引擎參數 --fixed-fps 60 可以用比實際快很多的速度跑完
##   --restart-test    不操作到被抓，自動按重來，量三次「按下重來到新一局第一幀」的毫秒數
##   --buttons         用方向鍵模式開始（不會存檔）
##   --shot-menu       截圖前先打開暫停選單
##   --ramtest         固定 2 星，只測「把警車擠去撞路邊」與「加速撞飛警車」
##   --shot=路徑.png    自動駕駛跑到指定秒數後存截圖並結束（搭配 --shot-at=秒數）
##   --cfg:名稱=數值    臨時覆蓋 GameConfig 的某個數值
##   --lineup          每種路人各放一個在鏡頭前排成一排，搭配 --shot 檢查外觀
##   --feattest        檢查保齡球、暴走、跳台、能力卡、場景都有作用，最後印 FEATTEST ok=true
##   --picktest        真的點卡片選能力，檢查暫停、防誤觸、慢動作恢復，印 PICKTEST ok=true
##   --shot-perk       截圖前先打開選能力卡畫面
##   --fever           開局就暴走
##   --zone=0到3       從哪個場景開始
##   --safe=左,上,右,下  假裝螢幕有瀏海，四邊各縮這麼多（畫面座標），用來檢查 HUD 排版

var truck: Truck
var spawner: NpcSpawner
var police: PoliceManager
var obstacles: ObstacleManager
var pool: Pool

var _ground: StaticBody3D
var _env: Environment
var _sun: DirectionalLight3D
var _feattest := false
var _shot_perk := false
var _autotest := false
var _idle := false
var _ramtest := false
var _soak := false
var _soak_next := 0.0
var _restart_test := false
var _shot_menu := false
var _first_frame := true
var _over_wait := 0.0
var _shot_path := ""
var _shot_at := 7.0
var _safe := Vector4.ZERO
var _lineup := false
var _time := 0.0
var _frames := 0
var _slow_frames := 0
var _reported := false
## 卡車前方站著不動的路人壓在障礙上的幀數（應該是 0）
var _stat_overlap := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest":
			_autotest = true
		elif a == "--idle":
			_autotest = true
			_idle = true
		elif a == "--soak":
			_autotest = true
			_soak = true
			Game.invincible = true
		elif a == "--restart-test":
			_autotest = true
			_idle = true
			_restart_test = true
			Game.cfg.wanted_per_second = 6.0
		elif a == "--feattest":
			_autotest = true
			_feattest = true
			Game.invincible = true
			Game.cfg.zone_length = 250.0
		elif a == "--picktest":
			_autotest = true
			_idle = true
			_reported = true
			_run_pick_test.call_deferred()
		elif a == "--shot-perk":
			_shot_perk = true
		elif a == "--fever":
			Game.add_fever.call_deferred(1.0)
		elif a.begins_with("--zone="):
			Game.zone_offset = a.trim_prefix("--zone=").to_float() * Game.cfg.zone_length + 1.0
			Game.zone = Game.zone_at(0.0)
		elif a == "--buttons":
			Game.control_buttons = true
		elif a == "--shot-menu":
			_shot_menu = true
		elif a == "--ramtest":
			_autotest = true
			_ramtest = true
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			_autotest = true
		elif a.begins_with("--shot-at="):
			_shot_at = a.trim_prefix("--shot-at=").to_float()
		elif a == "--lineup":
			_lineup = true
			_autotest = true
			_idle = true
		elif a.begins_with("--safe="):
			var parts := a.trim_prefix("--safe=").split_floats(",")
			if parts.size() == 4:
				_safe = Vector4(parts[0], parts[1], parts[2], parts[3])
		elif a.begins_with("--cfg:"):
			var kv := a.trim_prefix("--cfg:").split("=")
			if kv.size() == 2:
				Game.cfg.set(kv[0], kv[1].to_float())
	if _autotest:
		Game.save_enabled = false
		Game.auto_pick = true
		Game.best = 0

	var env := Environment.new()
	_env = env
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
	_sun = sun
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

	pool = Pool.new()
	add_child(pool)

	spawner = NpcSpawner.new()
	spawner.truck = truck
	spawner.pool = pool
	add_child(spawner)

	police = PoliceManager.new()
	police.truck = truck
	add_child(police)

	obstacles = ObstacleManager.new()
	obstacles.truck = truck
	obstacles.police = police
	obstacles.pool = pool
	add_child(obstacles)
	police.obstacles = obstacles
	obstacles.spawner = spawner
	spawner.obstacles = obstacles

	var cam := ChaseCamera.new()
	cam.truck = truck
	add_child(cam)

	_blend_zone(1.0)
	Events.quake.connect(_shockwave)
	Events.fever_ended.connect(func() -> void: Events.quake.emit(truck.position, 7.0))

	var hud := Hud.new()
	hud.truck = truck
	hud.police = police
	hud.safe_override = _safe
	add_child(hud)
	if _lineup:
		_build_lineup()


## 測試用：五種路人加三種訂單角色排成一排，另外架一台鏡頭正面拍。
func _build_lineup() -> void:
	var shirts := ["ff8fa3", "eef0f5", "ff5a36", "2fae66", "8f5bd6", "3f7fe0", "ff7fb8"]
	var kinds := [Npc.Kind.RESIDENT, Npc.Kind.OFFICE, Npc.Kind.JOGGER, Npc.Kind.COURIER, Npc.Kind.TARGET, Npc.Kind.TARGET, Npc.Kind.TARGET]
	for i in kinds.size():
		var n := Npc.new()
		n.kind = kinds[i]
		n.shirt = Color(shirts[i])
		n.order_id = maxi(i - 4, 0)
		n.move_dir = Vector3(0.5, 0, 1)
		n.position = Vector3(-6.0 + i * 2.0, 0, -60.0)
		add_child(n)
		n.hair_style = i % 3
		n.prepare()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.0, -51.0)
	cam.rotation_degrees = Vector3(-5, 0, 0)
	cam.fov = 50.0
	add_child(cam)
	cam.make_current()


## 天空、霧、燈光往目前場景的顏色靠過去。暴走時一律是異世界的紫色。
func _blend_zone(k: float) -> void:
	var z: Dictionary = Game.ZONES[Game.ZONE_ISEKAI if Game.is_fever() else Game.zone]
	_env.background_color = _env.background_color.lerp(Color(z["sky"]), k)
	_env.fog_light_color = _env.fog_light_color.lerp(Color(z["fog"]), k)
	_env.ambient_light_color = _env.ambient_light_color.lerp(Color(z["ambient"]), k)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, z["ambient_e"], k)
	_sun.light_color = _sun.light_color.lerp(Color(z["sun"]), k)
	_sun.light_energy = lerpf(_sun.light_energy, z["sun_e"], k)
	truck.set_headlight(z["lamp"])


## 震波的圓環，往外擴大後消失
func _shockwave(pos: Vector3, radius: float) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.85
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 6
	var mi := Greybox.mesh(ring, Color("fff3b0"), Vector3(pos.x, 0.3, pos.z), true)
	add_child(mi)
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(radius, 2.0, radius), 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "position:z", pos.z - truck.speed * 0.28, 0.28)
	tw.chain().tween_callback(mi.queue_free)


func _process(delta: float) -> void:
	_blend_zone(clampf((6.0 if Game.is_fever() else 1.5) * delta, 0.0, 1.0))
	Audio.drive(truck.speed, police.nearest_distance())
	if _first_frame:
		_first_frame = false
		if Game.restart_ms > 0 and _restart_test:
			# 等這一幀真的畫完再計時
			await RenderingServer.frame_post_draw
			print("RESTART #%d took %d ms" % [Game.restart_count, Time.get_ticks_msec() - Game.restart_ms])
	if not _autotest:
		return
	_frames += 1
	if delta > 1.0 / 50.0:
		_slow_frames += 1


func _physics_process(delta: float) -> void:
	if absf(truck.position.z - _ground.position.z) > 100.0:
		_ground.position.z = truck.position.z
	if Game.is_playing():
		var zone := Game.zone_at(-truck.position.z)
		if zone != Game.zone:
			Game.zone = zone
			Events.zone_changed.emit(zone)
	if not _autotest or _reported:
		return
	_time += delta
	if _restart_test:
		if not Game.is_playing():
			_over_wait += delta
			if _over_wait > 0.5:
				if Game.restart_count >= 3:
					_reported = true
					get_tree().quit()
				else:
					_reported = true
					Game.restart()
		return
	if _ramtest:
		_ram_pilot()
		if _time > 60.0:
			_reported = true
			_report()
		return
	if not _idle:
		_autopilot()
	for n in spawner.npcs:
		if n.move_speed == 0.0 and not n.passed and obstacles.overlaps(n.position, 0.0):
			_stat_overlap += 1
	if _feattest and _time >= 60.0:
		_reported = true
		_report_features()
		return
	if _soak:
		if _time >= _soak_next:
			_soak_next += 60.0
			print("SOAK t=%d mem=%.1fMB nodes=%d orphans=%d objects=%d pool_idle=%d created=%d reused=%d hits=%d z=%.0f" % [
				int(_time), OS.get_static_memory_usage() / 1048576.0,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				Performance.get_monitor(Performance.OBJECT_COUNT),
				pool.idle_count(), pool.created, pool.reused, Game.hits, truck.position.z])
		if _time > 601.0:
			_reported = true
			_report()
		return
	if _shot_path != "":
		if _time >= _shot_at:
			_reported = true
			if _shot_perk:
				Game.auto_pick = false
				Game._offer_perks()
				await get_tree().process_frame
			if _shot_menu:
				Game.set_paused(true)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_shot_path)
			_report()
	elif not _feattest and (not Game.is_playing() or _time > 150.0):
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

	# 1b. 前方有障礙就閃（加速中可以直接撞飛，不用閃）
	if not truck.is_smashing():
		for o in obstacles.obstacles:
			if o.knocked or o.kind == Obstacle.Kind.RAMP:
				continue
			var ahead := truck.position.z - o.position.z
			var need := o.half_w + cfg.truck_half_width + 0.5
			var dx := truck.position.x - o.position.x
			if ahead > 0.0 and ahead < 32.0 and absf(dx) < need:
				var dir := signf(dx) if absf(dx) > 0.2 else (1.0 if o.position.x < 0.0 else -1.0)
				if absf(o.position.x + dir * need) > limit:
					dir = -dir
				truck.target_x = o.position.x + dir * (need + 0.3)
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


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 1
		e.position = at
		e.pressed = down
		get_viewport().push_input(e, true)


func _run_pick_test() -> void:
	Game.auto_pick = false
	Game.invincible = true
	await get_tree().create_timer(1.0).timeout
	Game._offer_perks()
	var vs := get_viewport().get_visible_rect().size
	var card := Vector2(vs.x * 0.5, vs.y * 0.5)
	var z := truck.position.z
	_tap(card)
	var early_ignored := Game.choosing and Game.perks.is_empty()
	await get_tree().create_timer(0.8, true).timeout
	var frozen := is_equal_approx(truck.position.z, z) and not get_tree().root.find_children("*", "Hud", true, false).is_empty()
	_tap(card)
	var picked := not Game.choosing and Game.perks.size() == 1 and not get_tree().paused
	var slow := false
	var peak := -200.0
	for i in 150:
		await get_tree().process_frame
		slow = slow or Engine.time_scale < 0.6
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(0, 0))
	await get_tree().create_timer(1.0, true, false, true).timeout
	var resumed := Engine.time_scale == 1.0 and truck.position.z < z - 5.0
	print("PICKTEST ok=%s early_ignored=%s frozen=%s picked=%s slow=%s resumed=%s peak_db=%.1f" % [
		early_ignored and frozen and picked and slow and resumed, early_ignored, frozen, picked, slow, resumed, peak])
	get_tree().quit()


## 新玩法都要真的發生過，數值也要合理。
func _report_features() -> void:
	var levels := 0
	for id: String in Game.perks:
		levels += Game.perks[id]
	var checks := {
		"保齡球": Game.bowled >= 10,
		"人群": spawner.stat_groups >= 3,
		"跳台": Game.jumps >= 1 and truck.position.y < 6.0,
		"暴走": Game.fevers >= 1,
		"能力卡": levels >= 1 and levels >= Game.orders_done - 1,
		"場景": Game.zone_at(-truck.position.z) == Game.zone and -truck.position.z > Game.cfg.zone_length,
		"布娃娃沒穿地": Game.stat_min_y > -1.0 and Game.stat_bad_values == 0,
	}
	print("FEATTEST ok=%s %s" % [not checks.values().has(false), checks])
	_report()


func _report() -> void:
	var mode := "ram" if _ramtest else ("idle" if _idle else "auto")
	print("AUTOTEST mode=%s over=%s run_time=%.1f hits=%d isekai=%d score=%d best=%d" % [
		mode, not Game.is_playing(), Game.run_time, Game.hits, Game.isekai_count, Game.score, Game.best])
	print("AUTOTEST police wanted=%.0f level=%d peak_level=%d downed=%d (rammed=%d shoved=%d) chasers=%d" % [
		Game.wanted, Game.wanted_level, Game.stat_peak_level, Game.police_downed, police.stat_rammed, police.stat_shoved, police.chasers.size()])
	print("AUTOTEST ragdoll min_y=%.2f max_dist=%.1f bad_values=%d peak_full=%d" % [
		Game.stat_min_y, Game.stat_max_dist, Game.stat_bad_values, Game.stat_peak_ragdolls])
	print("AUTOTEST orders done=%d targets_spawned=%d near_miss=%d" % [Game.orders_done, spawner.stat_targets_spawned, Game.near_misses])
	print("AUTOTEST obstacles slowed=%d smashed=%d police_crashed=%d pool created=%d reused=%d" % [
		obstacles.stat_slowed, obstacles.stat_smashed, obstacles.stat_police_crashed, pool.created, pool.reused])
	print("AUTOTEST fun bowled=%d best_chain=%d strikes=%d groups=%d jumps=%d fevers=%d perks=%s" % [
		Game.bowled, Game.best_chain, Game.strikes, spawner.stat_groups, Game.jumps, Game.fevers, Game.perks])
	print("AUTOTEST overlap npc_moved=%d by_obstacle=%d still_overlapping=%d" % [spawner.stat_moved, obstacles.stat_npc_moved, _stat_overlap])
	print("AUTOTEST frames=%d slow_frames=%d avg_fps=%.1f" % [_frames, _slow_frames, _frames / maxf(_time, 0.01)])
	get_tree().quit()
