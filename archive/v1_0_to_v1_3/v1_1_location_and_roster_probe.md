# v1.1 地点/私室全表、角色名单、roam_plan 核对（只读探针报告）

- 日期：2026-12-11
- 范围：游戏内嵌 PCK 的场地卡与角色卡、当前已装扩展地图 MOD（含 `kasen_palace` 等）、`CardDB` / `GameState` / `ScheduleManager` 运行时只读探针。
- 方式：Godot 4.7.2 `--headless`，独立临时 `user://` 目录；未修改任何 `.gd`、`.pck`、`SPEC.md`、游戏本体或真实存档。
- 隐私：本报告只输出结构、字段名、地点/子地点名与计数；不包含本机绝对路径、账号、玩家对话正文或记忆钩子原文。

## 0. 结论摘要

| 项 | 结论 |
| --- | --- |
| 场地卡节点 | `CardDB.locations` 运行时共 46 个节点：原版 17 + 已装地图 MOD 9 个新节点 + `kasen_palace` 1 + THWikiAtlas 地标 19；每个节点的 `get_valid_sub_spots_for_node` 结果见 §1.1 |
| 框架显式室内兜底 | 按原生框架 `_detect_is_indoor_scene()` 的节点级兜底规则，只有 `kourindou`、`scarlet_devil_mansion_interior` 两个节点命中“整体室内”；**这不代表其他节点都是室外**，MOD/扩展地图的实际分类按 `current_sub_spot` 与场地卡子区域判 |
| 私宅/旅店/借宿 | 自购私宅固定落在 `human_village`（子地点 `我的私宅院落` / `私宅主卧` 等）；旅店住宿为 `human_village` + `旅笼客房`；各地客卿居室/厢房见 §1.3 |
| `current_sub_spot` 换图 | 已测 `force_move_to` / `voluntary_move_to` 的跨节点移动（目标只给大节点、未给目标子场景）会把 `current_sub_spot` 置为 `""`；读档时保留存档值。`null` 的 `update_sub_spot_to` 不切子场景，`主区域` 表示退回主区域/外景 |
| 69 名角色配置 | `user://mods/gensokyo_director_characters.json` 共 69 个 `char_id`；与 `CardDB` 启动预载完成时的 69 个角色 100% 对上，0 配置缺失、0 运行时多余。MOD 初始化后的未建角快照（`character_created=false`）为 62，缺的 7 张均为 `char_th16_*`（TH16Incident 动态收起，不是配置漏写），见 §2.3 |
| `roam_plan` 宿主 | 活数据在 `ScheduleManager.daily_roam_plan`（不是 `GameState.roam_plan`）；`GameState.get("roam_plan")` 在运行期和读档后均为 `null`，存档里的 `roam_plan` 是它的持久化镜像 |
| 游荡记录格式 | `{node: String, start: int 或整数值 float, end: int 或整数值 float, reason?: String}`，`start`/`end` 与 `time_mins` 同为 0~1439 分钟口径；可带 `secret_cat` 等可选键 |
| 季节 | `GameState.SEASONS = ["盛夏","深秋","寒冬","早春"]`；按 `day` 每 30 天轮换：`SEASONS[int((day-1)/30) % 4]`，没有 `season` / `season_idx` 可读字段，也没有 `get_season()` |
| 流言 | 运行时读 `ScheduleManager.active_rumors`（Array[Dictionary]）；`GameState.get("rumors")` 为 `null`；存档 `rumors` 是持久化列表，键集更窄，见 §4.2 |

## 1. 场地卡与子地点

### 1.1 全部大地点节点与运行时 `valid_sub_spots`

说明：
- `get_location_display_name(node_id)` 是 `GameState` 方法；节点已解锁时返回短显示名（列 4），未解锁时返回 `？？？ (固定描述)`，MOD/图鉴节点未登记时返回 `？？？ (未知区域)`。本表的“已解锁”列对 `kasen_palace` 和 19 个 `thwiki_*` 也已实际调用 `unlock_location()` 后再取，不是猜测。
- `valid_sub_spots` 来自 `GameState.get_valid_sub_spots_for_node(node_id)`，是引擎允许写入 `current_sub_spot` 的精确字符串列表；`主区域` 表示该大节点的主区域/无子场景。
- `框架显式室内兜底` 只回答“框架是否把这个节点显式判为整体室内”：这是**原生框架的节点级兜底规则**，实测只有 `kourindou`、`scarlet_devil_mansion_interior` 两个节点命中；`—` 表示框架没有节点级判定，不代表该节点是室外，MOD/扩展地图的实际室内外要按 `current_sub_spot` 和场地卡子区域再判。`th16_backdoor` 是 TH16 运行时条件注册节点，不在本次 46 个 `CardDB.locations` 快照内。

| # | node_id | CardDB 卡面名 | `get_location_display_name`（已解锁） | 框架显式室内兜底 | 来源 | `valid_sub_spots`（精确值，`、` 分隔） |
| ---: | --- | --- | --- | --- | --- | --- |
| 1 | `bamboo_forest_of_the_lost` | 迷途竹林 (Bamboo Forest of the Lost) | 迷途竹林 | — | 原版 | 主区域、竹林深处、竹林隐居小屋 |
| 2 | `beast_path` | 兽道 (Beast Path) | 兽道 | — | 原版 | 主区域、夜雀的红灯笼屋台 |
| 3 | `eientei` | 永远亭 (Eientei) | 永远亭 | — | 原版 | 主区域、蓬莱药局诊疗室与药膳房、铃仙的侍从居室、八意永琳的私人书斋与秘药库、蓬莱山辉夜的深闺奥座敷、永远亭客卿居室 |
| 4 | `hakugyokurou` | 冥界·白玉楼 (Hakugyokurou) | 冥界·白玉楼 | — | 原版 | 主区域、白玉楼枯山水庭院与樱庭、白玉楼本殿回廊与厨房、妖梦的侍从居室、幽幽子的本殿私室、西行妖古树下、白玉楼客卿居室 |
| 5 | `hakurei_shrine` | 博丽神社 (Hakurei Shrine) | 博丽神社 | — | 原版 | 主区域、巫女后堂起居室、神社偏院厢房 |
| 6 | `human_village` | 人间之里 (Human Village) | 人间之里 | — | 原版 | 主区域、寺子屋、寺子屋后堂书斋、竹叶旅笼(客栈)、旅笼客房、万屋杂货农具铺、鹤屋吴服店(裁缝)、雀桥团子茶屋与食堂、村口豆腐坊、村长宅邸、村中露天集市、村中汤屋、村中汤屋·贷切私汤、村中汤屋·大众浴池 |
| 7 | `kourindou` | 香霖堂 (Kourindou) | 香霖堂 | 是 | 原版 | 主区域、香霖堂店内 |
| 8 | `magic_forest` | 魔法之森 (Forest of Magic) | 魔法之森 | — | 原版 | 主区域、林间空地的奇怪木屋、雾雨魔法店、玛格特洛依德邸 |
| 9 | `mayohiga` | 迷途之家 (Mayohiga) | 迷途之家 | — | 原版 | 主区域、橙的遮风旧屋与冬日被炉、艮之境·古宅客堂与膳房、八云蓝的式神居室、八云紫的方格天顶寝殿、八云古宅客卿房 |
| 10 | `misty_lake` | 雾之湖畔 (Misty Lake) | 雾之湖畔 | — | 原版 | 主区域、琪露诺的小冰屋、废弃洋馆 |
| 11 | `nameless_hill` | 无名之丘 (Nameless Hill) | 无名之丘 | — | 原版 | 主区域、铃兰剧毒花海深处、荒草土坡与旧物角落 |
| 12 | `road_of_reconsideration` | 再思之道 (Road of Reconsideration) | 再思之道 | — | 原版 | 主区域、无缘冢·紫樱花海与外界漂流废墟 |
| 13 | `sanzu_river` | 三途河畔 (Sanzu River) | 三途河畔 | — | 原版 | 主区域、赛之河原·鹅卵石浅滩、彼岸花原与是非曲直厅外庭、小町的渡口木屋、映姬的彼岸静室、是非曲直厅大殿 |
| 14 | `scarlet_devil_mansion_gate` | 红魔馆正门 (Scarlet Devil Mansion Gate) | 红魔馆正门 | — | 原版 | 主区域、红魔馆前庭花园 |
| 15 | `scarlet_devil_mansion_interior` | 红魔馆内部 (Scarlet Devil Mansion Interior) | 红魔馆内部 | 是 | 原版 | 主区域、一楼大厅与厨房、地下大图书馆、二楼红毯长廊、咲夜的侍从室、美铃的休息室、蕾米莉亚的馆主私室、红魔馆二楼客房、禁忌地下室 |
| 16 | `sunflower_field` | 太阳花田 (Garden of the Sun) | 太阳花田 | — | 原版 | 主区域、花田深处的洋馆 |
| 17 | `youkai_mountain` | 妖怪之山 (Youkai Mountain) | 妖怪之山 | — | 原版 | 主区域、中腹·大蛤蟆之池与河童溪流、五合目·森林界线与九天瀑布警戒区、文文的山腰取材室、山麓秘汤野温泉 |
| 18 | `chireiden` | 地灵殿（地底） | 地灵殿（地底） | — | 地图 MOD | 主区域 |
| 19 | `moriya_ex` | 洩矢之国 (Ex Land of Mori) | 洩矢之国 | — | 地图 MOD | 主区域 |
| 20 | `moriya_sando` | 守矢神社·参道 (Moriya Sando) | 守矢神社·参道 | — | 地图 MOD | 主区域 |
| 21 | `moriya_shrine` | 守矢神社 (Moriya Shrine) | 守矢神社 | — | 地图 MOD | 主区域 |
| 22 | `moriya_waterfall` | 九天瀑布 (Nine Heavens Falls) | 九天瀑布 | — | 地图 MOD | 主区域 |
| 23 | `old_hell_street` | 旧地狱·街道 | 旧地狱·街道 | — | 地图 MOD | 主区域 |
| 24 | `suzunaan` | 铃奈庵 | 铃奈庵 | — | 地图 MOD | 主区域 |
| 25 | `underground_cave` | 地底·风穴入口 | 地底·风穴入口 | — | 地图 MOD | 主区域 |
| 26 | `scene_096d6n` | 朱鹭子的栖息处 | 朱鹭子的栖息处 | — | 地图 MOD | 主区域 |
| 27 | `kasen_palace` | 华扇宫 | 华扇宫 | — | KasenPalace | 主区域 |
| 28 | `thwiki_aqshouse` | 稗田邸 | 稗田邸 | — | THWikiAtlas | 主区域 |
| 29 | `thwiki_blazing_ruins` | 灼热地狱遗址 | 灼热地狱遗址 | — | THWikiAtlas | 主区域 |
| 30 | `thwiki_blowhole` | 幻想风穴 | 幻想风穴 | — | THWikiAtlas | 主区域 |
| 31 | `thwiki_chireipalace` | 地灵殿 | 地灵殿 | — | THWikiAtlas | 主区域 |
| 32 | `thwiki_deep_road` | 地狱的深道 | 地狱的深道 | — | THWikiAtlas | 主区域 |
| 33 | `thwiki_frogpool` | 大蛤蟆之池 | 大蛤蟆之池 | — | THWikiAtlas | 主区域 |
| 34 | `thwiki_kappasmarket` | 河童市场 | 河童市场 | — | THWikiAtlas | 主区域 |
| 35 | `thwiki_nitunting` | 鲵吞亭 | 鲵吞亭 | — | THWikiAtlas | 主区域 |
| 36 | `thwiki_oldhell` | 旧地狱 | 旧地狱 | — | THWikiAtlas | 主区域 |
| 37 | `thwiki_reactor` | 核融合控制中心 | 核融合控制中心 | — | THWikiAtlas | 主区域 |
| 38 | `thwiki_ropeway` | 索道 | 索道 | — | THWikiAtlas | 主区域 |
| 39 | `thwiki_ryuujin` | 龙神像 | 龙神像 | — | THWikiAtlas | 主区域 |
| 40 | `thwiki_scripturehall` | 被遗弃的经堂 | 被遗弃的经堂 | — | THWikiAtlas | 主区域 |
| 41 | `thwiki_setdownpool` | 置行堀 | 置行堀 | — | THWikiAtlas | 主区域 |
| 42 | `thwiki_suzunaan` | 铃奈庵 | 铃奈庵 | — | THWikiAtlas | 主区域 |
| 43 | `thwiki_temple` | 命莲寺 | 命莲寺 | — | THWikiAtlas | 主区域 |
| 44 | `thwiki_temple_graveyard` | 命莲寺墓地 | 命莲寺墓地 | — | THWikiAtlas | 主区域 |
| 45 | `thwiki_user_9edd3ea7c129a41e` | 浅间净秽山 | 浅间净秽山 | — | THWikiAtlas | 主区域 |
| 46 | `thwiki_valley` | 玄武涧 | 玄武涧 | — | THWikiAtlas | 主区域 |

补充：本表 46 个节点包含 THWikiAtlas 的 19 个地标节点（`thwiki_*`），它们只有 `主区域`，没有 `sub_areas_and_routing`。不能仅凭 `thwiki_*` 前缀断言它们不可到达；本次只验证了它们有 node/主区域，实际可达性以游戏移动与 `known_locations` 为准。

### 1.2 场地卡里定义的子区域标签（`sub_areas_and_routing`）

以下标签来自场地卡原文括号前的名称，用于核对“卡面写了哪些场所”；与 §1.1 的 `valid_sub_spots` 不一定一一对应（`valid_sub_spots` 是引擎实际接受的 `current_sub_spot` 值）。

| node_id | 场地卡子区域标签 |
| --- | --- |
| `eientei` | 主区域·永远亭正门与捣药中庭（因幡帝辖区）、蓬莱药局诊疗室与药膳房（八意永琳 & 铃仙工作区）、铃仙的侍从居室（铃仙私人区）、八意永琳的私人书斋与秘药库（永琳私人区）、蓬莱山辉夜的深闺奥座敷（辉夜私人区） |
| `hakugyokurou` | 主区域·白玉楼山门与漫长石阶、白玉楼枯山水庭院与樱庭（对外开放区）、白玉楼本殿回廊与厨房（幽幽子 & 妖梦日常区）、妖梦的侍从居室（私人区域）、幽幽子的本殿私室（私人区域）、西行妖古树下（核心秘境禁区） |
| `mayohiga` | 主区域·红鸟居与荒村猫乐园（橙辖区）、橙的遮风旧屋与冬日被炉（橙私人区）、艮之境·古宅客堂与膳房（八云蓝辖区·需许可进入）、八云蓝的式神居室（蓝私人区）、八云紫的方格天顶寝殿（最高禁区） |
| `nameless_hill` | 主区域·丘麓荒径与外围花畔（安全缓冲带）、铃兰剧毒花海深处（高危毒区·梅蒂欣主场）、荒草土坡与旧物角落（梅蒂欣秘密基地） |
| `road_of_reconsideration` | 主区域·彼岸花铺就的再思之道、无缘冢·紫樱花海与外界漂流废墟（高危探索区） |
| `sanzu_river` | 主区域·中有之道与三途河渡口（小町常驻区）、赛之河原·鹅卵石浅滩、彼岸花原与是非曲直厅外庭（里层区域·映姬常驻区·需渡河进入） |
| `scarlet_devil_mansion_interior` | 一楼魔法阵大厅、西式大宴会厅与厨房（咲夜辖区）、二楼旋转楼梯、休息阁楼与馆主室（蕾米莉亚辖区）、地下迷宫·大图书馆（帕秋莉 & 小恶魔辖区）、地下最深处·芙兰朵露房间（最高禁区） |
| `youkai_mountain` | 主区域·山麓树海与玄武涧溪谷、中腹·大蛤蟆之池与河童溪流、山背小径·通往中有之道、五合目·森林界线与九天瀑布警戒区（禁区） |
| `chireiden` | 地灵殿·大厅、地灵殿·觉的书斋、地灵殿·恋的房间、地灵殿·灼热地狱遗址、地灵殿·核融合炉 |
| `old_hell_street` | 鬼之酒馆 |
| `suzunaan` | 店内、里间 |
| `kasen_palace` | 门前·石阶与竹篱、正殿·待客室、仙界庭院、药室 |

补充：`human_village`、`hakurei_shrine`、`kourindou`、`magic_forest`、`misty_lake`、`beast_path`、`sunflower_field` 等卡没有 `sub_areas_and_routing`，它们的场所名全部来自 §1.1 的 `valid_sub_spots`。

### 1.3 私宅、旅店、各地借宿房间的精确 `current_node` / `current_sub_spot`

| 场景 | `current_node` | `current_sub_spot` 精确值 | 证据/触发 |
| --- | --- | --- | --- |
| 自购私宅（`house_level = 1`） | `human_village` | `我的私宅院落` | `ScheduleManager.house_level=1` 时 `get_valid_sub_spots_for_node("human_village")` |
| 自购私宅（`house_level = 2`） | `human_village` | `我的私宅院落`、`私宅主卧`、`私宅厨房`、`私宅客用厢房`、`私宅偏房`、`私宅长子房`、`私宅次子房` | 同上；2 级解锁主卧/厨房/客用厢房/偏房与孩子房 |
| 自购私宅（`house_level = 3`） | `human_village` | 上面的全部 + `私宅茶室与书阁`、`私宅汤池` | 同上；3 级再解锁茶室书阁与私汤 |
| 任意位置私宅 MOD | `custom_room_bgs["__estate_node"]` 的值（任意 node_id） | `我的私宅院落` 或 `私宅主卧` / `私宅厨房` / `私宅客用厢房` / `私宅偏房` / `私宅茶室与书阁` / `私宅汤池` | `estate_game_state.gd` 的 `ESTATE_COURT` / `ESTATE_ROOMS`；等级存 `custom_room_bgs["__estate_level"]`，并镜像到 `ScheduleManager.house_level` |
| 旅店住宿（旅笼） | `human_village` | `旅笼客房` | `get_valid_sub_spots_for_node("human_village")`；租住时 `inn_rent_until` 记录到期；`inn_locker` 是 10 格寄存柜字典，不是地点 |
| 红魔馆借宿 | `scarlet_devil_mansion_interior` | `红魔馆二楼客房` | `get_valid_sub_spots_for_node("scarlet_devil_mansion_interior")` |
| 永远亭客卿居室 | `eientei` | `永远亭客卿居室` | `get_valid_sub_spots_for_node("eientei")` |
| 白玉楼客卿居室 | `hakugyokurou` | `白玉楼客卿居室` | `get_valid_sub_spots_for_node("hakugyokurou")` |
| 八云古宅客卿房 | `mayohiga` | `八云古宅客卿房` | `get_valid_sub_spots_for_node("mayohiga")` |
| 神社偏院厢房 | `hakurei_shrine` | `神社偏院厢房` | `get_valid_sub_spots_for_node("hakurei_shrine")` |
| 华扇宫正殿（MOD） | `kasen_palace` | `华扇宫正殿` | `KasenPalace.gd` 的 `_toggle_room()` 直接 `set("current_sub_spot", ...)`；`get_valid_sub_spots_for_node("kasen_palace")` 只给 `主区域` |

补充：
- `house_level` 的运行期真实宿主是 `ScheduleManager.house_level`（`GameState.get("house_level")` 在运行期为 `null`；存档里的 `house_level` 是镜像）。
- `inn_locker` 在运行期 `GameState.get("inn_locker")` 为 `null`；它只出现在存档 JSON 中，是“旅笼 10 格临时寄存柜”的物品字典，不影响 `current_node` / `current_sub_spot`。
- 任意位置私宅 MOD 启用时，人间之里的原版私宅入口会被移走（互斥）；此时 `human_village` 的 `valid_sub_spots` 会剔除 `我的私宅院落` / `私宅*`，并把这组房间搬到 `__estate_node` 对应节点。

### 1.4 `current_sub_spot` 在换图时是否清空

实测（独立临时存档）：

| 操作前 | 结算字段 | 操作后 `current_node` | 操作后 `current_sub_spot` |
| --- | --- | --- | --- |
| `human_village` / `旅笼客房` | `force_move_to = "misty_lake"` | `misty_lake` | `""` |
| `human_village` / `旅笼客房` | `voluntary_move_to = "misty_lake"` | `misty_lake` | `""` |

结论：`current_sub_spot` 是 String（默认 `""`）；在上述已测的两种跨节点移动（`force_move_to` / `voluntary_move_to`，且目标只给大节点、未指定目标子场景）时，引擎会自动清空，不保留旧值；`KasenPalace.gd` 的手动 `_move()` 也显式 `set("current_sub_spot", "")`。相反，读档会保留存档中的 `current_sub_spot`（实测把 `旅笼客房` 存档读回后仍为 `旅笼客房`）。

`update_sub_spot_to`（String / null）的语义（`system_output_schema_th06.json` 的 `update_sub_spot_rule`）：`null` 表示本回合不切子场景（仅口头提及、未实际走过去/进门时必须保持 `null`）；非空字符串是一个“切到该子场景”的请求，引擎按该节点的有效 `valid_sub_spots` 解析，不是任意字符串都会原样写入。原生 schema 示例：`magic_forest` 的 `雾雨魔法店`（魔法店）、`hakurei_shrine` 的 `巫女后堂起居室`（神社居室）、`bamboo_forest_of_the_lost` 的 `竹林隐居小屋`（妹红隐居小屋）；跨图到 `human_village` 的示例是 `寺子屋`。`'主区域'` 表示明确退回该大节点的主区域/外景；`华扇宫正殿` 是 KasenPalace MOD 按钮直接设置的值，不是原生 schema 示例。换图后引擎另行置 `""`，所以代码里 `""` 和 `'主区域'` 都应该按“无具体子场景”处理。

### 1.5 给 v1.1 三态（室外/室内/私室）的落地建议

1. **框架显式室内兜底**：只把 `kourindou`、`scarlet_devil_mansion_interior` 作为“框架显式整体室内节点”；`—` 的节点不代表室外，仍先按 `current_sub_spot` 判定。
2. **子地点关键字**：优先按 §1.1 的精确 `valid_sub_spots` 建显式表；`主区域` 在大节点中通常是室外/公共区（`kourindou`、`scarlet_devil_mansion_interior` 的 `主区域` 例外，算室内主区）。
3. **私室/私人空间候选**（按场地卡描述与名称，建议逐项进表而不是只靠关键词）：
   - `hakurei_shrine`：`巫女后堂起居室`、`神社偏院厢房`
   - `human_village`：`旅笼客房`；私宅的 `我的私宅院落`、`私宅主卧`、`私宅客用厢房`、`私宅偏房`、`私宅长子房`、`私宅次子房`、`私宅茶室与书阁`、`私宅汤池`
   - `eientei`：`铃仙的侍从居室`、`八意永琳的私人书斋与秘药库`、`蓬莱山辉夜的深闺奥座敷`、`永远亭客卿居室`
   - `hakugyokurou`：`妖梦的侍从居室`、`幽幽子的本殿私室`、`白玉楼客卿居室`
   - `mayohiga`：`橙的遮风旧屋与冬日被炉`、`八云蓝的式神居室`、`八云紫的方格天顶寝殿`、`八云古宅客卿房`
   - `scarlet_devil_mansion_interior`：`咲夜的侍从室`、`美铃的休息室`、`蕾米莉亚的馆主私室`、`红魔馆二楼客房`、`禁忌地下室`
   - `sanzu_river`：`小町的渡口木屋`、`映姬的彼岸静室`
   - `youkai_mountain`：`文文的山腰取材室`
   - `bamboo_forest_of_the_lost`：`竹林隐居小屋`
   - `magic_forest`：`雾雨魔法店`、`玛格特洛依德邸`、`林间空地的奇怪木屋`
   - `misty_lake`：`琪露诺的小冰屋`、`废弃洋馆`
   - `sunflower_field`：`花田深处的洋馆`
   - `nameless_hill`：`荒草土坡与旧物角落`
   - `kasen_palace`：`华扇宫正殿` 是室内待客区（半公开），**不算私室**；本 MOD 只有 `主区域` 与 `华扇宫正殿` 两个可切换状态。
4. **当前 `world.gd` 的 `private_scene()` 关键字偏窄**：只含 `私室/卧室/寝室/闺房/寝殿`，会漏掉 `私宅主卧`、`咲夜的侍从室`、`铃仙的侍从居室`、`红魔馆二楼客房`、`旅笼客房`、`永远亭客卿居室`、`神社偏院厢房` 等；v1.1 建议用上述显式表，关键词只作兜底。

## 2. 69 名角色配置与运行时 `CardDB.characters` 对账

### 2.1 数量

| 来源 | 数量 |
| --- | ---: |
| `user://mods/gensokyo_director_characters.json` 的 `characters` | 69 |
| `CardDB.characters`（启动预载完成、全部 MOD 资源已扫描） | 69 |
| `CardDB.characters`（MOD 初始化后、`character_created=false` 的未建角快照） | 62 |

### 2.2 全部 69 名命中角色（`char_id | 中文名 | bind_node`）

| # | char_id | 中文名 | bind_node |
| ---: | --- | --- | --- |
| 1 | `char_reimu_th06` | 博丽灵梦 | hakurei_shrine |
| 2 | `char_marisa_th06` | 雾雨魔理沙 | magic_forest |
| 3 | `char_rumia_th06` | 露米娅 | beast_path |
| 4 | `char_daiyousei_th06` | 大妖精 | misty_lake |
| 5 | `char_cirno_th06` | 琪露诺 | misty_lake |
| 6 | `char_meiling_th06` | 红美铃 | scarlet_devil_mansion_gate |
| 7 | `char_koakuma_th06` | 小恶魔 | scarlet_devil_mansion_interior |
| 8 | `char_patchouli_th06` | 帕秋莉·诺蕾姬 | scarlet_devil_mansion_interior |
| 9 | `char_sakuya_th06` | 十六夜咲夜 | scarlet_devil_mansion_interior |
| 10 | `char_remilia_th06` | 蕾米莉亚·斯卡蕾特 | scarlet_devil_mansion_interior |
| 11 | `char_flandre_th06` | 芙兰朵露·斯卡蕾特 | scarlet_devil_mansion_interior |
| 12 | `char_letty_th07` | 蕾蒂·霍瓦特洛克 | misty_lake |
| 13 | `char_chen_th07` | 橙 | mayohiga |
| 14 | `char_alice_th07` | 爱丽丝·玛格特洛依德 | magic_forest |
| 15 | `char_lily_th07` | 莉莉霍瓦特 | youkai_mountain |
| 16 | `char_lunasa_th07` | 露娜萨·普莉兹姆利巴 | misty_lake |
| 17 | `char_merlin_th07` | 梅露兰·普莉兹姆利巴 | misty_lake |
| 18 | `char_lyrica_th07` | 莉莉卡·普莉兹姆利巴 | misty_lake |
| 19 | `char_youmu_th07` | 魂魄妖梦 | hakugyokurou |
| 20 | `char_yuyuko_th07` | 西行寺幽幽子 | hakugyokurou |
| 21 | `char_ran_th07` | 八云蓝 | mayohiga |
| 22 | `char_yukari_th07` | 八云紫 | mayohiga |
| 23 | `char_suika_th075` | 伊吹萃香 | hakurei_shrine |
| 24 | `char_wriggle_th08` | 莉格露·奈特巴格 | sunflower_field |
| 25 | `char_mystia_th08` | 米斯蒂娅·萝蕾拉 | beast_path |
| 26 | `char_keine_th06` | 上白泽慧音 | human_village |
| 27 | `char_tewi_th08` | 因幡帝 | eientei |
| 28 | `char_reisen_th08` | 铃仙·优昙华院·因幡 | eientei |
| 29 | `char_eirin_th08` | 八意永琳 | eientei |
| 30 | `char_kaguya_th08` | 蓬莱山辉夜 | eientei |
| 31 | `char_mokou_th06` | 藤原妹红 | bamboo_forest_of_the_lost |
| 32 | `char_aya_th09` | 射命丸文 | youkai_mountain |
| 33 | `char_medicine_th09` | 梅蒂欣·梅兰可莉 | nameless_hill |
| 34 | `char_yuuka_th06` | 风见幽香 | sunflower_field |
| 35 | `char_komachi_th09` | 小野塚小町 | sanzu_river |
| 36 | `char_eiki_th09` | 四季映姬 | sanzu_river |
| 37 | `char_rinnosuke_th06` | 森近霖之助 | kourindou |
| 38 | `char_015gjv` | 犬走椛 | youkai_mountain |
| 39 | `char_akyuu` | 稗田阿求 | suzunaan |
| 40 | `char_kosuzu` | 本居小铃 | suzunaan |
| 41 | `char_kasen` | 茨木华扇 | kasen_palace |
| 42 | `char_nitori_th09` | 河城荷取 | youkai_mountain |
| 43 | `char_sanae_x1` | 东风谷早苗 | moriya_sando |
| 44 | `char_kanako_x1` | 八坂神奈子 | moriya_shrine |
| 45 | `char_suwako_th10` | 泄矢诹访子 | moriya_ex |
| 46 | `char_shizuha_th10` | 秋静叶 | youkai_mountain |
| 47 | `char_minoriko_th10` | 秋穰子 | youkai_mountain |
| 48 | `char_hina_th10` | 键山雏 | youkai_mountain |
| 49 | `char_kagerou_th14` | 今泉影狼 | bamboo_forest_of_the_lost |
| 50 | `char_kisume_th11` | 琪斯美 | underground_cave |
| 51 | `char_yamame_th11` | 黑谷山女 | underground_cave |
| 52 | `char_parsee_th11` | 水桥帕露西 | old_hell_street |
| 53 | `char_yuugi_th11` | 星熊勇仪 | old_hell_street |
| 54 | `char_satori_th11` | 古明地觉 | chireiden |
| 55 | `char_rin_th11` | 火焰猫燐 | chireiden |
| 56 | `char_utsuho_th11` | 灵乌路空 | chireiden |
| 57 | `char_koishi_th11` | 古明地恋 | chireiden |
| 58 | `char_renko` | 宇佐见莲子 | human_village |
| 59 | `char_merry` | 玛艾露贝莉·赫恩（梅莉） | human_village |
| 60 | `char_n7k3uj` | 朱鹭子 | kourindou |
| 61 | `char_th16_narumi` | 矢田寺成美 | magic_forest |
| 62 | `char_th16_aunn` | 高丽野阿吽 | hakurei_shrine |
| 63 | `char_th16_eternity` | 爱塔妮缇·拉尔瓦 | misty_lake |
| 64 | `char_th16_nemuno` | 坂田合欢 | youkai_mountain |
| 65 | `char_th16_okina` | 摩多罗隐岐奈 | th16_backdoor |
| 66 | `char_th16_mai` | 丁礼田舞 | th16_backdoor |
| 67 | `char_th16_satono` | 尔子田里乃 | th16_backdoor |
| 68 | `char_8ais86` | 雾雨魔理沙 | — |
| 69 | `char_u4xul0` | 森近霖之助 | — |

### 2.3 差异项

- 配置 vs 启动预载完成 `CardDB.characters`：配置 69、运行时 69；配置有而运行时有缺：无；运行时有而配置漏掉：无。
- 配置 vs MOD 初始化后的未建角快照（`character_created=false`）：运行时 62；配置有而运行时有缺：char_th16_aunn、char_th16_eternity、char_th16_mai、char_th16_narumi、char_th16_nemuno、char_th16_okina、char_th16_satono。
- 这 7 个差异项都是 `char_th16_*`，不是配置漏写：启动时 `CardDB` 先按 `user://mods/characters` 全量装载 69 张；TH16Incident 的 `_th16_sync_cards()` 在初始化后按 `enabled` / 剧情 stage / 地点决定保留谁，未建角快照下这 7 张全部被收起。源码里 `char_th16_nemuno` 仅在 `enabled=true` 时无条件 wanted，本快照不是“所有无剧情进度游玩状态”的普适结论；实际操作时应以当前 `CardDB.characters` 为准。
- 源码还会在特定 stage/地点动态生成 `char_th16_fairy_wave`（不属于 69 配置），配置没有覆盖它；v1.1 的 agenda 池应在抽选时实时检查 `CardDB.characters.has(cid)`，不能只信静态配置。
- `char_th16_okina` / `char_th16_mai` / `char_th16_satono` 的 `bind_node` 是 `th16_backdoor`，该节点只有在 TH16 开启后户之国时才会注册，不计入本次 46 个 `CardDB.locations` 快照；v1.1 的 agenda 池遇到这些角色时应允许 `bind_node` 找不到对应 `CardDB.locations`。

## 3. `roam_plan` 运行时读取接口

### 3.1 真实宿主与空值形态

| 读取对象 | 运行期结果 | 说明 |
| --- | --- | --- |
| `ScheduleManager.daily_roam_plan` | Dictionary，键为 `char_id`，值为 `Array[Dictionary]` | **v1.1 应读这个**；当前日的游荡计划活数据 |
| `ScheduleManager.tomorrow_roam_plan` | Dictionary，无计划时为 `{}` | 次日计划 |
| `GameState.get("roam_plan")` | `null`（启动、运行、读档后均实测为 `null`） | 不是活字段；不要读 |
| 存档 JSON 顶层 `roam_plan` | Dictionary | `daily_roam_plan` 的持久化镜像；键和值形状与活数据一致 |

- 某角色没有计划：`daily_roam_plan` 中**没有该 `char_id` 键**（不是空数组）。
- 全天没有任何计划：`daily_roam_plan == {}`；`tomorrow_roam_plan == {}`。
- 当前无人在某节点：`daily_roam_plan` 没有按节点建的索引；遍历所有角色的数组，筛 `node == target` 且 `start <= time_mins < end`。**没有命中只表示没有该节点的游荡安排，不表示无人实际在场**；实际在场仍要结合 `ScheduleManager.scene_presence_overrides` / `GameState.active_portraits` 等判据。
- `load_from_slot()` 后实测：`ScheduleManager.daily_roam_plan` 由存档 `roam_plan` 恢复；`GameState.get("roam_plan")` 仍为 `null`。

### 3.2 单条记录的精确键名与值类型

| 键 | 类型 | 说明 |
| --- | --- | --- |
| `node` | String | 目标大节点 `node_id` |
| `start` | int / number | 开始时刻，分钟，0~1439，与 `time_mins` 同口径；现场生成通常为 `int`，读档 JSON 里可能为整数值的 `float` |
| `end` | int / number | 结束时刻，分钟，0~1439；现场生成通常为 `int`，读档 JSON 里可能为整数值的 `float` |
| `reason` | String（可选） | 计划原因文本；不是每条都有 |
| `secret_cat` | bool（可选） | 实测在咲夜的某个计划记录中出现，属于可选业务标记 |

补充：存档镜像的部分记录还会带 `sub_spot`(String)、`target_day`(int)、`booked_day`(int)、`is_player_date`(bool)、`met_player`(bool)、`concluded`(bool)、`from_story`(bool)、`reminded_30m`(bool)、`seal_day`(int)、`stood_up_settled`(bool)；这些是玩家约定/未来行程的记录字段，`daily_roam_plan` 的普通游荡记录通常只有 `node` / `start` / `end` / 可选 `reason`。v1.1 顺路加权只读 `node`、`start`、`end`，其余键当作可选忽略。

### 3.3 样本（脱敏）

```json
{
  "char_example": [
    {
      "node": "human_village",
      "start": 810,
      "end": 990
    }
  ]
}
```

## 4. 季节与流言

### 4.1 季节

- 精确字段：`GameState.SEASONS` = `["盛夏", "深秋", "寒冬", "早春"]`（`GameState.get("SEASONS")` 实测返回该数组）。
- 没有 `GameState.season`、`GameState.season_idx` 可读字段（两者实测为 `null`）；也没有 `get_season()` / `get_season_name()` 方法。
- 季节不是独立存档字段，按 `day` 推算；公式为 `SEASONS[int((day - 1) / 30) % 4]`（整除/floor）。
- 同一天内还可用 `GameState.get_time_string()` 直接拿游戏自己的显示：返回格式 `%s·第%d日(总第%d天) %02d:%02d [%s]`，其中第一个 `%s` 是季节，`第%d日` 是季内日（1~30），`总第%d天` 是 `day`，最后 `%s` 是 current_weather。
- 实测映射：day 1→盛夏·第1日，day 30→盛夏·第30日，day 31→深秋·第1日，day 60→深秋·第30日，day 61→寒冬·第1日，day 90→寒冬·第30日，day 91→早春·第1日，day 120→早春·第30日，day 121→盛夏·第1日。

### 4.2 流言

- 运行时列表：`ScheduleManager.active_rumors`，类型 `Array[Dictionary]`；空时为 `[]`。
- `GameState.get("rumors")` 在启动、运行、读档后均实测为 `null`；不要从 `GameState` 读。
- 存档 JSON 顶层有 `rumors` 键（Array）；`load_from_slot()` 会把它恢复进 `ScheduleManager.active_rumors`，所以存档 `rumors` 是持久化镜像。
- 每条流言对象的运行时键集（`spawn_rumor` 实测新增）：`topic`(String)、`source`(String)、`holders`(Dictionary[char_id → int])、`day`(int/float)；`discussed_by`(Array[String]) 是**运行时可选**字段：一次创建并传播后的样本有它，一次存档→读回样本没有；不能据此断言保存器总会删除它。
- 存档镜像里的每条流言键集更窄：`topic`、`source`、`holders`、`day`；`discussed_by` 是运行时临时传播状态，存档不保存。
- 原生追加方法：`ScheduleManager.create_rumor(topic: String, witnesses: Array[String], from_player: bool)`；读取则用 `ScheduleManager.active_rumors`，不要读 `GameState.rumors`。

## 5. 证据与边界

- 本报告结论来自：游戏内嵌 PCK 的 `data/locations/*.json` 静态导出、Godot 4.7.2 headless 独立临时 `user://` 的运行时探针、以及真实存档的只读 JSON 统计（仅计数/字段/模式，不摘录正文）。
- 有两条环境事实需要如实分开说：① 绝大多数探针运行在独立临时 `user://`（`gsprobe_20261211`），不读写真实 `user://mods`；② 有一次早期 `--main-pack` 启动未先隔离 `user://`，可能读取真实用户目录并留下运行日志，之后也观察到真实用户目录有文件时间变化但归因未明。可确认真实 `save_slot_0.json` 的 mtime 未变（14:04:49），未发现该存档被探针写入，但不能据此宣称真实用户目录全程零写入；本报告不把该早期运行的读取结果当作唯一证据。
- `get_location_display_name` 的未解锁返回值依赖 `known_locations` / 剧情解锁状态；本报告的“已解锁”列是调用 `GameState.unlock_location(node_id)` 后的实测值。
- `CardDB.locations` 包含 THWikiAtlas 地标节点；不能仅凭 `thwiki_*` 前缀断言其不可到达。v1.1 若只处理 `current_node` 的实际移动结果，仍建议以 `known_locations` / 可到达图过滤，但不要把这 19 个节点直接归类为“不可走居所”。
- `roam_plan` 的存档镜像在旧档中可能出现额外的玩家约定字段；v1.1 只读 `node`/`start`/`end` 可避免版本差异。

