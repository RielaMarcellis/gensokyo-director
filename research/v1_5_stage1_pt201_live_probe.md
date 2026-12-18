# gensokyo-director v1.5 Stage 1：PT-201 实机日志解析与无头内存探针报告

status: PARTIAL

- 输入校验状态：OK。`gensokyo_director_debug.log`、`gensokyo_director_debug.log.1`、`<save_slot>`、游戏运行目录与参考脚本目录均存在且可读；未触发 BLOCKED。
- 隐私自查声明：本文件不含盘符绝对路径、本机用户名、API Key/Token；不含任何存档剧情正文、角色日记、对话原文或玩家隐私描述。只保留时间戳、事件 ID、`card_id`、`cid`、地点 ID、结构化诊断字段、键名与方法签名。`GameState.load_from_slot()` 返回的剧情文本已读取但**未记录、未转述**。
- 隔离与完整性：无头探针在独立 `APPDATA` 下运行，只读载入 `<save_slot>` 的隔离副本，全程未调用 `save_to_slot`。真实存档 SHA256 与运行前一致（`8A5C3C71…3567DF`），真实导演日志大小/时间戳未变。探针输出仅写入 `research/_local_refs/pt201_probe_20261218/`。
- 透明说明：一次 PCK 提取误用了默认输出目录，在游戏 `mods/` 下短暂生成 `extract/`，已当场删除并复核不存在；游戏 `mods/` 其余文件、`.pck`、存档、日志均未改动。

## 结论总表

| 项目 | 实锤结论 | 三态 |
|---|---|---|
| 任务 1 · PT-201 日志 | 2026-12-18 00:08–00:38 共 7 名角色被拒，最终诊断字段完全一致：`ret=Array, sm_tbl=true, sm_has=false, sm_n=0, gs_tbl=false, gs_has=false, gs_n=0, same_tbl=false`；同窗口灵梦 `sm_has=true, sm_n=1` 并 `presented`。日志只记录最终结果，未记录 3 次重试明细。 | 已验证 |
| 任务 1 · PT-202 日志 | 12-16～12-18 实际命中：`cleanup load` ×3 → `track_b_buffer` ×2 → `cooldown`；`trim_future` **0 次**。2026-12-18 00:08–00:38 的静默主因是 `skip daily_limit` + `reactive_cap=reached`，不是读档静默；01:27 的 `track_b_buffer` 发生在 `cleanup move` 之后，不是读档分支。 | 已验证 |
| 任务 2 · 实验 A | H1 实锤：本体 `try_sync_npc_arrival([cid])` 只在 `ScheduleManager.get_npc_node(cid) == 玩家 current_node` 时写入 `scene_presence_overrides`。把玩家移动到角色所在节点后，隐岐奈/蕾米/荷取/琪露诺/紫全部由 false 转 true；H2 离场冷却、H3 病、H4 相识、H5 立绘占用均被单变量排除。 | 已验证（mod 角色为只读注入，见 §2.6） |
| 任务 2 · 实验 B | 多人调用是**部分写入、无回滚**：`[灵梦, 蕾米]` 只写入灵梦；`[蕾米, 灵梦]` 仍只写入灵梦；`[灵梦, 阿吽]` 两人都写入；`[蕾米, 琪露诺]` 两人都不写入。`active_portraits` 在全部成功调用中均未新增。 | 已验证 |
| 任务 2 · 实验 C | `try_sync_npc_arrival(raw_arrival: Variant) -> Array`、`get_npc_node(char_id: String) -> String`、`is_char_sick(cid: String) -> bool`。`ScheduleManager` 无 `modify_npc_schedule`、无 `create_commission`；只有 `add_commission(comm: Dictionary) -> String` 与 `apply_story_schedule_change(raw_change: Variant) -> String`。无原生“延后 1 回合退场”接口。 | 已验证 |

---

## §1 真实日志解析详情

### 1.1 PT-201：2026-12-18 博丽神社连拒 7 人

共同字段（7 人全部一致）：

- 地点：`hakurei_shrine`
- `ret=Array`
- `sm_tbl=true, sm_has=false, sm_n=0`
- `gs_tbl=false, gs_has=false, gs_n=0`
- `same_tbl=false`
- 兜底：无来源，最终走 `arrival_unconfirmed`；无 `presented`
- 重试：导演侧最多 3 次重试，但日志只写最终诊断，未写每次重试次数

| 时间戳 | `card_id` | `cid` | 备注 |
|---|---|---|---|
| 2026-12-18T00:08:04 | `char_th16_okina_c190` | `char_th16_okina` | 隐岐奈 |
| 2026-12-18T00:21:55 | `char_remilia_th06_c003` | `char_remilia_th06` | 蕾米 |
| 2026-12-18T00:21:55 | `char_th16_aunn_c008` | `char_th16_aunn` | 阿吽 |
| 2026-12-18T00:21:55 | `char_nitori_th09_c102` | `char_nitori_th09` | 荷取 |
| 2026-12-18T00:21:55 | `char_lily_th07_c012` | `char_lily_th07` | 莉莉白 |
| 2026-12-18T00:24:24 | `char_lily_th07_c012` | `char_lily_th07` | 重复尝试 |
| 2026-12-18T00:24:24 | `char_cirno_th06_c002` | `char_cirno_th06` | 琪露诺 |
| 2026-12-18T00:24:24 | `char_remilia_th06_c003` | `char_remilia_th06` | 重复尝试 |
| 2026-12-18T00:24:24 | `char_nitori_th09_c102` | `char_nitori_th09` | 重复尝试 |
| 2026-12-18T00:38:01 | `char_yukari_th07_c004` | `char_yukari_th07` | 紫，被拒 |

对照成功：

| 时间戳 | `card_id` | `cid` | `ret` | `sm_tbl` | `sm_has` | `sm_n` | `gs_tbl` | `gs_has` | `gs_n` | `same_tbl` | 后续 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2026-12-18T00:38:01 | `char_reimu_th06_c001` | `char_reimu_th06` | Array | true | **true** | **1** | false | false | 0 | false | 00:45:46 `presented` |

关键点：`gs_tbl=false` 在成功样本中同样成立，说明该宿主实例只有 `ScheduleManager.scene_presence_overrides` 一侧可写；GameState 侧没有同名表。成功判据完全落在 sm 侧。

### 1.2 2026-12-16/17 的同类复现

| 时间戳 | `card_id` | `cid` | 结果 | 诊断字段 |
|---|---|---|---|---|
| 2026-12-16T17:09:19 | `ev_004` | `char_wriggle_th08` | `arrival_unconfirmed` | `ret=Array, sm_tbl=true, sm_has=false, sm_n=2, gs_tbl=false, gs_has=false, gs_n=0, same_tbl=false` |
| 2026-12-16T22:01:42 | `ev_013` | `char_keine_th06` | `arrival_unconfirmed` | 同上，`sm_n=3` |
| 2026-12-16T22:07:55 | `v14_react_fallback_grudge` | `char_th16_eternity` | 被拒 | `sm_has=false, sm_n=0` |
| 2026-12-16T22:07:55 | `v14_react_49_kagerou` | `char_kagerou_th14` | 成功 | `sm_has=true, sm_n=1`；22:10:52 `presented` |
| 2026-12-17T12:18:53 | `ev_006` | `char_cirno_th06` | 被拒 | `sm_has=false, sm_n=0` |
| 2026-12-17T12:18:53 | `ev_011` | `char_marisa_th06` | 成功 | `sm_has=true, sm_n=1`；12:22:14 `presented` |
| 2026-12-17T13:01:29 | `ev_003` | `char_lyrica_th07` | 被拒 | `sm_has=false, sm_n=0` |
| 2026-12-17T13:01:29 | `ev_054` | `char_chen_th07` | 被拒 | `sm_has=false, sm_n=0`；13:11:55 换灵梦成功 |

同一批次里“一个被拒、一个成功”反复出现，说明不是全局门禁或场景级故障，而是逐角色条件差异。

### 1.3 PT-202：读档静默相关分支在真机日志中的命中情况

12-16～12-18 实际出现的时间线：

| 时间段 | 证据 | 命中分支 |
|---|---|---|
| 2026-12-16 21:31:52 → 21:32:34 → 21:34:03 → 21:47:05 | `cleanup load` → `skip track_b_buffer` → `skip cooldown` → `skip cooldown` | 读档后 idle 基线偏低 + 同地点首回合 buffer + cooldown |
| 2026-12-16 23:13:05 → 23:16:16 | `cleanup load` → `skip track_b_buffer` | 读档 + 同地点 buffer |
| 2026-12-17 00:16:41 → 00:17:46 / 00:22:16 / 00:30:47 | `cleanup load` → `skip cooldown` ×3 | 读档后 cooldown |
| 2026-12-17 23:43:13 / 2026-12-18 00:01:43 / 00:12:40 | `skip daily_limit`，`miss_streak=2/3/4`，`reactive_cap=reached` | 每日上限 + 反应上限，不是读档 |
| 2026-12-18 00:08:04 / 00:21:55 / 00:24:24 | `arrival_unconfirmed` | 逐角色准入失败（PT-201） |
| 2026-12-18 00:38:01 → 00:45:46 | `trigger` → `presented` | 灵梦成功 |
| 2026-12-18 01:22:01 → 01:22:24 → 01:27:25 → 01:34:13 | `cleanup move` → `skip visitor_departed` → `skip track_b_buffer` → `skip cooldown` | 换地点 move 分支，不是读档分支 |

分支核对结果：

| §2 推导分支 | 真机是否命中 | 证据/说明 |
|---|---|---|
| 1. 读档把 `idle` 留在 0/小值 → 固定吃 `cooldown` | **命中** | 3 次 `cleanup load` 后均出现 `cooldown`；“21:31:52 load → 21:34:03 cooldown”间隔最短 |
| 2. 同地点首回合额外 `track_b_buffer` | **命中** | 21:32:34 与 23:16:16 两次均在 `cleanup load` 后出现 |
| 3. 同分钟仅按 `hist_len` 判未来，`trim` 漏清 | **未观测** | 12-16～12-18 全段 `trim_future` 命中 **0 次**；无法证明该分支被触发 |
| 4. 换地点读档被当 `move`，不 `trim` | 形态命中，归因未验证 | 有 `cleanup move`，但日志不写“是否读档”；只能确认 move 分支不产生 `trim_future` |
| 5. 合法旧冷却叠加 5 回合 idle 门禁 | 部分命中 | 有 `cooldown` 行，但无账本末条 `idle_base`/`until` 明细，不能逐条归因 |
| 6. `track_b_miss` 连击跨档残留 | 未观测 | 日志无 `track_b_miss` 明细 |
| 7. `world_key` 变则换桶 | 未观测 | 无 `world_key` 日志 |

对 PT-202 的修正结论：**2026-12-18 00:08–00:38 这段“静默”不是读档静默，而是 `daily_limit` 与 `reactive_cap` 双重封顶**；读档静默的真实证据集中在 12-16 21:31、12-16 23:13、12-17 00:16 三次 `cleanup load` 之后，形态为“`track_b_buffer` + `cooldown`”，且 `trim_future` 全程未出现。

---

## §2 无头内存探针实测详情

### 2.1 隔离运行方式

- 从只读游戏副本中提取嵌入式主包到探针目录，使用 Godot 4.7.2 控制台程序 `--headless --main-pack <pck> --script <probe.gd>` 启动。
- 启动时把 `APPDATA` 指向 `research/_local_refs/pt201_probe_20261218/iso_appdata`，`OS.get_user_data_dir()` 落在隔离目录。
- `/root/CardDB`、`/root/GameState`、`/root/ScheduleManager`、`/root/PromptBuilder`、`/root/AIClient` 五个 autoload 全部成功初始化。
- 将真实 `<save_slot>` 只读复制到隔离 `user://`，调用 `GameState.load_from_slot(0)`；载入后 `day=6, time_mins=1020, current_node=hakurei_shrine, met_characters=31, daily_roam_plan=20`。
- 全程未调用 `save_to_slot`；隔离副本与真实存档 SHA256 均为 `8A5C3C71…3567DF`，未变化。

### 2.2 实验 A：PT-201 H1–H5 拆解

基线场景：`day=6`，玩家在 `hakurei_shrine`。分别在 `00:20` 与 `12:00` 各跑一轮，结果完全一致：

| `cid` | `get_npc_node(cid)` | 基线 `try_sync_npc_arrival([cid])` | `scene_presence_overrides` | `active_portraits` |
|---|---|---|---|---|
| `char_th16_okina` | `th16_backdoor` | 失败，`ret_n=0` | 无 | 无 |
| `char_remilia_th06` | `scarlet_devil_mansion_interior` | 失败，`ret_n=0` | 无 | 无 |
| `char_th16_aunn` | `hakurei_shrine` | **成功，`ret_n=1`** | 写入 | 无 |
| `char_nitori_th09` | `youkai_mountain` | 失败，`ret_n=0` | 无 | 无 |
| `char_lily_th07` | 空串 | 失败，`ret_n=0` | 无 | 无 |
| `char_cirno_th06` | `misty_lake` | 失败，`ret_n=0` | 无 | 无 |
| `char_yukari_th07` | `mayohiga` | 失败，`ret_n=0` | 无 | 无 |
| `char_reimu_th06` | `hakurei_shrine` | **成功，`ret_n=1`** | 写入 | 无 |

把玩家 `current_node` 移动到该角色 `get_npc_node` 指向的节点后重测：

| `cid` | 移动后节点 | 结果 |
|---|---|---|
| `char_th16_okina` | `th16_backdoor` | 成功，`ret_n=1` |
| `char_remilia_th06` | `scarlet_devil_mansion_interior` | 成功，`ret_n=1` |
| `char_nitori_th09` | `youkai_mountain` | 成功，`ret_n=1` |
| `char_cirno_th06` | `misty_lake` | 成功，`ret_n=1` |
| `char_yukari_th07` | `mayohiga` | 成功，`ret_n=1` |
| `char_lily_th07` | 无有效节点 | 无法通过移动节点触发 |

单变量排除（全部在 `hakurei_shrine`、`00:20`、以蕾米为对象）：

| 单变量 | 操作 | `get_npc_node` | 结果 |
|---|---|---|---|
| H2 离场冷却 | `recently_departed_until[蕾米]=total+999999`，`is_recently_departed=true` | 不变 | 仍失败 |
| H3 病 | `sick_npcs[蕾米]=1`，`is_char_sick=true` | 不变 | 仍失败 |
| H4 相识 | 把蕾米加入 `met_characters`，`known=true` | 不变 | 仍失败 |
| H5 立绘占用 | `active_portraits[蕾米]` 放入哨兵条目 | 不变 | 仍失败 |
| H1 日程 | 把蕾米 `daily_roam_plan` 改成 `0–1439 @ hakurei_shrine` | 变为 `hakurei_shrine` | **成功** |

结论：H1 是唯一命中项。本体准入条件可收敛为一句话：**`get_npc_node(cid)` 必须等于玩家当前节点**；时间（00:20/12:00）、相识、病、离场冷却、立绘占用都不是决定条件。H6“远距离”只是 H1 的地理表现，不是独立条件。

### 2.3 实验 B：多人 `try_sync_npc_arrival` 行为

| 输入 | 返回数组长度 | 写入 `scene_presence_overrides` | `active_portraits` | 语义 |
|---|---|---|---|---|
| `[灵梦, 阿吽]`（两人都在神社） | 2 | 灵梦、阿吽 | 空 | 全部写入 |
| `[灵梦, 蕾米]` | 1 | 仅灵梦 | 空 | 部分写入 |
| `[蕾米, 灵梦]` | 1 | 仅灵梦 | 空 | 顺序无关，仍部分写入 |
| `[阿吽, 隐岐奈]` | 1 | 仅阿吽 | 空 | 部分写入 |
| `[隐岐奈, 阿吽]` | 1 | 仅阿吽 | 空 | 部分写入 |
| `[蕾米, 琪露诺]` | 0 | 无 | 空 | 全部拒绝 |
| `[灵梦, 灵梦]`（重复） | 1 | 仅灵梦一个键 | 空 | 去重/单键 |

实锤：原生实现**逐人处理、逐人写入，不做事务回滚**；“1 成 1 败”时成功者保留、失败者不入场。原生调用本身不写 `active_portraits`，只写 `scene_presence_overrides`。

### 2.4 实验 C：`ScheduleManager` / `GameState` 反射清单

`ScheduleManager` 关键签名（类型名按 Godot Variant 类型解析）：

| 方法 | 签名 |
|---|---|
| `try_sync_npc_arrival` | `(raw_arrival: Variant) -> Array` |
| `get_npc_node` | `(char_id: String) -> String` |
| `is_char_sick` | `(cid: String) -> bool` |
| `can_npc_visit_player_here` | `(cid: String) -> bool` |
| `is_char_strict_homebound` | `(cid: String) -> bool` |
| `get_char_scheduled_sub_spot` | `(char_id: String, target_node: String) -> String` |
| `roll_daily_schedules` | `(cur_day: int) -> Variant` |
| `add_future_roam_trip` | `(cid: String, target_day: int, trip: Dictionary, append_mode: bool) -> Variant` |
| `apply_story_schedule_change` | `(raw_change: Variant) -> String` |
| `add_commission` | `(comm: Dictionary) -> String` |
| `tick_commissions` | `(mins: int) -> Variant` |
| `create_rumor` | `(topic: String, witnesses: Array, from_player: bool) -> Variant` |
| `propagate_rumors` | `() -> Variant` |
| `cleanup_old_rumors` | `(cur_day: int) -> Variant` |
| `conclude_active_trip_on_departure` | `(cid: String) -> Variant` |
| `protect_intimate_stay` | `(char_id: String, hold_mins: int, override_node: String, override_sub: String, override_reason: String) -> Variant` |

`GameState` 关键签名：

| 方法 | 签名 |
|---|---|
| `get_npc_current_node` | `(char_id: String) -> String` |
| `is_char_here` | `(cid: String) -> bool` |
| `is_recently_departed` | `(cid: String) -> bool` |
| `advance_time` | `(mins: int) -> Variant` |
| `load_from_slot` | `(slot: int) -> String` |
| `save_to_slot` | `(slot: int, story_log_text: String) -> void` |

空白补齐结论：

- `modify_npc_schedule`：`ScheduleManager` 方法列表中**不存在**；只有 `apply_story_schedule_change`、`add_future_roam_trip`、`roll_daily_schedules` 等替代入口。
- `create_commission`：**不存在**；实际接口是 `add_commission(comm: Dictionary) -> String` 与 `tick_commissions(mins: int)`。
- 退场/停留：**不存在** `extend_stay`、`postpone_departure`、`stay_turns` 等原生延后接口；可见的是 `conclude_active_trip_on_departure(cid)` 与 `protect_intimate_stay(...)`。
- `try_sync_npc_arrival` 的 `raw_arrival` 是 Variant，实测传 `Array[String]`；返回 Array 的长度等于本次成功写入人数，而不是输入人数。

### 2.5 可复跑的最小探针

探针脚本与只读数据均位于 `research/_local_refs/pt201_probe_20261218/`：

- `probe_expA2.gd`：载入存档副本、注入只读 mod 角色卡、跑实验 A 全表。
- `probe_expB.gd`：跑 H2–H5 单变量与多人边界。
- `probe_multi2.gd`：跑“两人都符合/一成一败/顺序互换”。
- `probe_reflect2.gd`：导出上述签名清单。

运行方式（不写盘、不碰真实 `user://`）：把 `APPDATA` 指向隔离目录，用 Godot 控制台程序加载探针目录内的 `game.pck`，再以 `--headless --script` 执行对应脚本。

### 2.6 限制与未验证点

1. mod 角色（隐岐奈/阿吽/荷取）不是从真实 `_merged_mods.pck` 载入，而是运行时只读加载对应 mod `.pck` 后，把角色卡注入内存 `CardDB.characters`。因此 `ScheduleManager` 的初始 NPC 花名册/日程没有真实合并环境完整。
2. 该差异直接体现在阿吽：真实日志里阿吽在博丽神社仍被拒；探针环境下阿吽 `bind_node=hakurei_shrine`、`get_npc_node=hakurei_shrine`，调用成功。最可能的解释是真实存档/合并 mod 中阿吽当时存在“当前日程在别处”的行，而探针副本缺少该行；**该点未验证**。
3. 莉莉白在探针中 `get_npc_node` 恒为空串，即使注入 mod 卡后仍为空；说明她走的是原生特殊分支（无有效当前节点），不能仅靠改 `bind_node` 触发。
4. 任务 1 的 `trim_future` 为 0，不能据此断言 §2 的“同分钟 hist_len 漏判”不存在；只能断言 12-16～12-18 日志中没有该分支的实际输出。
5. 真实日志不记录每次重试次数与账本 `idle_base/char_until/card_until`，因此“重试 3 次”与“合法旧冷却”只能引用导演代码路径，不能在日志层逐条实锤。
