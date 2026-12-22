extends Node
## 聲音。音效聽 Events 的訊號播放；引擎、警笛、音樂是一直循環的。
## 聲音檔由 tools/make_sfx.py 合成。

const NAMES := ["hit", "bowl", "strike", "portal", "near", "smash", "slow", "boost", "jump", "land", "order", "perk", "fever", "over"]
const VOICES := 10

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _engine: AudioStreamPlayer
var _siren: AudioStreamPlayer
var _music: AudioStreamPlayer
## 同一種音效的最短間隔，免得一次撞十個人爆音
var _last_ms := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in NAMES:
		_streams[n] = load("res://sounds/%s.wav" % n)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_engine = _loop("engine")
	_siren = _loop("siren")
	_music = _loop("music")
	_music.volume_db = -15.0

	Events.npc_hit.connect(func(_p: Vector3, _pts: int, _b: bool) -> void: play("hit", _combo_pitch(), -2.0))
	Events.bowled.connect(func(_p: Vector3, chain: int, _pts: int) -> void: play("bowl", 0.9 + minf(chain, 12) * 0.07, -3.0))
	Events.strike.connect(func(_p: Vector3, _pts: int) -> void: play("strike"))
	Events.isekai_done.connect(func(_p: Vector3) -> void: play("portal", randf_range(0.9, 1.15), -9.0))
	Events.near_miss.connect(func(_p: Vector3, _pts: int) -> void: play("near", 1.0, -6.0))
	Events.police_down.connect(func(_p: Vector3, _pts: int) -> void: play("smash", 1.0, -3.0))
	Events.obstacle_smashed.connect(func(_p: Vector3, _pts: int) -> void: play("smash", 1.25, -4.0))
	Events.truck_slowed.connect(func() -> void: play("slow"))
	Events.boost_started.connect(func() -> void: play("boost", 1.0, -4.0))
	Events.truck_jumped.connect(func() -> void: play("jump", 1.0, -4.0))
	Events.truck_landed.connect(func() -> void: play("land"))
	Events.order_completed.connect(func(_n: String, _b: int) -> void: play("order", 1.0, -3.0))
	Events.perk_taken.connect(func(_id: String) -> void: play("perk", 1.0, -3.0))
	Events.fever_started.connect(func() -> void: play("fever"))
	Events.game_over.connect(func() -> void: play("over", 1.0, -2.0))
	apply_setting()


func apply_setting() -> void:
	AudioServer.set_bus_mute(0, not Game.sound)


func play(id: String, pitch := 1.0, db := 0.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(id, -1000)) < 45:
		return
	_last_ms[id] = now
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[id]
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()


## 連擊越高，撞擊聲越高
func _combo_pitch() -> float:
	return 0.9 + minf(Game.combo, 24) * 0.03


func _loop(id: String) -> AudioStreamPlayer:
	var s := load("res://sounds/%s.wav" % id) as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


## 主場景每幀告訴這裡車速與最近的警車多遠。
func drive(speed: float, police_distance: float) -> void:
	_engine.pitch_scale = clampf(speed / 24.0, 0.5, 2.2)
	_engine.volume_db = -20.0
	var near := clampf(1.0 - police_distance / 45.0, 0.0, 1.0)
	_siren.volume_db = lerpf(-46.0, -17.0, near) + (4.0 if Game.bust > 0.6 else 0.0) if near > 0.0 else -80.0


func _process(delta: float) -> void:
	var quiet := get_tree().paused or not Game.is_playing()
	if quiet:
		_engine.volume_db = -80.0
		_siren.volume_db = -80.0
	_music.volume_db = move_toward(_music.volume_db, -24.0 if quiet else -15.0, 30.0 * delta)
	_music.pitch_scale = 1.18 if Game.is_fever() and not quiet else 1.0
