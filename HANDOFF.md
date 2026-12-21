# 交接備忘（2026-12-22）

給下一個接手的會話看。先讀這份，再讀 `GDD-v2.md`（第 13 節是實作跟企劃不同的地方）。

## 現況

Godot 4.8 專案，階段 0 到 5 完成並提交。可以完整玩一局：開車、撞人轉生、訂單、警察追逐、障礙、被攔下、重來。全部是灰盒方塊，沒有正式模型和音效。

- Godot 執行檔：`E:\Godot\Godot_v4.8-stable_win64.exe`（測試用 `_console.exe` 才看得到輸出）
- 試玩：雙擊 `play.bat`。編輯器：`edit.bat`
- 所有數值：`config/game_config.gd`

## 還沒做

| 階段 | 內容 |
|---|---|
| 6 換皮 | 正式模型（卡車、路人、警車、房子）、音效、特效。布娃娃要從剛體關節改成 `PhysicalBoneSimulator3D` |
| 7 上手機 | iOS 出包（需要 Mac 與 Apple Developer 帳號，使用者還沒說有沒有）、安全區、震動、內建中文字型、真機效能 |

## 使用者還沒回答的事

- 有沒有 Mac 可以出 iOS 包
- 親手試玩後的手感回饋。目前難度全靠自動駕駛調，沒有真人驗證過
- 階段 6 要不要用 Tripo 生模型（會花點數，要先問）

## 已知小問題

- 路人有時生在障礙裡面，視覺重疊
- 被攔下後輪胎煙塵還在冒
- 中文字吃系統字型，上 iOS 前要內建
- 手機雙指同時操作只用滑鼠模擬過
- 10 分鐘長測記憶體從 166.9 MB 到 167.9 MB，多了 1 MB，沒查原因

## 測試怎麼跑

在專案資料夾，`G` = Godot console 執行檔：

```text
G --headless --path . --import                              改了 class_name 之後先跑這個
G --headless --fixed-fps 60 --path . -- --idle              不操作，目標 30 到 45 秒被抓
G --headless --fixed-fps 60 --path . -- --autotest          自動駕駛玩一局
G --headless --fixed-fps 60 --path . -- --ramtest           擠警車、撞飛警車
G --headless --fixed-fps 60 --path . -- --soak              快轉 10 分鐘看記憶體
G --path . -- --restart-test                                量重開毫秒數（要開視窗）
G --path . -- --autotest --shot=tests/out/x.png --shot-at=6 截圖
```

`--cfg:名稱=數值` 可以臨時覆蓋任何 GameConfig 數值。測試模式不會動到玩家的最高分存檔。

## 踩過的坑

- Jolt 的 `WorldBoundaryShape3D` 有範圍，開遠了會穿地。地面現在是跟著卡車搬的大方塊。
- 手機上第二根手指按不到 `Button`，所以 HUD 的觸控全部自己用 `InputEventScreenTouch` 判斷。
- 布娃娃重用時，要在還沒進場景樹的時候把各部位擺回站姿，進樹之後才給速度。
- 加速會把並排的警車甩到後面，所以對付側邊警車是用擠的，加速是拿來逃和撞前方的東西。
