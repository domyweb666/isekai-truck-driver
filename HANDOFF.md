# 交接備忘（2026-12-22）

給下一個接手的會話看。先讀這份，再讀 `GDD-v2.md`（第 13 節是實作跟企劃不同的地方）。

## 現況

Godot 4.8 專案，階段 0 到 5 完成並提交。可以完整玩一局：開車、撞人轉生、訂單、警察追逐、障礙、被攔下、重來。卡車、警車、房子已經換成 Tripo 生的低模。路人照使用者的決定留方塊人，補了臉、髮型、手腳擺動和各種配件。障礙、樹、道路還是灰盒方塊。音效和音樂用程式合成，已經有了。

階段 7 裡不需要 Mac 的兩項也做了：HUD 會避開瀏海和 Home 條（`ui/hud.gd` 的 `_safe_insets`），撞擊、警車出局、掉速、被攔下會震動，暫停選單可以關。這兩項只在電腦上用 `--safe` 假裝瀏海驗過排版，真機還沒跑過。

- Godot 執行檔：`E:\Godot\Godot_v4.8-stable_win64.exe`（測試用 `_console.exe` 才看得到輸出）
- 試玩：雙擊 `play.bat`。編輯器：`edit.bat`
- 所有數值：`config/game_config.gd`

## 還沒做

| 階段 | 內容 |
|---|---|
| 6 換皮 | 卡車、警車、房子、路人做完了。剩障礙（路邊車、路障、垃圾車）、樹、特效 |
| 7 上手機 | iOS 出包已通（GitHub Actions，2026-12-22 首次上傳 App Store Connect 成功；上傳要手動觸發：`gh workflow run "iOS build"`，push 只跑測試和未簽章版）。中文字型已內建。未做：真機效能、真機確認安全區與震動 |

## 使用者還沒回答的事

- 親手試玩後的手感回饋。目前難度全靠自動駕駛調，沒有真人驗證過

## 已知小問題

- 手機雙指同時操作只用滑鼠模擬過
- 卡車開過之後，站著的路人閃到旁邊時偶爾會踩進路邊停的車。發生在車後十公尺外，鏡頭幾乎拍不到，沒處理
- 垃圾車往前開會直接穿過施工路障

已經修掉的：

- 路人生在障礙裡面。現在兩邊生成時都會互相讓開，垃圾車開到人身上會把人擠到旁邊。自動測試最後一行 `still_overlapping` 應該是 0
- 被攔下後輪胎煙塵還在冒
- 長測多 1 MB 那件事查過了，不是漏記憶體。第 2 分鐘到第 10 分鐘都在 167 到 168.7 MB 之間來回，節點數和物件數沒有往上爬，多出來的是物件池開局補滿的量

## 好玩化（2026-12-22 加的）

| 玩法 | 規則 | 程式 |
|---|---|---|
| 人體保齡球 | 車頭正中撞到人會低空直飛，撞倒前面的人，連鎖計數共用一份 `chain`。撞倒 8 個算全倒。擦邊撞到才高飛 | `npc/npc_spawner.gd` 的 `_bowl` |
| 人群 | 保齡球瓶、排隊人龍、廣場舞，佔住的路段不放障礙 | `_spawn_group` |
| 暴走 | 撞人、訂單、警車出局、擦身都集氣。滿了自動觸發 6 秒，結束時放一次震波 | `autoload/game.gd` 的 `add_fever` |
| 能力卡 | 完成訂單後暫停選卡，八種各三級，選完慢動作恢復 | `Game.PERKS`、`ui/hud.gd` 的 `_pick_input` |
| 跳台 | 是一種障礙（`Obstacle.Kind.RAMP`）。空中碰不到任何東西，落地發 `Events.quake` | `truck/truck.gd` 的 `jump`、`_fall` |
| 場景 | 每 600 公尺換一個：早晨、黃昏、深夜、異世界，循環 | `Game.ZONES`、`main.gd` 的 `_blend_zone` |
| 職稱 | 結算依分數給，門檻在 `Game.TITLES` | |

聲音在 `autoload/audio.gd`，檔案由 `tools/make_sfx.py` 合成，暫停選單可以關。

難度用自動駕駛調過：六局裡五局在 65 到 126 秒之間被抓，一局撐滿 150 秒；不操作約 27 到 37 秒被抓。分數比舊版大很多，舊的最高分不能拿來比。

還沒驗的：真人手感、手機效能（人群讓同畫面人數變多）、喇叭實際聽起來如何。

## 路人

使用者選了「方塊人加細節」，不用 Tripo 生、不綁骨架，布娃娃維持剛體加關節。原因是訂單靠衣服顏色認人，整隻貼圖的模型染不了衣服。

臉和髮型在 `world/greybox.gd` 的 `head()`，包子頭、馬尾、安全帽、頭帶都先建好，用 `style_head()` 切換，路人和布娃娃共用。上班族有領帶和公事包，慢跑者有頭帶，外送員有安全帽。被撞飛的布娃娃會帶著同樣的髮型和配件，公事包除外。

`--lineup --shot=路徑.png --shot-at=0.3` 會把每種路人排成一排拍正面。

每個路人多了十幾個小方塊和球，手機上的效能還沒在真機量過。

## 模型怎麼來的

使用者同意用 Tripo 生，要低模。三個都是 `tripo_text_to_model`，Smart Mesh P1（`Nexus-v1.0-20260214`）、有貼圖、三角面，`face_limit` 給 2000 到 3000。實際面數：卡車 2878、警車 2400、房子 1930。照 Tripo 文件的參考價，一個約 45 點，帳號實際扣多少我沒有查。

| 檔案 | Tripo model_id |
|---|---|
| `models/truck.glb` | `01a29ad7-7dca-7414-b119-df82f3656f78` |
| `models/police_car.glb` | `01a29ada-4e49-7898-97ed-26926adad59d` |
| `models/house.glb` | `01a29adb-8a5a-73a4-a4f9-2e64e145ae3e` |

Tripo 匯出的 GLB 用了 `EXT_meshopt_compression` 和 `KHR_mesh_quantization`，Godot 4.8 讀不了，會報 required extension is not supported。下載後要先解壓再放進專案：

```text
npm install @gltf-transform/cli@4.5.1
npx gltf-transform dequantize 下載的.glb 解好的.glb
```

如果匯入失敗過一次，要把同名的 `.glb.import` 刪掉再重新匯入，不然 Godot 會一直用壞掉的那份。

模型一律走 `world/models.gd` 的 `Models.make(路徑, 尺寸, 轉幾度, 染色)`。它會把模型壓成指定的寬高長，所以每個軸的縮放比例不一樣。卡車被壓窄了（要配合 2.2 公尺寬的碰撞範圍），側面看輪子有點橢圓。每個模型生出來的朝向都不同，卡車要轉 180 度、警車 90 度，新模型要截圖確認。

卡車的熊頭標誌 Tripo 畫在貨廂側面，車尾是空的。企劃要的是車尾，還沒補。

## 字型

`fonts/game_font.tres` 是全專案預設字型：主檔是源柔黑體 Heavy，缺的字由思源黑體 Heavy 補，都是 OFL 授權。收了 Big5 常用字 5401 個加程式裡出現的字。系統字型代打故意關掉，電腦上看到的字就是手機上的字。用到冷僻字時重跑 `tools/make_font.py`；`G --headless --path . -s tools/check_font.gd` 會檢查缺字，CI 也會跑。

## 測試怎麼跑

在專案資料夾，`G` = Godot console 執行檔：

```text
G --headless --path . --import                              改了 class_name 之後先跑這個
G --headless --fixed-fps 60 --path . -- --idle              不操作，目標 30 到 45 秒被抓
G --headless --fixed-fps 60 --path . -- --autotest          自動駕駛玩一局
G --headless --fixed-fps 60 --path . -- --ramtest           擠警車、撞飛警車
G --headless --fixed-fps 60 --path . -- --feattest          新玩法都要發生過，印 FEATTEST ok=true
G --headless --fixed-fps 60 --path . -- --picktest          真的點能力卡，印 PICKTEST ok=true
G --headless --fixed-fps 60 --path . -- --soak              快轉 10 分鐘看記憶體
G --path . -- --restart-test                                量重開毫秒數（要開視窗）
G --path . -- --autotest --shot=tests/out/x.png --shot-at=6 截圖
```

`--cfg:名稱=數值` 可以臨時覆蓋任何 GameConfig 數值。`--safe=左,上,右,下` 假裝螢幕四邊被瀏海吃掉這麼多，用來看 HUD 排版。測試模式不會動到玩家的最高分存檔。

## 踩過的坑

- Jolt 的 `WorldBoundaryShape3D` 有範圍，開遠了會穿地。地面現在是跟著卡車搬的大方塊。
- 手機上第二根手指按不到 `Button`，所以 HUD 的觸控全部自己用 `InputEventScreenTouch` 判斷。
- 布娃娃重用時，要在還沒進場景樹的時候把各部位擺回站姿，進樹之後才給速度。
- 加速會把並排的警車甩到後面，所以對付側邊警車是用擠的，加速是拿來逃和撞前方的東西。
