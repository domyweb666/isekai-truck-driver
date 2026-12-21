class_name GameConfig
extends Resource
## 所有可調數值。在編輯器打開 config/game_config.tres 直接改。

@export_group("卡車")
@export var start_speed := 18.0
@export var max_speed := 32.0
## 幾秒後到達最高速
@export var time_to_max_speed := 90.0
@export var lateral_max_speed := 14.0
## 橫向跟手的緩衝秒數，越小越黏手
@export var lateral_smoothing := 0.12
@export var road_half_width := 6.0
@export var truck_half_width := 1.1
## 手指橫掃一整個螢幕寬，卡車移動幾公尺
@export var drag_meters_per_screen := 50.0

@export_group("加速")
@export var boost_mult := 1.5
@export var boost_duration := 2.0
@export var boost_cooldown := 5.0
@export var boost_score_mult := 1.5

@export_group("鏡頭")
@export var cam_back := 10.5
@export var cam_height := 6.0
@export var cam_look_ahead := 7.0
@export var cam_follow_x := 0.7
@export var cam_fov := 65.0
@export var cam_fov_boost := 75.0
@export var shake_time := 0.15
@export var shake_amp := 0.25
@export var hit_stop := 0.05

@export_group("NPC")
@export var spawn_ahead := 130.0
@export var spawn_gap_min := 5.0
@export var spawn_gap_max := 11.0
## 卡車車頭進到這個距離，NPC 開始驚嚇
@export var alert_distance := 12.0
## 卡車橫向多近才算「衝著我來」
@export var alert_lane_width := 3.2
## 驚嚇後幾秒才開始閃，這是難度旋鈕
@export var reaction_time := 0.4
@export var dodge_speed := 5.0
@export var npc_radius := 0.35
@export var near_miss_margin := 1.0
@export var near_miss_points := 50

@export_group("布娃娃")
## 同時最多幾個完整布娃娃，超過的用整顆剛體假彈飛
@export var max_full_ragdolls := 6
## 往前飛的速度 = 車速 × 這個倍率
@export var launch_forward_mult := 1.2
@export var launch_up_min := 8.0
@export var launch_up_max := 12.0
@export var launch_side := 4.0
@export var launch_boost_up_mult := 1.3
@export var launch_max_speed := 60.0
## 被撞後幾秒開傳送門
@export var portal_delay := 1.1
@export var suck_time := 0.35

@export_group("分數")
@export var combo_window := 3.0
@export var combo_max := 5
