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
## 分數倍率上限
@export var combo_max := 6
## 每連續送出幾個人，倍率加一
@export var combo_step := 5

@export_group("保齡球")
## 飛出去的人碰到別人的判定半徑與高度
@export var bowl_radius := 1.0
@export var bowl_height := 2.6
## 撞倒的人接手多少速度
@export var bowl_transfer := 0.8
## 正中撞到時低空直飛的上拋速度；擦邊撞到用 launch_up
@export var bowl_up_min := 2.5
@export var bowl_up_max := 4.5
## 車頭中間這個比例以內算正中
@export var bowl_center := 0.55
## 一球撞倒幾個算全倒，以及全倒獎金
@export var strike_count := 8
@export var strike_bonus := 1500
## 人群隊伍的間隔
@export var group_first := 95.0
@export var group_gap_min := 110.0
@export var group_gap_max := 170.0

@export_group("暴走")
@export var fever_per_hit := 0.012
@export var fever_per_order := 0.12
@export var fever_per_police := 0.08
@export var fever_per_near_miss := 0.02
@export var fever_time := 6.0
@export var fever_speed_mult := 1.3
@export var fever_grow := 1.7
@export var fever_score_mult := 2.0

@export_group("跳台")
@export var ramp_chance := 0.2
@export var jump_speed := 11.0
@export var jump_boost_speed := 14.0
@export var jump_gravity := 24.0
@export var land_radius := 5.0
@export var jump_points := 200

@export_group("場景")
## 每開多遠換一個場景
@export var zone_length := 600.0

@export_group("通緝")
## 通緝值到這裡出現第一台警車（1 星），之後 25 / 50 / 75 / 100 各升一星
@export var wanted_first := 8.0
@export var wanted_per_hit := 0.6
@export var wanted_per_second := 0.7
## 幾秒沒撞人，通緝值開始退
@export var wanted_decay_delay := 15.0
@export var wanted_decay := 1.0
@export var wanted_per_police := 12.0
@export var police_points := 300

@export_group("警車")
## 各星級的追逐警車數量（索引 0 = 沒被通緝）
@export var police_count: PackedInt32Array = [0, 1, 1, 2, 2, 3]
## 各星級的警車極速，相對卡車當下的基礎速度
@export var police_speed: PackedFloat32Array = [0.0, 0.95, 1.10, 1.13, 1.16, 1.20]
## 落後超過這個距離時，警車額外加速追上來
@export var police_catchup_distance := 12.0
@export var police_catchup_bonus := 6.0
@export var police_lateral_speed := 6.0
@export var police_spawn_behind := 32.0
@export var police_respawn_delay := 2.5
## 警車往前看多遠會閃障礙。越小越容易被玩家帶去撞
@export var police_obstacle_lookahead := 7.0
## 4 星起前方出現攔路警車的間隔秒數
@export var blocker_interval_4 := 7.0
@export var blocker_interval_5 := 5.0
## 攔路警車的車速，相對卡車
@export var blocker_speed_ratio := 0.55
@export var blocker_track_speed := 3.0

@export_group("攔截")
## 警車離卡車車身多近算貼身
@export var bust_range := 1.5
@export var bust_rate_one := 0.25
@export var bust_rate_multi := 0.30
@export var bust_decay := 0.13
## 撐過這麼多秒之後，攔截條越漲越快，每過同樣的秒數再多一倍
@export var bust_ramp_after := 35.0
## 撞到攔路警車後的車速倍率與回復秒數
@export var slow_factor := 0.6
@export var slow_time := 1.5

@export_group("生成表")
## 難度從開局爬到最高要幾秒。路人密度、障礙密度、種類比例都跟這個走
@export var difficulty_ramp_time := 90.0
## 難度最高時，路人間距是開局的幾倍（越小越密）
@export var npc_gap_end_scale := 0.65
## 種類權重。一般居民與上班族固定各 1
@export var jogger_weight_start := 0.5
@export var jogger_weight_end := 1.0
@export var courier_weight_start := 0.0
@export var courier_weight_end := 0.9

@export_group("障礙")
## 開局這段距離內不放障礙
@export var obstacle_free_distance := 110.0
## 障礙平均間距：開局與難度最高時
@export var obstacle_gap_start := 60.0
@export var obstacle_gap_end := 34.0
@export var garbage_truck_speed := 9.0
## 加速撞飛障礙的分數
@export var obstacle_points := 100

@export_group("轉生訂單")
@export var order_points := 500
## 送到訂單角色時通緝值的變化（負值 = 轉生局幫忙關說）
@export var order_wanted := -15.0
## 整張訂單完成的額外獎金
@export var order_bonus := 1000
## 開局幾秒後出第一張訂單，以及完成後隔幾秒出下一張
@export var order_first_delay := 4.0
@export var order_next_delay := 3.0
## 訂單角色每隔多遠出現一個
@export var order_spawn_gap_min := 140.0
@export var order_spawn_gap_max := 220.0
## 訂單角色比一般人機警：更早發現、更快反應、跑更快
@export var order_alert_distance := 18.0
@export var order_reaction := 0.25
@export var order_dodge_speed := 6.5
