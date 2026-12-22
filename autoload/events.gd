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
## 飛出去的人撞倒別人。chain = 這一球撞倒的第幾個
signal bowled(pos: Vector3, chain: int, points: int)
signal strike(pos: Vector3, points: int)
signal fever_started
signal fever_ended
signal truck_jumped
signal truck_landed
## 震波：範圍內的人、警車、障礙都會被彈開
signal quake(pos: Vector3, radius: float)
## 請玩家從幾張能力卡裡選一張（內容是 Game.PERKS 的 key）
signal perk_offered(options: Array)
signal perk_taken(id: String)
signal zone_changed(index: int)
