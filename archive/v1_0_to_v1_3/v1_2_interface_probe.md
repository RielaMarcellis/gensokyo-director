# T0-1 v1.2 实机只读接口探针报告

- 日期：2026-12-12
- 任务：T0-1 v1.2 实机只读接口探针（探项 A/B/C/D）
- 方式：Godot 4.7.2 `--headless`，游戏 EXE V1.2.4 + 当前已装 34 个 MOD；独立临时 `user://` 目录，未读取真实存档，未修改真实 `user://mods` 或游戏本体文件（仅只读复制运行所需 MOD 到临时目录）。
- 隐私：本报告只保留 `res://` / `user://` 相对路径、字段名、类型、枚举与脱敏结构样本；不含真实存档剧情、角色剧透、本机绝对路径或用户名。
- 状态：**OK（附前置条件）**。A 的三接口在当前实机由「创作接口更新_幻想乡动态异变录MOD_v0.4测试版」热挂载到 `GameState`；**纯本体不存在**这三接口。若该 MOD 未启用，A 应视为 BLOCKED。

## 0. 结论总表

| 探项 | 状态 | 一句话结论 |
| :--- | :--- | :--- |
| A 本体异变三接口 | **已验（当前实机）/ 纯本体不存在** | 宿主是 `GameState`（由动态异变录 v0.4 热挂载），不是 `IncidentManager`；默认返回 `false / 0 / 空 current 字典` |
| B `ScheduleManager.active_rumors` | **已验** | `Array`，默认 `[]`；单条键为 `topic/source/holders/day`，**无 `id` / `rumor_id`** |
| C 角色 5 类异常状态 | **已验（部分）/ 不存在** | 生病、异变黑幕、行程有现成字段；自由受限、极端冲突无统一字段，不能假设存在 |
| D `card_tastes.json` | **已验** | 运行态路径 `res://mods/data/card_tastes.json`，`FileAccess.open` 只读可用；口味列 `likes/dislikes`，酒水列 `drinks` |

### 证据代号

- **R1**：T0-1 运行态探针，2026-12-12，游戏 EXE V1.2.4 `--headless`，独立临时 `user://`，34 个 MOD 全部挂载，`IncidentMod v0.4` 已热挂载 `GameState`；探针脚本用后即删。
- **S1**：`research/_local_refs/mods-src/创作接口更新_幻想乡动态异变录MOD_v0.4测试版/mods/incident_game_state.gd`
- **S2**：`research/_local_refs/mods-src/创作接口更新_幻想乡动态异变录MOD_v0.4测试版/mods/autoloads/IncidentModUI.gd`
- **S3**：`research/_local_refs/mods-src/幻想美食纪行/mods/scripts/cook_panel.gd`
- **S4**：`research/_local_refs/mods-src/多用途车万小帮手_v1.3.0_纯净脱钩版/mods/gm/features/peek.gd`、`profile.gd`
- **S5**：`research/v1_1_location_and_roster_probe.md` §3、§4.2
- **S6**：`mods/gensokyo_director/world.gd`
- **S7**：`幻想美食纪行1.3.4.pck` 静态解析（PCK 内路径与 JSON 结构）

---

## A. 本体异变三接口

### A.1 宿主与前置条件

| 项 | 结论 | 证据 |
| :--- | :--- | :--- |
| 三接口宿主 | `GameState`（Autoload 节点） | R1：`GameState` 同时拥有三方法；根节点列表中没有 `IncidentManager` |
| 是否 `IncidentManager` | **不存在** | R1：根节点无 `IncidentManager`；S1 明确三方法定义在 `incident_game_state.gd` |
| 是否纯本体 | **纯本体不存在** | 基础 `game_state.gdc` 字符串表仅有 `active_incident` / `resolve_active_incident` / `last_incident_end_day`，无三方法名；当前实机由 `IncidentModUI` 将 `incident_game_state.gd` 热挂载到 `GameState`（S1:1；S2:209-241、280-302） |
| 前置 MOD | 「创作接口更新_幻想乡动态异变录MOD_v0.4测试版」 | R1 启动日志「已热挂载 GameState（基类: res://scripts/core/game_state.gd）」；S1:1 |
| 数据落盘 | `user://mods/incident_state.json`（MOD 自己的状态文件） | S1:3、S1:596-604 |
| 只读注意 | `get_incident_data()` 返回内部 `incident_data` 字典本身，不是副本 | S1:581-582；调用方必须只读，禁止改写返回字典 |

> Gate 0 风险：v1.2 若把这三接口当作「本体稳定接口」，必须把「动态异变录 v0.4 已启用」写进前置条件；否则应走 `不存在` 分支并降级为 `pending`。

### A.2 精确签名与默认返回值（R1 实测）

| 方法 | 签名 | 无异变默认返回 | 活跃时返回 |
| :--- | :--- | :--- | :--- |
| `is_incident_active` | `is_incident_active() -> bool` | `false` | `true` |
| `get_incident_stage` | `get_incident_stage() -> int` | `0` | `1 / 2 / 3`（进度 <40 / 40~84 / >=85；S1:658-666） |
| `get_incident_data` | `get_incident_data() -> Dictionary` | 完整 `incident_data` 字典，`active=false`、`current={}` | `current` 为 26 键字典，见 A.4 |

### A.3 `get_incident_data()` 顶层键与类型（R1 实测）

| 键 | 类型 | 说明 |
| :--- | :--- | :--- |
| `active` | `bool` | 无异变 `false` |
| `current` | `Dictionary` | 无异变 `{}`；活跃时 26 键，见 A.4 |
| `resolved_history` | `Array[Dictionary]` | 已结案历史；默认 `[]` |
| `unlocked_titles` | `Array[String]` | 默认 `[]` |
| `unlocked_scenarios` | `Array` | 默认 `[]`；元素为剧本 id 字符串 |
| `equipped_title` | `String` | 默认 `""` |
| `auto_trigger` | `bool` | 默认 `false` |
| `severity_penalty` | `bool` | 默认 `true` |
| `last_incident_day` | `float`（运行时） | 默认 `0.0`；源码初值为 `0`，经 JSON 读回后为 float |
| `last_tick_day` | `float`（运行时） | 同上 |
| `saved_weather` | `String` | 默认 `"☀️晴朗"` |
| `last_resolved_summary` | `Dictionary` | 默认 6 键；内容属存档态，本报告不展开 |
| `slot_snapshots` | `Dictionary` | 默认 22 键；内容属存档态，本报告不展开 |

脱敏默认结构样本：

```json
{
  "active": false,
  "current": {},
  "resolved_history": [],
  "unlocked_titles": [],
  "unlocked_scenarios": [],
  "equipped_title": "",
  "auto_trigger": false,
  "severity_penalty": true,
  "last_incident_day": 0.0,
  "last_tick_day": 0.0,
  "saved_weather": "☀️晴朗",
  "last_resolved_summary": { "... 6 keys ..." },
  "slot_snapshots": { "... 22 keys ..." }
}
```

### A.4 活跃时 `current` 的完整键与类型（R1 实测，临时异变启动后读取并已中止）

| 键 | 类型 | 键 | 类型 |
| :--- | :--- | :--- | :--- |
| `id` | `String` | `is_custom` | `bool` |
| `title` | `String` | `difficulty` | `String` |
| `weather` | `String` | `stance` | `String` |
| `faction_name` | `String` | `faction_chars` | `Array[String]` |
| `raider_ids` | `Array[String]` | `omen_rumor` | `String` |
| `summary` | `String` | `insider_brief` | `String` |
| `defender_brief` | `String` | `clues` | `Array[Dictionary]` |
| `culprit_id` | `String` | `culprit_node` | `String` |
| `culprit_sub` | `String` | `culprit_brief` | `String` |
| `partners` | `Array`（空样本；源码为 String id 列表） | `severity` | `int` |
| `extra_progress` | `int` | `start_day` | `int` |
| `reward_money` | `int` | `reward_exp` | `int` |
| `reward_title` | `String` | `reward_item` | `String` |

`clues[]` 单条键与类型（R1）：

| 键 | 类型 |
| :--- | :--- |
| `node` | `String` |
| `title` | `String` |
| `hint` | `String` |
| `reveal` | `String` |
| `insider_task` | `String` |
| `defender_task` | `String` |
| `found` | `bool` |

### A.5 与 SPEC v1.2 期望字段的差异（关键）

| SPEC 期望 | 实际可用 | 结论 |
| :--- | :--- | :--- |
| `active` | `is_incident_active()` / `incident_data.active` | **已验** |
| `id` | `incident_data.current.id`（String） | **已验，但在 `current` 内，不在顶层** |
| `stage` | `get_incident_stage()`（0~3） | **已验，是方法，不是数据键** |
| `culprit_ids` | `current.culprit_id`（String，单个）+ `faction_chars` / `raider_ids`（Array[String]） | **不存在 `culprit_ids`**；需改映射 |
| `related_regions` | `current.clues[].node`（String）+ `current.culprit_node`（String） | **不存在 `related_regions`**；需改映射 |
| `start_day` | `current.start_day`（int） | **已验** |
| `age_days` | 无字段；用 `GameState.day - current.start_day` 计算 | **不存在**；需计算 |

> 结论：SPEC 里 `{active, id, stage, culprit_ids, related_regions, age_days}` 不能原样读取。建议改为：
> `{active: bool, id: String, stage: int, culprit_id: String, related_nodes: Array[String], start_day: int, age_days: int}`，其中 `stage` 调方法、`related_nodes` 取 `clues[].node`、`age_days` 用当前天数减 `start_day`。

---

## B. `ScheduleManager.active_rumors`

### B.1 容器与默认值（R1 实测）

| 项 | 结论 | 证据 |
| :--- | :--- | :--- |
| 宿主 | `ScheduleManager.active_rumors` | R1：`ScheduleManager` 节点属性 |
| 容器类型 | `Array`（元素为 `Dictionary`） | R1：`type=Array`、空时 `[]` |
| 空默认值 | `[]` | R1 |
| 误读警告 | `GameState.get("rumors")` 为 `null`，不要读 `GameState.rumors` | S5 §4.2；R1 根节点属性无 `rumors` |
| 存档镜像 | 存档 JSON 的 `rumors` 是持久化镜像，不是运行时活数据 | S5 §4.2 |

### B.2 单条流言键与类型

| 键 | 类型 | 说明 |
| :--- | :--- | :--- |
| `topic` | `String` | 流言文本键（唯一可读的文本键） |
| `source` | `String` | 来源 |
| `holders` | `Dictionary` | v1.1 实测为 `char_id -> int` 持有度；本次空字典 |
| `day` | `int` | 产生天数；时间/天数键 |
| `discussed_by` | `Array[String]`（可选） | 传播后的运行时字段；v1.1 样本有、存档读回样本无；本次新建流言未出现 |

### B.3 唯一标识键

| 期望 | 结论 |
| :--- | :--- |
| `id` | **不存在** |
| `rumor_id` | **不存在** |
| 替代方案 | 用 `topic` + `day` + `source` 组合去重；不能假设有稳定唯一 id |

### B.4 写入方法（重要修正）

R1 实测签名：

```gdscript
ScheduleManager.create_rumor(topic: String, witnesses: PackedStringArray, from_player: bool = true) -> void
```

- `witnesses` 是 **`PackedStringArray`**，不是普通 `Array`。本次探针用普通 `Array` 调用时，数组保持 0 条；改用 `PackedStringArray` 后成功新增 1 条。
- 返回值为 `Nil`（void），不要依赖返回值判断成功；应检查 `active_rumors` 是否新增。
- 同一 `topic` 重复调用不会无限新增（本次第二次起保持 1 条），但这不是稳定唯一 id，只是文本去重表现。

> 对 v1.2 的影响：如果导演要注入/模拟流言，必须传 `PackedStringArray`；如果只是只读，按 `topic` + `day` 去重即可。

---

## C. 角色 5 类异常状态字段核查

> 范围：`GameState`、`ScheduleManager`、`CardDB`。`CardDB` 只含静态卡面数据，**不存在**角色运行时状态字段；以下状态字段均在 `GameState` / `ScheduleManager`。

### C.1 健康失能（生病、重伤、卧床、昏迷）

| 字段/方法 | 精确路径 | 类型 | 状态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| `sick_npcs` | `ScheduleManager.sick_npcs` | `Dictionary`；值 `int`（剩余天数） | **已验** | R1 字段存在；S4 `peek.gd:470-473` 用 `int(sick_npcs[cid]) > 0` 判病；`profile.gd:1110-1116` 显示「病中（还需 N 天）」 |
| `is_char_sick` | `ScheduleManager.is_char_sick(cid: String) -> bool` | `bool` | **已验** | R1 签名；样例返回 `false` |
| `sick_cooldown_until` | `ScheduleManager.sick_cooldown_until` | `Dictionary`（内部值类型未验，启动时为空） | **已验（字段）/ 内部类型未验** | R1；空字典，不猜内部结构 |
| `sick_visit_chars` | `ScheduleManager.sick_visit_chars` | `Array`（元素类型未验，启动时为空） | **已验（字段）/ 元素类型未验** | R1 |
| `player_ailment` | `GameState.player_ailment` | `Dictionary`（玩家专用，启动时为空） | **已验（玩家）/ 不是 NPC 通用** | R1 |
| 重伤 / 卧床 / 昏迷 | — | — | **不存在独立字段** | R1 属性/方法清单无对应键；不要把 `sick_npcs` 当重伤/昏迷 |

**结论**：可用 `sick_npcs` + `is_char_sick(cid)` 作为「生病」门控；重伤/卧床/昏迷没有独立字段，按 `不存在` 处理。

### C.2 自由受限（监禁、软禁、封印、闭关）

| 字段/方法 | 精确路径 | 类型 | 状态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| 通用监禁/软禁/封印字段 | — | — | **不存在** | R1 `GameState` / `ScheduleManager` 属性与方法清单无 prison/jail/captive/seal/confine 类字段 |
| `flandre_story_freedom` | `GameState.flandre_story_freedom` | `int` | **已验（特定剧情门控）** | R1 值为 `0`；S1 仅用于单一角色的剧情门控 |
| `get_flandre_freedom_stage` | `GameState.get_flandre_freedom_stage() -> int` | `int` | **已验（特定剧情门控）** | R1 返回 `0` |
| `can_visit_flandre_basement` | `GameState.can_visit_flandre_basement() -> bool` | `bool` | **已验（特定剧情门控）** | R1 返回 `false` |
| `sdm_entry_permitted` | `GameState.sdm_entry_permitted` | `bool` | **已验（地点准入，不等价）** | R1 返回 `false`；这是特定地点入口许可，不是角色自由状态 |

**结论**：**不存在**通用的「监禁/软禁/封印/闭关」角色状态字段；只有单一角色的剧情专用门控。v1.2 的 `is_character_eligible` 不应假设这一类有通用字段，最多只对该角色做特例。

### C.3 异变黑幕锁定（与探项 A 联动）

| 字段/方法 | 精确路径 | 类型 | 状态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| `culprit_id` | `GameState.get_incident_data()["current"]["culprit_id"]` | `String` | **已验** | R1 临时异变样本；S1:745、S1:844 |
| `faction_chars` | `current["faction_chars"]` | `Array[String]` | **已验** | R1 |
| `raider_ids` | `current["raider_ids"]` | `Array[String]` | **已验** | R1 |
| `culprit_node` | `current["culprit_node"]` | `String` | **已验** | R1 |
| `clues[].node` | `current["clues"][i]["node"]` | `String` | **已验** | R1 |
| `culprit_ids`（复数） | — | — | **不存在** | R1：`current` 无此键 |
| `related_regions` | — | — | **不存在** | R1：`current` 无此键；用 `clues[].node` / `culprit_node` 替代 |
| 纯本体 `ScheduleManager.active_incident` | `ScheduleManager.active_incident` | `Dictionary` | **字段已验，活跃样本未验** | R1 启动时为空字典；原版另有 `resolve_active_incident()`，不是三接口 |

**结论**：黑幕锁定用 `current.culprit_id`（单个）判断；若要「涉案区域」，遍历 `clues[].node` 并加上 `culprit_node`。不要读不存在的 `culprit_ids` / `related_regions`。

### C.4 极端冲突态（战斗中、敌对追杀、精神崩溃）

| 字段/方法 | 精确路径 | 类型 | 状态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| `danmaku_state` | `GameState.danmaku_state` | `Dictionary`（启动时为空） | **已验（字段）；活跃键名来自源码消费点** | R1；S1:1195、1214-1215、1241-1242 使用 `active`(bool)、`opponent_id`(String)、`p_hp`(int)、`e_hp`(int) |
| `grudge_npcs` | `ScheduleManager.grudge_npcs` | `Array`（启动时为空；元素类型未验） | **已验（字段）/ 元素类型未验** | R1；`GameState.grudge_npcs` 为 `null`，不要读错 |
| `char_temp_moods` | `GameState.char_temp_moods` | `Dictionary`（启动时为空；S4 消费为 `char_id -> String`） | **已验（字段）/ 值类型有消费证据** | R1；S4 `peek.gd:476-478`、`profile.gd:1116-1120` 按 String 读取 |
| `get_npc_mental_state` | `GameState.get_npc_mental_state(cid: String) -> String` | `String` | **已验（方法）** | R1 签名与返回类型 |
| `get_char_combat_profile` | `GameState.get_char_combat_profile(cid: String) -> Dictionary` | 6 键：`cid/name/rank/base_power/preferred_stat/spellcards` | **已验（静态档案，不等于战斗态）** | R1 |
| 精神崩溃布尔字段 | — | — | **不存在** | R1 属性/方法清单无 `mental_breakdown` 类布尔字段；只有 `get_npc_mental_state()` 字符串与 `roll_npc_mental()` 方法 |
| 敌对追杀布尔字段 | — | — | **不存在统一字段** | 仅有 `grudge_npcs` 列表；无「正在追杀」布尔 |

**结论**：**不存在**统一的「极端冲突态」布尔字段。可用组合：
- 玩家战斗：`danmaku_state.active` + `opponent_id`；
- 敌对关系：`ScheduleManager.grudge_npcs`（Array，元素类型未验）；
- 精神状态：`char_temp_moods[cid]`（String）或 `get_npc_mental_state(cid)`（String）。
不要把这些当成 NPC 之间的实时战斗状态。

### C.5 行程/活动互斥态（正在执勤、远行、参与其他活动）

| 字段/方法 | 精确路径 | 类型 | 状态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| `daily_roam_plan` | `ScheduleManager.daily_roam_plan` | `Dictionary`：`char_id(String) -> Array[Dictionary]` | **已验** | R1；S5 §3；S6:143-161 已按此结构读取 |
| 时间窗键 | 行内 `start` / `end` | `int`（0~1439 分钟） | **已验** | R1 18 条启动行键并集；S5 §3 |
| 地点键 | 行内 `node` | `String` | **已验** | R1；S6 |
| 行内可选键 | `reason`(String)、`sub_spot`(String)、`concluded`(bool)、`parasol`(bool)、`seal_day`(int)、`seal_v2_day`(int)、`mvc_day`(int)、`suzu_day`(int) | 见左 | **已验（启动样本）** | R1 18 条启动行键并集 |
| 四字段 `is_player_date/target_day/met_player/stood_up_settled` | 行内可选 | `bool/int/bool/bool` | **本次 daily 启动行未出现；v1.1 已验于 future/date 记录** | R1 18 条启动行无此四键；S5 §3 说明它们属未来约定/行程记录 |
| `get_char_scheduled_sub_spot` | `ScheduleManager.get_char_scheduled_sub_spot(char_id: String, target_node: String) -> String` | `String` | **已验** | R1 签名与返回类型 |
| `get_today_schedules_brief_for` | `ScheduleManager.get_today_schedules_brief_for(present_ids: PackedStringArray) -> Array` | `Array` | **已验** | R1 签名与返回类型 |
| `is_shop_manager_on_duty_now` | `ScheduleManager.is_shop_manager_on_duty_now(sh: Object) -> bool` | `bool` | **已验（签名）；参数是商店对象，不是 char_id** | R1 签名；传字符串不是有效用法，不能按角色直接调用 |
| `pending_travel_target` | `GameState.pending_travel_target` | `String` | **已验（玩家）** | R1 |
| `travel_by_flight` | `GameState.travel_by_flight` | `bool` | **已验（玩家）** | R1 |
| `companion_ids` | `GameState.companion_ids` | `Array[String]` | **已验** | R1 启动 1 个元素 |
| `active_portraits` | `GameState.active_portraits` | `Dictionary` | **已验（启动为空）** | R1 |
| `scene_presence_overrides` | `ScheduleManager.scene_presence_overrides` | `Dictionary` | **已验（字段，空）** | R1 |
| `just_kept_date_chars` | `ScheduleManager.just_kept_date_chars` | `Array` | **已验（字段，空）** | R1 |
| `stood_up_records` | `ScheduleManager.stood_up_records` | `Dictionary` | **已验（字段，空）** | R1 |
| `active_commissions` | `ScheduleManager.active_commissions` | `Dictionary` | **已验（字段，空）** | R1 |
| `companion_purposes` | `ScheduleManager.companion_purposes` | `Dictionary` | **已验（字段，空）** | R1 |
| `hitchhike_companions` | `ScheduleManager.hitchhike_companions` | `Dictionary` | **已验（字段，空）** | R1 |
| `pending_hitchhike_offer` | `ScheduleManager.pending_hitchhike_offer` | `Dictionary` | **已验（字段，空）** | R1 |
| `recently_departed_until` | `GameState.recently_departed_until` | `Dictionary` | **已验（字段，空）** | R1 |
| `is_recently_departed` | `GameState.is_recently_departed(cid: String) -> bool` | `bool` | **已验** | R1 签名；样例返回 `false` |
| `node_cooldown_mins` | `GameState.node_cooldown_mins` | `Dictionary` | **已验（节点级，不是角色互斥）** | R1 |

**结论**：
- `daily_roam_plan` 顶层是 **按 `char_id` 索引的 `Dictionary`**，不是 `Array`；时间窗是 `start`/`end`，地点是 `node`。
- 「正在执勤」没有 `char_id` 维度的通用字段；`is_shop_manager_on_duty_now(sh)` 只接受商店对象。
- 「远行」有 `GameState.pending_travel_target` / `travel_by_flight`（玩家）与 `daily_roam_plan` / `future_roam_plans`（NPC 行程）。
- 「参与其他活动」可用 `active_commissions` / `just_kept_date_chars` / `stood_up_records` / `scene_presence_overrides`，但它们启动时为空，内部结构未验；不要把它们当成统一 busy 布尔。
- 「刚离场冷却」用 `GameState.is_recently_departed(cid)`，不要自己算 `recently_departed_until` 的内部格式。

### C.6 CardDB

| 项 | 结论 | 证据 |
| :--- | :--- | :--- |
| `CardDB` 属性 | `characters` / `locations` / `global_cards` / `loaded_mod_counts` | R1 |
| 角色卡样本键 | `card_id`、`name`、`card_type`、`bind_node`、`sub_location`、`appearance`、`persona_rules`、`affection_stage_caps`、`affection_attitude_tiers`、`power_tier`、`spellcard_and_combat_rules`、`likes_dislikes_and_habits`、`trade_preference` 等 | R1 |
| 运行时状态字段 | **不存在** | CardDB 是静态卡面数据；健康/自由/战斗/行程状态都在 GameState / ScheduleManager |

---

## D. 「幻想美食纪行」`card_tastes.json`

### D.1 运行态路径与可读性（R1 实测）

| 路径 | `FileAccess.file_exists` | `FileAccess.open(READ)` | JSON 解析 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| `res://mods/data/card_tastes.json` | `true` | **成功** | **成功** | **唯一可用路径** |
| `user://mods/data/card_tastes.json` | `false` | — | — | 不存在 |
| `res://mods/gensokyo_ichiban/data/card_tastes.json` | `false` | — | — | 不存在 |
| `res://mods/幻想美食纪行/data/card_tastes.json` | `false` | — | — | 不存在 |

- PCK 内路径：`mods/data/card_tastes.json`（S7：`幻想美食纪行1.3.4.pck` 静态解析，条目大小 52,720 bytes）。
- 运行态由 `user://mods/_merged_mods.pck` 挂载到 `res://mods/data/card_tastes.json`；`FileAccess.open(..., READ)` 只读可用，无需写权限。
- MOD 源码同样使用 `res://mods/data/card_tastes.json`（S3:12-13、S3:2226-2245）。

### D.2 顶层结构（R1 / S7）

| 键 | 类型 | 说明 |
| :--- | :--- | :--- |
| `data_version` | JSON number（Godot 解析为 `float`，值 `2.0`） | 版本号；用 `int()` 转 |
| `source` | `String` | 数据来源说明 |
| `chars` | `Dictionary` | **74 条**；键是**角色显示名（String）**，不是 `char_*` id |

> 重要：`chars` 的键是中文显示名，不是 `char_id`。v1.2 的 `taste_bridge` 必须先用 `CardDB.characters[cid].name` 或 `char_names.json` 做 id→显示名映射，不能直接 `chars[cid]`。

### D.3 单条角色结构（S7；值已脱敏）

| 键 | 类型 | 用途 | 备注 |
| :--- | :--- | :--- | :--- |
| `name` | `String` | 角色显示名 | 与 `chars` 键一致 |
| `likes` | `Array[String]` | **口味列：喜欢** | 与旧 `likes_food` 同源 |
| `dislikes` | `Array[String]` | **口味列：不喜欢** | 与旧 `dislikes_food` 同源 |
| `drinks` | `Array[String]` | **酒水列：喜欢** | 与旧 `likes_drink` 同源；**没有酒水厌恶列** |
| `likes_food` | `Array[String]` | 旧版口味列（兼容保留） | 不要优先读 |
| `dislikes_food` | `Array[String]` | 旧版口味列（兼容保留） | 不要优先读 |
| `likes_drink` | `Array[String]` | 旧版酒水喜欢列（兼容保留） | 与 `drinks` 同源 |
| `dislikes_drink` | `Array[String]` | 旧版酒水厌恶列 | **74 条全部为空**；这是已知缺陷列，**禁止使用** |
| `dlc` | `String` | DLC 标记 | 样本为空 |
| `type` | `String` | 顾客类型 | 样本为空 |
| `budget_min` / `budget_max` | `String` | 预算 | 样本为空 |
| `areas` | `Array[String]` | 区域 | 样本为空 |

脱敏结构样本（仅 1 条，值全部用占位符）：

```json
{
  "chars": {
    "<角色显示名>": {
      "name": "<String>",
      "likes": ["<String>", "<String>"],
      "dislikes": ["<String>"],
      "drinks": ["<String>", "<String>"],
      "likes_food": ["<String>", "<String>"],
      "dislikes_food": ["<String>"],
      "likes_drink": ["<String>", "<String>"],
      "dislikes_drink": [],
      "dlc": "<String>",
      "type": "<String>",
      "budget_min": "<String>",
      "budget_max": "<String>",
      "areas": []
    }
  }
}
```

### D.4 列完整性与旧版缺陷（S7 全量统计）

- `chars` 共 **74** 条；每个条目都含 13 个键。
- `likes` / `dislikes` / `drinks` 均为 `Array[String]`；空数组条数分别为 5 / 8 / 5。
- `likes_food` / `dislikes_food` / `likes_drink` 与 `likes` / `dislikes` / `drinks` 同源，空数组条数一致（5 / 8 / 5）。
- `dislikes_drink`：**74 条全部为空数组**。这就是旧版酒水列缺陷；v1.2 只能读 `drinks`（酒水喜欢），不要读 `dislikes_drink`（酒水厌恶）。
- 1.3.4 PCK 内的 `mods/data/tastes.json` 与 `card_tastes.json` 结构相同（同为 74 条、同样 13 键、`dislikes_drink` 同样全空）。因此「避开旧版 tastes.json 有缺陷的酒水列」的准确做法是：**读 `drinks`，不读 `dislikes_drink`**，而不是简单换文件名。
- `research/_local_refs/mods-src/幻想美食纪行/mods/data/card_tastes.json` 是较旧快照（67 条，仅 `name/likes/dislikes/drinks`）；**以 1.3.4 PCK 与运行态为准**。

---

## E. 对 v1.2 SPEC 的直接影响

1. **A 的前置条件必须写清**：三接口不是纯本体；只有启用「动态异变录 v0.4」才存在。未启用时应走 `不存在` → `pending`，不能当作稳定本体 API。
2. **A 的字段映射要改**：`culprit_ids` → `culprit_id`（单个）+ `faction_chars`/`raider_ids`；`related_regions` → `clues[].node` + `culprit_node`；`stage` 用 `get_incident_stage()`；`age_days` 用 `day - start_day`。
3. **B 的去重不能用 id**：流言没有 `id`/`rumor_id`；用 `topic` + `day` + `source` 组合。写入时必须传 `PackedStringArray`。
4. **C 的自由受限/极端冲突不能假设有统一字段**：通用监禁/软禁/封印/闭关不存在；战斗/敌对/精神崩溃只有 `danmaku_state`、`grudge_npcs`、`char_temp_moods`/`get_npc_mental_state()` 等部分信号。v1.2 的 `is_character_eligible` 应把这些维度标为「部分可用」或「不存在→pending」，不要默认放行高危动作。
5. **C 的生病可用**：`ScheduleManager.sick_npcs`（`char_id -> int` 天）+ `is_char_sick(cid)` 是可靠门控。
6. **C 的行程主源是 `daily_roam_plan`**：顶层 `Dictionary[char_id] -> Array[Dictionary]`，时间窗 `start`/`end`，地点 `node`；普通日行记录通常不带 `is_player_date/target_day/met_player/stood_up_settled`，这四字段属 future/date 记录，读取时按可选键处理。
7. **D 的路径与列已锁定**：`res://mods/data/card_tastes.json`；`chars` 按显示名索引，需 id→名映射；口味列 `likes`/`dislikes`，酒水列 `drinks`；`dislikes_drink` 全空，禁用。

---

## F. 自检

- 本报告未包含真实存档剧情、角色剧透、玩家名、账号或本机绝对路径；仅保留相对路径、字段名、类型与脱敏样本。
- 运行态探针使用独立临时 `user://`，未读取真实存档；未修改真实 `user://mods` 或游戏本体文件（仅只读复制运行所需 MOD 到临时目录）；临时异变/流言只在临时运行态创建并已中止/清理。
- 临时探针脚本、临时 `user://`、PCK 解析产物均放在工作区外，验证后已删除；未执行 `git commit`。
- 本次任务唯一新增文件：`research/v1_2_interface_probe.md`。`git status` 中其余已修改/未跟踪文件均为任务前既有状态（mtime 均早于本次探针），本次未触碰。
- 工作区未发现 `_probe*.gd`、`probe_result*.json` 等临时探针残留。
