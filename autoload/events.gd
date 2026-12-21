extends Node
## 全域訊號。系統之間只透過這裡溝通。

signal npc_hit(pos: Vector3, points: int, boosted: bool)
signal isekai_done(pos: Vector3)
signal near_miss(pos: Vector3, points: int)
signal score_changed(score: int, combo: int)
signal boost_started
signal boost_ended
signal wanted_level_changed(level: int)
signal police_down(pos: Vector3, points: int)
signal truck_slowed
signal game_over
signal obstacle_smashed(pos: Vector3, points: int)
signal order_changed
signal order_completed(order_name: String, bonus: int)
signal paused_changed(paused: bool)
