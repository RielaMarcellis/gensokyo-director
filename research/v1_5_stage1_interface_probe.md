# v1.5 Stage 1 接口与数据迁移只读探针报告

- 日期：2026-12-17
- 任务：严格只读执行 `research/_local_refs/TASK_v1_5_stage1_probe.md`（6 项探针 + Wave 0 迁移前置盘点）
- 输入校验（Fail-Fast）：`research/_local_refs/{core-src,framework,huijuan-framework,mods-src}/` 与本仓 `mods/gensokyo_director/{taste_fallback_db.gd,indoor_spots_v1_1.gd,store.gd,world.gd}`、`v1.5_BACKLOG.md`、`PLAYTEST_ISSUES.md`、`research/v1_2_interface_probe.md` 全部存在 → **未触发 BLOCKED**。
- 方式：纯静态只读检索；未启动游戏、未构建/打包、未读取或触碰真实游戏目录、真实存档或任何 `user://` 数据。
- 隐私：仅保留 `res://` / `user://` 相对路径、仓内相对路径、文件名、符号名、类型、枚举与脱敏结构；不含盘符绝对路径、本机用户名或真实存档剧情文本。
- 状态：**OK（附证据边界）**。`core-src/` 只有编译产物（`game_state.gdc`、`ai_client.gdc`、`voice_manager.gdc`）与字符串表（`game_state.strings.txt` 19,226 行），**没有 `ScheduleManager` 脚本源码，也没有可反编译的函数体**。凡涉原生函数体、签名实现、未公开字段类型/默认值处，一律按三态标注 `未验证` 或 `确认不存在`，未做猜测补全。

### 三态标签口径

- **已验证可用**：在本仓源码、参考源码（MOD/框架）或既有真机探针报告中有直接证据（文件名+行号）。
- **未验证**：参考源码只有字符串表键名或完全缺失函数体，无法确认签名、返回、类型、默认值或触发条件。
- **确认不存在**：在任务书给定的参考源码范围与字符串表内检索无该能力/字段/实现，且有反向证据（如只有当前一期、无对象键名、实测不清空等）。

### 证据代号

- **S-STR**：`research/_local_refs/core-src/game_state.strings.txt`（`game_state.gdc` 编译后字符串表；行号按 `\n` 计数，与 `grep -n` 一致）
- **S-GDC**：`research/_local_refs/core-src/game_state.gdc`（编译二进制，不可读函数体）
- **S-PRE**：`research/v1_1_preflight.md`（v1.1 真机前置探针报告）
- **S-SPIKE**：`research/spike_report.md`
- **S-LOG**：`LOG.md:515`
- **S-ROSTER**：`research/v1_1_location_and_roster_probe.md`
- **S-GM**：`research/_local_refs/mods-src/多用途车万小帮手_v1.3.0_纯净脱钩版/mods/gm/`
- **S-FW**：`research/_local_refs/framework/godot_bridge/GensokyoFrameworkBridge.gd`、`research/_local_refs/framework/core/context_compressor.py`
- **S-INC**：`research/_local_refs/mods-src/创作接口更新_幻想乡动态异变录MOD_v0.4测试版/mods/incident_game_state.gd`
- **S-HAREM**：`research/_local_refs/mods-src/后宫整合MOD_通用版/mods/harem_schedule_manager.gd`、`harem_game_state.gd`
- **S-CROW**：`research/_local_refs/mods-src/CrowBanquet/mods/autoloads/CrowBanquetModUI.gd`
- **S-EQUIP**：`research/_local_refs/mods-src/烈幻入/东方沙盒_东方神兵录_装备与锻造扩展MOD_v0.3.2测试版/mods/equip_overhaul_game_state.gd`
- **S-ITEM**：`research/_local_refs/mods-src/东方沙盒_行囊自定义_v1.5/mods/autoloads/ItemEditorModUI.gd`
- **R-DIR**：`mods/autoloads/GensokyoDirector.gd`
- **R-STORE**：`mods/gensokyo_director/store.gd`
- **R-ENG**：`mods/gensokyo_director/director_engine.gd`
- **R-WORLD**：`mods/gensokyo_director/world.gd`
- **R-NOTES**：`mods/gensokyo_director/notes.gd`

---

## 0. 结论总表

| # | 探项 | 三态标注 | 一句话结论 |
| :--- | :--- | :--- | :--- |
| 1 | `try_sync_npc_arrival` 机制与多人并发边界 | **未验证**（原生函数体/拒收条件/多人并发）；**已验证可用**（导演侧调用路径与成功判据）；**确认不存在**（给定参考源码内无多人调用或原生回滚实现） | 原生侧只有 AI JSON 键 `sync_npc_arrival` 字符串证据（S-STR:2586-2589）；仓内固定单元素 `[cid]` 调用、最多重试 3 次、以 `scene_presence_overrides` 是否出现 `cid` 判成功；`void_pending` 只撤销“未送达”的导演账本，不覆盖原生其余状态。 |
| 2 | 访客停留回合倒计时与退场控制 | **未验证**（本体停留倒计时/延后 1 回合接口）；**已验证可用**（导演自管 `_stays`、`Rules.should_leave`、`departed_chars` 退场通道）；**确认不存在**（安全延后 1 回合的官方字段/方法；“直接说/提及姓名”结构化字段） | 本体可证实的退场通道只有 AI 输出 `chat_flow_control.departed_chars`（S-STR:2379-2380）与宿主在场表清理；导演自管停留预算 2~8 回合，`turns<=2` 不离场；PB 钩子忽略 `_player_action`（R-DIR:486），无任何原生说话对象字段。 |
| 3 | 未核验原生世界与关系字段 | **已验证可用**（键名与部分落盘/消费点）；**未验证**（类型、默认值、缺失态、触发时机）；**确认不存在**（文文新闻旧期历史存档；`village_board_*` 参考 MOD 消费点） | 6 组键名均在 S-STR 落盘块 3480-3621 或参考 MOD 读取点有实证，但无原生函数体可证类型/默认值/缺失态；文文新闻只留当前一期，旧期被覆盖无历史。 |
| 4 | 原生 `memory_hooks` 结构与过期边界 | **已验证可用**（`Array[String]`、写入/移除指令名、日期模板样本）；**未验证**（本体写入/去重/上限实现）；**确认不存在**（条目对象键名；裸 `第(\d+)天` 日期样本） | 条目是纯字符串数组，无对象键名；AI 侧经 `state_and_memory_updates.add_memory_hooks` / `remove_memory_hooks` 增删（S-STR:2395,2399）；真实样本日期只出现 `明日(第N天)`（28 条），裸 `第N天` 为 0，`第N日` 22 条全为过去式（S-PRE:133-138）；缺日期/旧格式一律 `pending`。 |
| 5 | 官方写入型底层指令与副作用 | **已验证可用**（`spawn_rumor`、`set_temp_mood` 真机实测）；**未验证**（`modify_npc_schedule` 及其余写入键的签名/副作用）；**确认不存在**（`spawn_rumor`/`set_temp_mood` 整包清空日程或清记忆钩子的证据） | `spawn_rumor` 写 `ScheduleManager.active_rumors` 对象 `{topic,source,holders,day}`；`set_temp_mood` 写 `GameState.char_temp_moods[cid]=mood`；坏类型/未知 cid 静默忽略（S-PRE:45-63）；`modify_npc_schedule` 仅见 `companion_control` 邻域键名，签名/副作用未验证。 |
| 6 | Wave 0 静态表纯 JSON 迁移前置盘点 | **已验证可用**（4 张表条目数/结构/全仓引用静态盘点）；**未验证**（运行态回归与打包，按任务书未执行） | `taste_fallback_db.gd` 1,619 行（profiles 67、id_alias_map 74、archetype_defaults 5、schema_version `"1.2"`）；`indoor_spots_v1_1.gd` 121 行（9 张表 2/16/6/2/2/5/12/31/1 + 1 条提示串 + 2 函数）；`store.gd` nodes 48 节点；`world.gd` `ROOM_OWNERS` 17 项；均为纯只读常量，可原样搬运为 JSON。 |

---

## 1. `try_sync_npc_arrival` 机制与多人并发边界

### 1.1 定义与调用链

| 项 | 结论 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 原生 `ScheduleManager.try_sync_npc_arrival` 函数定义/函数体 | 给定参考源码内**没有** `ScheduleManager` 脚本源码（`core-src` 仅 `game_state.gdc`、`ai_client.gdc`、`voice_manager.gdc`），无法读取定义、参数校验、返回值与内部写表顺序 | **未验证** | `research/_local_refs/core-src/` 目录清单；S-GDC 为编译产物 |
| 方法名 `try_sync_npc_arrival` | 仅在本仓调用侧与既有探针报告中出现；S-STR 中检索不到 `try_sync_npc_arrival`，只有 AI JSON 键 `sync_npc_arrival` | **未验证**（原生侧）；**已验证可用**（仓内调用点） | R-DIR:851、R-DIR:915；S-SPIKE:19；S-STR:2586 |
| 既有探针记录的签名 | `ScheduleManager.try_sync_npc_arrival(arrivals: Array[String])`（来自前序探针，不是本次从函数体复核） | **未验证**（本次无源码可复核，仅引用前序探针） | S-SPIKE:19 |
| AI JSON 指令 `sync_npc_arrival` | 位于 `state_and_memory_updates` 指令区，邻域键 `move_with_chars`、`until_total_mins`、`reason`（S-STR:2584-2590）；官方保留键清单也列出该键 | **已验证可用**（键名存在） | S-STR:2586-2589；`research/four_mods_reference_audit.md:28` |
| 仓内调用门控 | `snap.can_arrive = not _bound_tables.is_empty() and sm != null and sm.has_method("try_sync_npc_arrival")`；`_bound_tables` 来自 `_presence_tables()`：仅当宿主节点存在属性 `scene_presence_overrides` 且值为 `Dictionary` 才收录（`sm`=`/root/ScheduleManager`，`gs`=`/root/GameState`） | **已验证可用** | R-DIR:210-218、R-DIR:851 |
| 仓内调用方式 | 固定单元素数组：`var arrivals: Array[String] = [cid]`；`var reply: Variant = sm.call("try_sync_npc_arrival", arrivals)`；调用后立即重读 `_bound_tables = _presence_tables()` | **已验证可用** | R-DIR:914-916 |
| 返回值用途 | 返回值**只用于诊断**，不参与成功判定；`_arrival_diagnostics` 把 `ret` 写为 `str(reply)`（bool 时）或类型名，并输出 `card/cid/ret/sm_tbl/sm_has/sm_n/card.../gs_tbl/gs_has/gs_n/same_tbl` | **已验证可用** | R-DIR:615-621、R-DIR:917-918 |
| 成功判据（导演侧） | 调用后遍历 `_bound_tables`，只要 `sm` 或 `gs` 的 `scene_presence_overrides[cid]` 是 `Dictionary`，就把该侧记入 `sources[side] = _signature(table[cid])` 并 `_bind_entry` 绑定原条目与签名；`sources.is_empty()` 即视为未拉入 | **已验证可用** | R-DIR:247-260、R-DIR:916-924 |
| 重试循环 | `for attempt: int in MAX_ARRIVAL_RETRIES + 1`（`MAX_ARRIVAL_RETRIES := 3`，即最多 4 次调用）；每次失败后从同一池/层行里剔除被拒 `cid` 及宿主已接管的人，用 `native_seed + attempt + 1` 重抽（ambient）或 `pick_from_rows(..., "retry_" + layer + "_" + str(attempt))`（reactive/其他层） | **已验证可用** | R-DIR:7、R-DIR:909-942 |
| 最终失败处理 | 重试耗尽仍 `sources.is_empty()`：亲密回合返回 `"R5 partner_only arrival_unconfirmed"`；否则 `_settle_idle(bucket, s, idle, "arrival_unconfirmed")`（内部 `tick_idle` 推进空闲账本后返回原因） | **已验证可用** | R-DIR:626-630、R-DIR:948-954 |
| 成功记账 | 成功时 `_director_visitors[cid] = sources.get("sm", sources.get("gs"))`；`_stays[cid] = {"turns": 0, "budget": pick.budget, "due": false}`；随后 `_store.record(...)`，若记账失败调用 `_release(cid, "write_rollback", s, false)` 并返回 `state_unwritable` | **已验证可用** | R-DIR:955-956、R-DIR:964-970 |

**`sm_has=false` 的准确含义**（对应 `PT-201`）：`_arrival_diagnostics` 中 `sm_has` 不是“ScheduleManager 有没有该方法”，而是 `sm_tbl` 为真且 `table.has(cid)` 为真，即 **`ScheduleManager.scene_presence_overrides` 里没有出现该 `cid`**（R-DIR:615-621）。因此 `PT-201` 记录的 `arrival_unconfirmed`（`sm_has=false`）发生在：`try_sync_npc_arrival([cid])` 调用后，`sm`/`gs` 两侧 `scene_presence_overrides` 都没有 `cid` 的 Dictionary 条目，且 3 次重试后仍无来源，最终走 `_settle_idle(..., "arrival_unconfirmed")`，消耗一次抽签与空闲进度（R-DIR:909-954；`PLAYTEST_ISSUES.md:64-66`）。

### 1.2 导致拒收 / 返回空 / 未实际拉入场景的条件

| 条件 | 结论 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 原生 `try_sync_npc_arrival` 内部拒收条件（角色不在某表、地点不可达、日程冲突、时间窗等） | 参考源码无函数体，无法列出原生拒收条件 | **未验证** | S-GDC；`core-src` 无 `ScheduleManager` 源码 |
| `ScheduleManager` 无该方法 / 方法调用失败（`sm_has=false` 的常见根因之一） | 仓内 `snap.can_arrive` 会因 `not sm.has_method("try_sync_npc_arrival")` 为假；但 `_try_event` 仍执行 `sm.call("try_sync_npc_arrival", arrivals)`，若方法缺失 `call` 返回 null，随后 `sources` 为空进入重试/失败 | **已验证可用**（调用侧行为）；原生侧报错方式 **未验证** | R-DIR:851、R-DIR:909-925 |
| 宿主没有 `scene_presence_overrides` 属性，或其值不是 `Dictionary` | `_presence_tables()` 不收录该侧；若两侧都不收录则 `_bound_tables` 为空，`sources` 必为空 | **已验证可用** | R-DIR:210-218 |
| 原生方法把角色只写入 `active_portraits` / `companion_ids` 等其他结构，而未写 `scene_presence_overrides` | 导演侧只认 `scene_presence_overrides` 的 `Dictionary` 条目；其他结构一律不计为成功来源 | **已验证可用**（导演判据如此）；原生是否如此写 **未验证** | R-DIR:916-923；`world.gd:320` 只读 `memory_hooks` |
| 调用后 `scene_presence_overrides[cid]` 不是 `Dictionary`（如 null、bool、数组） | `table.get(cid) is Dictionary` 不成立，不记入 `sources` | **已验证可用** | R-DIR:921 |
| 抽中 `cid` 为空 | 不调用宿主，诊断记 `not_called` 后 `break` | **已验证可用** | R-DIR:911-913 |
| 重试后池/层行被剔空 | `result.has("pick")` 为假或 `layer_rows.is_empty()`/`next_row.is_empty()` 时 `break`，仍走 `arrival_unconfirmed` | **已验证可用** | R-DIR:928-942 |
| 记账写入失败（`_store.record` 返回 false） | 调用 `_release(cid, "write_rollback", s, false)` 回滚导演侧在场绑定并返回 `state_unwritable` | **已验证可用** | R-DIR:964-970 |
| 原生方法抛错/返回非 bool 的语义（例如返回被拒角色列表还是 bool） | 仓内不解析返回内容，只记 `ret` 诊断；原生语义无源码可证 | **未验证** | R-DIR:917-918 |

### 1.3 多人并发 / 连续调用 / “1 人成功、1 人失败”回滚

| 问题 | 结论 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 仓内是否传多名角色 | 否。`arrivals` 固定为 `[cid]` 单元素 `Array[String]`；外层重试每次也只处理一个 `cid` | **已验证可用**（仓内现状） | R-DIR:909-915 |
| 参考源码（mods-src / framework / huijuan-framework）是否有 `try_sync_npc_arrival` 多人调用 | 检索无任何命中；唯一可见调用证据为本仓 R-DIR:915 与 S-SPIKE:19 的记录 | **确认不存在**（给定参考源码范围内） | S-SPIKE:19；参考源码检索无命中 |
| 原生同时传入多名角色时的行为（是否原子、是否逐人校验、失败是否回滚） | 无 `ScheduleManager` 函数体与真机探针证据 | **未验证** | S-GDC；本次只读不运行游戏 |
| 连续调用（逐人调用）时原生是否支持“1 成 1 败”原生回滚 | 无原生源码或真机证据；仓内当前也不存在逐人连续调用路径 | **未验证**（原生）；**确认不存在**（仓内实现） | R-DIR:909-915；S-GDC |
| `void_pending` 原子策略边界 | 见下 | **已验证可用**（导演账本语义） | R-STORE:1071-1116；R-DIR:287-308 |

**`void_pending` 边界（已验证）**：

1. 只对“已拉进场、但从未在 PB 送达玩家”的记录生效：`pending_unseen()` 从 `s.records` 末尾倒查，要求最近一条未离场记录满足 `pending == true` 且没有 `opened`（R-STORE:1071-1076）。
2. `void_pending(s, cid)` 命中后：删除该 `records[i]`；从 `s.visitors` 擦除 `cid`；回退该记录写入的 `card_triggers` 时间戳条目；回退 `consumed_hooks` 时间戳；恢复 `prev_track_b_miss` 到 `s["track_b_miss"]`；最后 `_rebuild(s)` 重推当日次数、空闲进度、冷却与连庄名单（R-STORE:1080-1116）。任一环节发现记录已 `opened` 或已 `left` 则返回 `false`，不做任何删除（R-STORE:1083-1086）。
3. `_release(cid, why, stamp, notify)` 的撤销条件：`unseen = why != "button" and (was_pending or Store.pending_unseen(bucket, cid))`；`voided = unseen and _store.void_pending(bucket, cid)`；未撤销则走 `close_visit` 记离场；玩家主动“紧急清场”（`why == "button"`）不撤销、只记离场（R-DIR:287-308）。
4. 在 `void_pending` 之前，`_release` 已先执行 `_erase_owned(cid)`：仅当 `_live_entries` 中绑定的物理表仍是当前 `_bound_tables` 之一、且 `table[cid]` 与绑定时是同一对象且 JSON 签名一致，才直接 `binding.table.erase(cid)`（R-DIR:258-272、R-DIR:290）。这是导演直接擦 `scene_presence_overrides` 表，不是调用原生“移除到场”方法。
5. 因此 `void_pending` 的原子边界是**导演账本 + 导演绑定并仍匹配的 `scene_presence_overrides` 条目**；原生可能同时改动的其他结构（如 `active_portraits`、日程、其他内部状态）不在 `void_pending` 回滚范围内，无证据表明存在原生回滚 API。多人“1 成 1 败”若将来要原子化，只能由导演层逐人调用、逐人检查 `scene_presence_overrides` 并以 `_erase_owned` + `void_pending` 做补偿，且须先实测原生单人多效果（**未验证**）。

---

## 2. 访客停留回合倒计时与退场控制

### 2.1 停留时长 / 剩余回合 / 主动退场判定所在脚本、字段与刷新时机

| 机制 | 所在脚本/字段 | 刷新时机与规则 | 三态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| 导演访客停留状态 | `GensokyoDirector._stays[cid] = {"turns": int, "budget": float, "due": bool}` | 拉人成功后初始化 `turns=0, budget=pick.budget, due=false`（R-DIR:956）。之后每个“非跳过”的 GS 结算回合：先处理 `departed_chars` 与 `_offered` 告辞，再对 `_stays` 中尚未 `due` 的访客 `turns += 1`、`due = Rules.should_leave(s, cid, turns, budget)`；新到场者当回合不计数（R-DIR:597-603）。当 `due` 为真时，下次 PB 把该访客放进 `due` 字典（R-DIR:511-514），由 `Notes.compose` 生成“顺势告辞”提示并记入 `result.offered`（R-NOTES:174-219）；随后该回合 GS 若正常结算，`_offered` 中的 `cid` 被 `_release(cid, "farewell", s)` 释放（R-DIR:593-596）。 | **已验证可用** | R-DIR:511-514、593-603、956；R-NOTES:174-219 |
| 停留预算公式 | `Rules.stay_budget(base_value, trait_mult, relation)`；`Store.STAY_BUDGET := {"min": 2.0, "max": 8.0}` | `mult`：`熟人` 1.3、`生面孔` 0.7、其他 1.0；结果 `clampf(base * trait_mult * mult, min, max)` | **已验证可用** | R-ENG:188-190；R-STORE:22 |
| 离场概率/判定 | `Rules.leave_probability(turns, budget)`；`Rules.should_leave(s, cid, turns, budget)` | `turns <= 2` → `0.0`；`budget <= 2.0` → `1.0`；否则 `(turns - 2.0) / (budget - 2.0)` 截断到 `[0,1]`。`should_leave` 用确定性 RNG：`seed = seed_for(s)`，再 `rng.state ^= hash("farewell|" + cid)`，返回 `rng.randf() < p` | **已验证可用** | R-ENG:192-205 |
| 原生退场信号（AI 输出） | `ai["chat_flow_control"]["departed_chars"]`（数组） | `_on_gs_turn` 每回合读取；元素为 String 时逐个 `_release(cid, "departed", _last)`；`chat_flow_control` 不是 Dictionary 或 `departed_chars` 不是 Array 时置 `reason = "bad_departure_data"`（本回合跳过后续抽卡） | **已验证可用** | R-DIR:568-575；S-STR:2379-2380 |
| 原生退场状态字段 | `chat_flow_control.departed_chars`、`active_portraits`、`scene_presence_overrides` | 字符串表仅见键名；AI 输出结构见 S-STR:2379-2381；`active_portraits` 与 `scene_presence_overrides` 在落盘键块中（S-STR:3572、3483） | **已验证可用**（键名）；原生读写实现 **未验证** | S-STR:2379-2381、3483、3572 |
| 原生“访客停留时长 / 剩余回合倒计时”字段 | 在 S-STR 中检索停留/剩余/倒计时/退场相关键名，未见独立字段；`ScheduleManager` 侧仅见瞬时标记 `proactive_visitor_char`、`road_encounter_char`（参考 MOD 在 `sm.get` 读取）及 `GameState.proactive_visitor` / `proactive_conf_char` / `proactive_conf_stage` | 无原生倒计时字段证据 | **确认不存在**（字符串表与参考源码范围内）；原生内部实现 **未验证** | S-STR:3619-3621；`mods-src/东方沙盒_畅行无阻_交谈自动道别移动_v1.00/mods/free_travel_game_state.gd:87,90`；S-SPIKE:17 |
| 刚离场冷却 | `GameState.recently_departed_until`（参考 MOD 在 `gs.get` 读写）；`GameState.is_recently_departed(cid)`（参考 MOD 先 `has_method` 再 `call`；本仓 `world.gd` 亦如此调用） | 参考 MOD 在 `summon.gd` 读取该字典并擦除/写入冷却时间戳；本仓 `World.availability` 用 `is_recently_departed(cid)` 判 `blocked[cid] = "departed"` | **未验证**（原生定义不在 S-STR；仅参考 MOD 消费与仓内只读调用实证） | S-GM:`gm/features/summon.gd:196,225,376,396,541`；`gm/gm_place.gd:465`；R-WORLD:450、460、467-468 |

### 2.2 是否存在可安全延后 1 回合退场的官方字段或方法；破坏原生日程的风险点

| 问题 | 结论 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 原生官方“延后 1 回合退场”字段/方法 | 在 S-STR、mods-src、framework、huijuan-framework 检索无此类接口；`try_sync_npc_arrival` 只用于拉入，不用于续留；没有 `extend_stay`/`postpone_departure`/`stay_turns` 等键名或调用 | **确认不存在**（给定参考范围内） | S-STR 检索；参考源码检索；S-GDC |
| 可行的现成替代（非原生“延后”，是导演侧不改原生倒计时的做法） | 导演侧唯一“倒计时”是 `_stays[cid].turns/budget/due`，完全由本仓维护；延后 1 回合可直接不改 `due`/不释放 `cid`（但本报告只盘点现状，不改代码）。若要让原生不触发退场，现有可控信号只有 `chat_flow_control.departed_chars`（AI 输出）；导演无法阻止原生自己决定让某角色离场（原生内部逻辑 **未验证**） | **已验证可用**（导演侧机制）；原生侧 **未验证** | R-DIR:511-514、568-603；S-STR:2379-2380 |
| 风险点 1：直接改 `active_portraits` | `active_portraits` 是原生在场立绘表：小帮手 `teleport.gd:1193-1209` 结算后整体重写；框架桥 `GensokyoFrameworkBridge.gd:8078` 读取；参考 MOD `force_portraits/fp_engine.gd:533,680` 直接 `gs.set("active_portraits", ...)`（`v1.5_BACKLOG.md:30` 明令严禁使用 `ForcePortraitsModUI` 路线）。贸然改会被原生/其他 MOD 重写或清掉 | **已验证可用**（风险证据） | `mods-src/多用途车万小帮手_v1.3.0_纯净脱钩版/mods/gm/features/teleport.gd:1193-1209`；`framework/godot_bridge/GensokyoFrameworkBridge.gd:8078,9122-9123`；`mods-src/东方沙盒_全员立绘强制登场MOD_v1.0/mods/force_portraits/fp_engine.gd:533,680` |
| 风险点 2：直接改 `scene_presence_overrides` | 参考 MOD `teleport.gd:1077-1079` 切场景时清空 `scene_presence_overrides`；导演自身以“表内 `cid` 为 Dictionary”判断到场，并在释放时按签名比对擦除（`_erase_owned`）；若原生/其他 MOD 换表或改条目，绑定即失效 | **已验证可用**（风险证据） | `teleport.gd:1077-1079`；R-DIR:258-272、916-923 |
| 风险点 3：改 `recently_departed_until` / `is_recently_departed` | 参考 MOD 把 `recently_departed_until` 当冷却字典读写；本仓 `World.availability` 会因此把角色判为 `departed` 并排除来访；误改可能让角色在访客可用性里被过滤或破坏原生冷却 | **已验证可用**（风险证据）；原生默认值 **未验证** | `summon.gd:196,225,376,396,541`；R-WORLD:450、460、467-468 |
| 风险点 4：只靠 `departed_chars` 判退场 | 导演只处理 AI 明确列出的 `departed_chars`；若 AI 漏报而原生内部让角色退场（或反之），导演账本与原生在场表可能不同步；`_release` 仅在 `_director_visitors.has(cid)` 时执行，`_erase_owned` 只在绑定仍匹配时擦表 | **已验证可用**（导演逻辑边界）；原生行为 **未验证** | R-DIR:287-308、568-575 |

### 2.3 玩家对话文本区分“直接对在场角色说话”与“对他人提及该角色名字”的现有数据字段

| 问题 | 结论 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 原生结构化字段（如 `speaker`/`target_char`/`mention`/`addressee`/`dialogue_target`） | S-STR 中未见说话人/受话人/提及对象类字段；AI 输出区可读到的对话相关键只有 `narrative`（S-STR:2377）、`chat_flow_control.departed_chars`（2379-2380）、`portraits`（2381）等；没有“谁对谁说/提到了谁”的结构化字段 | **确认不存在**（S-STR 范围内） | S-STR:2363-2381 |
| 仓内 PB 钩子的玩家输入参数 | `func _on_pb_turn(payload: Dictionary, _player_action: String) -> Dictionary`：`_player_action` 带下划线前缀且函数体内未使用；不参与对话目标判定 | **已验证可用** | R-DIR:486-541（`_player_action` 未出现于函数体） |
| 框架侧玩家动作缓存 | `GensokyoFrameworkBridge.gd` 存在 `_last_player_action_sent` 等框架变量（非原生存档字段，属外部框架进程状态），不能作为原生世界字段依赖 | **未验证**（不在本仓原生字段范围） | S-FW:34、2172、11804 |
| 现有“提及角色名”判定 | `director_engine.gd` 的 `_promise_entries` / `hook_bonuses` 用句子级匹配：角色全名（长度≥2 且不等于 cid）出现在句子里，或用 `_bounded` 做 ASCII 标识符边界匹配 `cid`；命中多个角色时该句归属清空（owner="" 并 break）。该逻辑只看“句子是否含名字”，**无法区分直接称呼还是向他人提及** | **已验证可用**（仅能做名字命中）；区分语义 **确认不存在** | R-ENG:210-217、639-653 |
| AI 声明在场名单 `cast_sync_cast` | 属于 AI 输出声明的“本回合在场/出场名单”（notes 提示 AI 在 `cast_sync_cast` 列出角色），不是玩家话语的受话人字段；`v1.5_BACKLOG.md:7,10` 也把语义理解（含当事主语归属、旁观者排除）划给外围伴生信箱 | **未验证**（非本任务 4 个参考目录，仅仓内提示词可见） | R-NOTES:201；`v1.5_BACKLOG.md:7,10` |

---

## 3. 未核验原生世界与关系字段

> 统一前提：S-STR 的 3480-3621 是 `GameState` 存档持久化键名块；这些键名可证实存在，但 `game_state.gdc` 不可读函数体，故**类型、默认值、缺失/未触发返回值、刷新时机均为 `未验证`**，除非参考 MOD 有直接读取代码可作旁证（旁证只说明 MOD 如何消费，不等于本体保证）。表中“缺失态”一律按任务要求：**缺数据即 `pending`，不猜测**。

### 3.1 文文新闻（`bunbunmaru_*`）

| 字段/方法 | 宿主与证据 | 类型/默认/缺失态 | 三态 |
| :--- | :--- | :--- | :--- |
| `bunbunmaru_issue_num` | S-STR:3496（`GameState` 落盘键块）；运行时由 `ScheduleManager` 读取：`sm.get("bunbunmaru_issue_num")`（`news.gd:66,92,139`） | `news.gd` 侧按 `int()` 转换；原生默认值 **未验证** | **已验证可用**（键名+宿主读取）；类型/默认 **未验证** |
| `bunbunmaru_last_day` | S-STR:3497；`news.gd:144` 按 `int()` 读 | 同上 | 同上 |
| `bunbunmaru_headline` | S-STR:3498；`news.gd:145` 按 `str()` 读；`harem_schedule_manager.gd:26` 写 `bunbunmaru_headline` | 同上 | 同上 |
| `bunbunmaru_body` | S-STR:3499；`news.gd:146` 按 `str()` 读 | 同上 | 同上 |
| `bunbunmaru_bounty` | S-STR:3500；`news.gd:147` 按 `str()` 读 | 同上 | 同上 |
| `refresh_bunbunmaru_issue(cur_day: int = -1, force_scandal: String = "") -> void` | `harem_schedule_manager.gd:23-26` 覆写并 `super.refresh_bunbunmaru_issue(cur_day, force_scandal)`；`incident_game_state.gd:462-467` 先 `sm.has_method("refresh_bunbunmaru_issue")` 再 `sm.call("refresh_bunbunmaru_issue", day, headline)` | 默认参数 `-1`/`""` 见覆写签名；原生实现 **未验证** | **已验证可用**（方法名与调用约定）；原生函数体 **未验证** |
| `suppressed_news_topics` | S-STR:3480（落盘键块） | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `OPEN_BUNBUNMARU` | S-STR:3023（模板/动作键名） | 语义 **未验证** | **已验证可用**（键名） |
| 文文新闻历史存档 | `news.gd` 注释明确“《文文。新闻》由 ScheduleManager 每两天刷新一期，但只留「当前一期」，旧一期会被覆盖、没有历史存档”；参考 MOD 另存 `user://gm_terminal_news.json` 才保留历史 | — | **确认不存在**（原生旧期历史） |

### 3.2 告示栏与私人委托

| 字段/方法 | 宿主与证据 | 类型/默认/缺失态 | 三态 |
| :--- | :--- | :--- | :--- |
| `village_board_day` | S-STR:3501（`GameState` 落盘键块） | **未验证** | **已验证可用**（键名）；宿主/类型/默认 **未验证** |
| `village_board_quests` | S-STR:3502（同上） | **未验证** | 同上 |
| `commissions` | S-STR:3601（落盘键块） | **未验证** | 同上 |
| `create_commission` | S-STR:2673（AI 写入指令区，邻域 `『委托告示栏』` S-STR:2711） | 参数结构/返回/副作用 **未验证** | **已验证可用**（指令键名）；签名 **未验证** |
| `active_commissions` | 既有 `research/v1_2_interface_probe.md` 提及的运行时字段（前序探针记录）；本次 S-STR 未检索到同名键 | **未验证** | **未验证** |
| 参考 MOD 消费点 | 在 `mods-src/`、`framework/`、`huijuan-framework/` 检索 `village_board` 无命中；`commissions` 未见消费点 | — | **确认不存在**（给定参考源码内无消费点） |

### 3.3 宴会倒计时

| 字段/方法 | 宿主与证据 | 类型/默认/缺失态 | 三态 |
| :--- | :--- | :--- | :--- |
| `next_sdm_banquet_day` | S-STR:3598（`GameState` 落盘键块） | **未验证**（键名存在，但参考 MOD 不直接读取它，只调用方法） | **已验证可用**（键名）；宿主/类型/默认 **未验证** |
| `next_shrine_banquet_day` | S-STR:3599（同上） | 同上 | 同上 |
| `player_banquet` | S-STR:3595（落盘键块） | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `spouse_banquet_notices` | S-STR:3594（落盘键块） | **未验证** | 同上 |
| `ScheduleManager.is_sdm_banquet_day(day)` / `is_shrine_banquet_day(day)` | `CrowBanquetModUI.gd:79-82` 通过 `schedule.call(&"is_sdm_banquet_day", event_day)` / `is_shrine_banquet_day` 调用并转 `bool` | 返回 bool（调用侧）；原生函数体 **未验证** | **已验证可用**（方法名与调用）；函数体 **未验证** |
| 固定周期活动（参考 MOD 自算，不是字段） | `CrowBanquetModUI.gd:84-87`：`event_day % 15 == 0`（永远亭万象展）、`event_day % 30 == 28`（岁时大祭典）；`:3,58` 醒来时间 `360` 分钟 | 参考 MOD 逻辑 | **已验证可用**（参考 MOD 逻辑） |
| 直接读取“宴会倒计时”数值的参考实现 | 参考源码无直接读 `next_*_day` 的调用点 | — | **确认不存在**（给定参考源码内） |

### 3.4 爽约 / 嫉妒 / 信物

| 字段/方法 | 宿主与证据 | 类型/默认/缺失态 | 三态 |
| :--- | :--- | :--- | :--- |
| `stood_up_records` | S-STR:3484（`GameState` 落盘键块）；`v1_2_interface_probe.md` 列为运行时在场/关系字段 | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `scene_presence_overrides` | S-STR:3483（落盘键块）；导演在 `sm`/`gs` 两侧读取为 Dictionary 表（R-DIR:210-218） | 导演侧按 `Dictionary` 使用；原生默认 **未验证** | **已验证可用**（键名+导演侧类型约定）；默认 **未验证** |
| `played_canon_id` | S-STR:3503（落盘键块）；R-DIR:245 用 `gs.get("played_canon_id")` 判宿主保留 | 导演侧按 String 比较 | **已验证可用**（键名+导演侧使用）；默认 **未验证** |
| `just_kept_date_chars` | 前序 `v1_2_interface_probe.md` 提及；本次 S-STR 未检索到同名键 | **未验证** | **未验证** |
| 爽约相关原生信号 | 无单一“爽约”字段；可关联的只有 `stood_up_records`（键名）、`recently_departed_until`/`is_recently_departed(cid)`（参考 MOD 读取/调用，见 §2.2） | **未验证** | **未验证**（原生语义）；键名存在 **已验证可用** |
| `jealousy` | S-STR:3515（`GameState` 落盘键块）；`profile.gd:1121` 读取 `gs.get("jealousy")` 并按字典遍历输出“醋意 %d”；`harem_game_state.gd:151-156,169` 以 `jealousy.keys()`、`get_jealousy_cap(cid)` 操作字典；`JealousyPregnancyModUI.gd:781` 读 `cheating_suspicion` 并调用 `add_jealousy` | 参考 MOD 侧为 `Dictionary`（cid→数值）；原生默认/上限 **未验证** | **已验证可用**（键名+参考消费）；类型/默认 **未验证** |
| `cheating_suspicion` / `cheating_count` / `last_lover_interact_day` / `last_lover_interact_day` | S-STR:3518、3519、3516（落盘键块）；`JealousyPregnancyModUI.gd:781` 读 `cheating_suspicion` | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `char_gifted_keepsakes` | S-STR:3487（落盘键块）；`equip_overhaul_game_state.gd:203-205` 读取并按 `Dictionary` 遍历（cid→信物数组） | 参考 MOD 侧为 `Dictionary`；原生默认 **未验证** | **已验证可用**（键名+参考消费）；类型/默认 **未验证** |
| `record_gifted_keepsake` | S-STR:2652（AI 写入指令区，邻域键 `item`/`usage`/`room`/`wear`/`carry` 在 2653-2657） | 参数结构/副作用 **未验证** | **已验证可用**（指令键名）；签名 **未验证** |

### 3.5 随身物品 / 醉酒 / 体力

| 字段/方法 | 宿主与证据 | 类型/默认/缺失态 | 三态 |
| :--- | :--- | :--- | :--- |
| `pocket_items` | S-STR:3559（落盘键块）；`ItemEditorModUI.gd:327,360-367` 以 `gs.get("pocket_items")` 读并 `as Dictionary` 后回写 | 参考 MOD 侧为 `Dictionary`；原生默认 **未验证** | **已验证可用**（键名+参考消费）；类型/默认 **未验证** |
| `key_items` | S-STR:3560；`ItemEditorModUI.gd:332,369-376` 同样按 `Dictionary` 读写 | 同上 | 同上 |
| `max_pocket_size` | S-STR:3558（落盘键块） | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `placed_scene_items` / `placed_scene_permanent` | S-STR:3509、3510（落盘键块） | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| 背包写接口 | `ItemEditorModUI.gd:343-344` 先 `gs.has_method("add_inventory_item")` 再 `gs.call("add_inventory_item", item_name, count, is_key)`；`:356-357` `remove_inventory_item`；S-STR:3713 `upgrade_max_pocket_to`、3718-3720 `add_items`/`place_in_scene`/`keep_in_scene`、3739 `take_from_scene` | 参考 MOD 侧存在 `add_inventory_item`/`remove_inventory_item` 方法；原生实现/默认 **未验证** | **已验证可用**（方法名与调用）；函数体 **未验证** |
| `drunk_level` | S-STR:3492（落盘键块）；`drunk_delta` S-STR:2398（AI 数值增量键），模板示例 S-STR:3418、3429 使用 `drunk_delta = 12/18` | 参考源码（mods-src）检索 `drunk_level`/`drunk_delta` 无消费点；类型/范围/默认 **未验证** | **已验证可用**（键名）；类型/默认/消费点 **未验证** |
| `stamina` | S-STR:3552（落盘键块）；`stamina.gd:89,99,121,130-131,142,145` 以 `int(gs.get("stamina"))` 读取、`gs.set("stamina", ...)` 写入；注释 `:5` 说明原版结算 `clampi(stamina + s_delta, 0, max)`；`gs.call("get_max_stamina")` 取上限 | 参考 MOD 侧为 `int`，范围 `[0, max]`（注释所述原版行为）；原生默认值 **未验证** | **已验证可用**（键名+参考消费）；默认 **未验证** |
| `stamina_delta` / `stamina_change` | S-STR:2359、2358（AI 输出区） | 数值增量语义（前序探针/模板旁证） | **已验证可用**（键名） |

### 3.6 天气 / 子地点 / 到访次数

| 字段/方法 | 宿主与证据 | 类型/默认/缺失态 | 三态 |
| :--- | :--- | :--- | :--- |
| `current_weather` | S-STR:3542（落盘键块）；`GensokyoFrameworkBridge.gd:9120-9121,12183` 用 `"current_weather" in gs` 后 `str(gs.get("current_weather"))` | 参考框架按 String 读取；原生默认 **未验证** | **已验证可用**（键名+参考消费）；类型/默认 **未验证** |
| `initial_weather` / `initial_time_mins` / `initial_outfit` | S-STR:3792-3794 | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `current_node` | S-STR:3466（落盘键块）；`teleport.gd:132` `str(gs.get("current_node"))`、`:1057` `gs.set("current_node", nid)`；框架桥 `:9118-9119,12166` 读取 | 参考 MOD 按 String 读写；原生默认 **未验证** | **已验证可用**（键名+参考消费）；类型/默认 **未验证** |
| `current_sub_spot` | S-STR:3467（落盘键块）；`teleport.gd:137,1058`；框架桥 `:12160`；AI 写入键 `update_sub_spot_to` S-STR:2375、`leave_current_sub_spot` S-STR:2374 | 同上 | 同上 |
| `node_visit_counts` | S-STR:3589（落盘键块）；`teleport.gd:1084-1086` `var nv = gs.get("node_visit_counts")` 后 `nv[nid] = int(nv.get(nid, 0)) + 1` | 参考 MOD 按 `Dictionary[node_id → int]` 递增；原生默认 **未验证** | **已验证可用**（键名+参考消费）；类型/默认 **未验证** |
| `node_cooldown_mins` / `known_locations` / `roam_plan` / `future_roam_plans` / `pending_travel` | S-STR:3590、3578、3592、3593、3591（落盘键块） | **未验证** | **已验证可用**（键名）；类型/默认 **未验证** |
| `daily_roam_plan` | 导演 `_on_pb_turn` 从 `sm.get("daily_roam_plan")` 读取（R-DIR:526）；`peek.gd` 读取 `daily_roam_plan` 行字段（`start/end/sub_spot/reason/...`） | 导演侧按 Variant 透传给提示词；结构 **未验证** | **已验证可用**（读取点）；结构/默认 **未验证** |

---

## 4. 原生 `memory_hooks` 结构与过期边界

### 4.1 写入来源、条目结构、键名与文本模式

| 项 | 结论 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 宿主与容器类型 | `GameState.memory_hooks`，`Array`（元素为 `String`）；落盘键 `memory_hooks` 在 S-STR:3573 | **已验证可用** | S-STR:3573；S-PRE:63；R-DIR:525；R-WORLD:320；`framework/godot_bridge/GensokyoFrameworkBridge.gd:4015-4016` |
| 条目是否有对象键名/结构化字段 | 无。条目是纯字符串；字符串表与参考源码中均无 `memory_hooks` 条目的字段名（如 title/date/due）；导演 `_promise_entries` 与参考 MOD 均直接遍历字符串 | **确认不存在**（对象键名/结构化字段） | R-ENG:608-658；S-EQUIP:194-196；S-PRE:129-145 |
| 写入来源 1：AI 输出 `state_and_memory_updates.add_memory_hooks` | S-STR:2399（AI 输出区，邻域 `remove_memory_hooks` :2395）；导演提示词要求 AI 在形成具体约定时写入该键（R-NOTES:210）；异变 MOD 读取 `state_upd.get("add_memory_hooks", [])` 侦测结案信号（S-INC:1248-1252）；官方保留键清单含该键 | **已验证可用** | S-STR:2395,2399；R-NOTES:210；S-INC:1248-1252；`research/four_mods_reference_audit.md:28` |
| 写入来源 2：AI 输出 `remove_memory_hooks` | S-STR:2395（AI 输出区） | **已验证可用**（键名）；原生实现 **未验证** | S-STR:2395 |
| 写入来源 3：参考 MOD 直接向内部数组追加 | 异变 MOD 在 `memory_hooks` 数组上 `append` 结案钩子，模板含 `第%d日` 过去式（如“异变史诗：第%d日以【…】终结了…”）；导演前序探针实测 `gs.get("memory_hooks")` 返回内部数组引用，`append` 可注入哨兵；`gs.set("memory_hooks", ...)` 会被忽略，但框架桥做备份/恢复时调用 `gs.set("memory_hooks", c_hooks)` | **已验证可用**（参考 MOD/框架代码与 S-PRE:63 实测） | S-INC:1026-1027；S-PRE:63；S-FW:4015-4016,4110-4112,4148-4149 |
| 写入来源 4：框架去重 | `context_compressor.py:429-...` `dedup_memory_hooks`：去空白、跳过空串、去标点后取前 24 字符（长度<12 取全文）作指纹保序去重；非 str 元素原样保留 | **已验证可用**（框架侧） | `framework/core/context_compressor.py:429-...`；`huijuan-framework` 同名文件 |
| 原生写入实现细节（去重、上限、截断、时间格式规范化） | `game_state.gdc` 无函数体；只能看到字符串模板与真实样本统计 | **未验证** | S-GDC；S-PRE:125-149 |
| 日期/天数文本模式 | S-STR 模板：`第%d天：%s`（S-STR:2434，位于 `memos` 邻域 :2433，不能直接认定为 hooks 模板）；`%s·第%d日(总第%d天) %02d:%02d [%s]`（时间/记录模板，S-STR:2089）；`%s(第%d天)`（S-STR:4121）；过去式 `第%d日`（S-STR:4133、4202）；`第%d天：目睹…`（S-STR:4237） | **已验证可用**（模板存在） | S-STR:2089、2433-2434、4121、4133、4202、4237 |
| 真实样本日期分布（前序真机探针，291 条非空 hooks，23 份近期存档/快照） | `明日(第N天)`/`明天(第N天)` 28 条；裸 `第N天` 0 条；`第N日` 22 条（22/22 同时命中过去词）；无日期 241 条 | **已验证可用**（引用前序真机统计） | S-PRE:129-138；S-LOG:515 |
| 仓内现有日期解析 | `notes.gd:28` `_date := RegEx.create_from_string(r"(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]")`；`_done` 完成标记正则 :29；仅在 `_promise` 中筛“带明日日期且未完成”的钩子（:101-115）。`director_engine.gd` 的 `_promise_entries`/`hook_bonuses` 不解析日期，只按完成标记去重 + 名字归属 + `HOOK_WINDOW_SIZE` 截取末尾窗口（R-ENG:226、608-658；R-STORE:23） | **已验证可用** | R-NOTES:28-29、79-115；R-ENG:226、608-658；R-STORE:23 |

### 4.2 过期边界与 `pending` 跳过条件

| 场景 | 建议边界（按证据） | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 原生轨：识别到期日 | 只对明确匹配 `(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]` 的条目计算到期日（样本中日期型 100% 为该写法）；**禁止用裸 `第(\d+)天`**：会命中 28 条“明日(第N天)”和任意过去式句子 | **已验证可用** | S-PRE:133-149；R-NOTES:28 |
| 缺日期/旧格式钩子 | 不匹配日期正则的条目（无日期 241 条、过去式 `第N日` 22 条、任何新写法）一律按 `pending` 跳过，不猜测到期日；过去式 `第N日` 不参与过期判断 | **已验证可用**（口径） | S-PRE:138-149；`v1.5_BACKLOG.md:40-41` |
| 完成/取消标记 | 带 `[x]`、`✅`、`【完成】`、`[完成]`、`已完成`、`已办结`、`已履行`、`已兑现`、`已解决`、`已取消`、`已结束` 的条目视为已关闭，不进入未履约池；去重后同名关闭项会压制未关闭项 | **已验证可用**（仓内逻辑） | R-ENG:232-244、622-634；R-NOTES:29 |
| 归属边界 | 钩子按句子拆分后匹配角色全名或边界化 `cid`；一句命中多个角色则整句不归属；无法归属的钩子不产出 promise 条目 | **已验证可用**（仓内逻辑） | R-ENG:639-657 |
| 窗口边界 | `_promise_entries`/`hook_bonuses` 只取 `hooks.slice(max(0, size - HOOK_WINDOW_SIZE))`，`HOOK_WINDOW_SIZE := 16`；窗口外的旧钩子不参与（视为未处理/pending） | **已验证可用** | R-ENG:223-226、612-615；R-STORE:23 |
| `consumed_hooks` 损坏 | `consumed_hooks_corrupt` 为真时 `hook_bus` 直接返回 `[]`（fail-closed，所有钩子按 pending 拦截） | **已验证可用** | R-ENG:663-665 |
| 外部伴生信箱条目过期条件 | `store.gd:1342-1388` 读取 `user://mods/gensokyo_director_external_hooks.json`：要求 `schema_version == 1`、`hooks` 为 Array；逐条要求 `hook_id`(String≤128)、`char_id`(identifier)、`type`(String≤64)、`summary`(String)、`source_day`/`expires_day`(整数)、`source_total_mins`/`hist_len`(整数，缺省 -1/0)。`hook_bus` 中跳过：`expires_day < day`（已过期）、`source_day > day`（未来条目）、`source_total_mins > total`（未来时间戳）、已 `consumed`、`type` 为空、角色不在当前 people 表 | **已验证可用** | R-STORE:1342-1388；R-ENG:676-697 |
| 结构化 `due_day`（可选伴生轨） | `v1.5_BACKLOG.md:41` 约定外部信箱条目可携带整型 `due_day` 做 `current_day > due_day`；当前 `store.gd:external_hooks()` 与 `hook_bus()` 只处理 `expires_day`，**未见 `due_day` 读取** | **未验证**（尚未实现；属 v1.5 待做） | `v1.5_BACKLOG.md:41`；R-STORE:1342-1388；R-ENG:682-689 |

---

## 5. 官方写入型底层指令与副作用

### 5.1 `spawn_rumor` / `set_temp_mood`（前序真机实测，已验证）

| 指令 | 精确格式（AI 输出 `state_and_memory_updates` 下） | 落盘/写入位置 | 已知副作用 | 三态 | 证据 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `spawn_rumor` | 字符串（15~30 字事件摘要）或 `null`；坏类型（如整数）静默忽略，不报错、不写脏数据 | 写入 `ScheduleManager.active_rumors`（运行时对象键：`topic` String、`source` String、`holders` Dictionary[char_id→int]、`day` int/float；运行时可选 `discussed_by` Array[String]）。**不写 `GameState.rumors`；前序实测 `GameState` 没有 `rumors` 属性**。存档键名 `rumors` 在 S-STR:3600（`GameState` 落盘键块，与运行时属性不是同一层，注意口径） | 实测未清空 `ScheduleManager.scene_presence_overrides` 哨兵、未清 `memory_hooks` 哨兵；参考 MOD 无直接消费点 | **已验证可用** | S-PRE:12、17-72；S-LOG:515；S-STR:2638、3600；S-ROSTER:307；S-SPIKE:28 |
| `set_temp_mood` | `{"char_id": 已存在 ASCII 角色 ID, "mood": 非空短字符串}` 或 `null`；传字符串等坏类型静默忽略；未知 `char_id` 静默忽略不建键 | 写入 `GameState.char_temp_moods`（Dictionary，键为 char_id，值为 mood 字符串；S-STR:3506）；`mood` 键名 S-STR:2636，默认示例 `"平静"` S-STR:2637 | 实测未清日程覆盖表、未清 `memory_hooks`；其他键未见变化；旧键保留仅列早期观察，未作硬结论；消费点 `peek.gd:473-478`、`profile.gd:1116` | **已验证可用** | S-PRE:12、17-72；S-LOG:515；S-STR:2635-2637、3506；S-SPIKE:27 |
| `ScheduleManager.create_rumor(topic, witnesses, from_player = true) -> void` | 前序探针记载的方法（`research/v1_2_interface_probe.md`；S-ROSTER 记 `witnesses: Array[String]`，两份记录类型写法不一致） | 写入 `active_rumors`（前序探针确认结构同 `spawn_rumor`） | **未验证**（本次无源码可复核） | **未验证**（本次复核）；前序探针记录见注 | S-SPIKE / `research/v1_2_interface_probe.md`；S-ROSTER |

### 5.2 `modify_npc_schedule`（仅有字符串证据，未验证）

| 项 | 内容 | 三态 | 证据 |
| :--- | :--- | :--- | :--- |
| 指令键名 | `modify_npc_schedule` 出现在 `companion_control` 邻域（`companion_control` S-STR:2509；`leave_wait_spots` :2510；`modify_npc_schedule` :2511） | **已验证可用**（键名） | S-STR:2509-2511 |
| 邻域可能相关键名 | `action` :2512、`replace` :2513、`cancel` :2514、`day_offset` :2515、`char_id` :2516、`node_id` :2517、`sub_spot` :2518、`leave_companions` :2519；后续模板含“按约定先在『%s』准备/等候”“暂别分头”“同伴离队”“同行结束”“随行暂歇”（S-STR:2520-2531）与 `dismiss_companion` :2525、`set_companion` :2532 | **已验证可用**（键名存在） | S-STR:2509-2532 |
| 精确参数签名、允许的 `action` 枚举、`day_offset` 方向/单位、对日程表的具体改写方式、落盘位置、是否“取消日程整包清空” | 无 `ScheduleManager` 函数体；参考 MOD（mods-src / framework / huijuan-framework）检索 `modify_npc_schedule` 无消费点或注释 | **未验证** | S-GDC；参考源码检索无命中 |
| 副作用结论 | 目前**没有**任何“取消日程整包清空”的实证；同样也没有“安全不清空”的实证；按 `v1.5_BACKLOG.md:48` 须单独跑 1 回合真机探针后才能定论 | **未验证** | `v1.5_BACKLOG.md:45-48` |

### 5.3 其他同类写入型官方指令（键名证据；除注明外签名/副作用未验证）

| 指令键 | 邻域/结构键 | 落盘或关联键 | 三态 | 证据 |
| :--- | :--- | :--- | :--- | :--- |
| `sync_npc_arrival` | `move_with_chars`、`until_total_mins`、`reason` | 运行时写入 `scene_presence_overrides`（导演侧判据，见 §1） | **已验证可用**（键名）；签名/副作用 **未验证** | S-STR:2586-2589；S-SPIKE:19 |
| `trigger_danmaku` | `force_move_to`、`opponent_id`、`mode`、`sparring` | `danmaku_state`（S-STR:3533） | **已验证可用**（键名）；签名 **未验证** | S-STR:2564-2568、3533 |
| `set_career_tag` / `add_reputation_tags` / `remove_reputation_tags` | 邻域关系定调模板（S-STR:2617-2634） | `reputation_tags`（S-STR:3574）等 | **已验证可用**（键名）；签名 **未验证** | S-STR:2617-2632 |
| `set_house_level` | 邻域 `人间之里有房良民` 等 | `house_level`（S-STR:3602） | **已验证可用**（键名）；签名 **未验证** | S-STR:2645-2648、3602 |
| `grant_new_shop` | `category` | `owned_shops`（S-STR:3606） | **已验证可用**（键名）；签名 **未验证** | S-STR:2649-2650、3606 |
| `resolve_active_incident` | — | `active_incident` / `last_incident_end_day`（S-STR:3490-3491） | **已验证可用**（键名）；签名 **未验证** | S-STR:2651、3490-3491 |
| `record_gifted_keepsake` | `item`、`usage`、`room`、`wear`、`carry` | `char_gifted_keepsakes`（S-STR:3487） | **已验证可用**（键名）；签名 **未验证** | S-STR:2652-2657、3487 |
| `set_address_as` | `call`；模板含“称呼改口” | `char_address_as`（S-STR:3485） | **已验证可用**（键名）；签名 **未验证** | S-STR:2658-2661、3485 |
| `create_commission` | 邻域 `『委托告示栏』` | `commissions`（S-STR:3601） | **已验证可用**（键名）；签名 **未验证** | S-STR:2673、2711、3601 |
| `upgrade_max_pocket_to` | — | `max_pocket_size`（S-STR:3558） | **已验证可用**（键名）；签名 **未验证** | S-STR:3713、3558 |
| `add_items` / `place_in_scene` / `keep_in_scene` / `take_from_scene` | 邻域 `permanent`、`is_facility` | `pocket_items` / `placed_scene_items` / `placed_scene_permanent` | **已验证可用**（键名）；签名 **未验证** | S-STR:3718-3720、3739、3509-3510、3559 |
| `promote_power_tier_to` / `unlock_flight` | — | 能力/属性状态 | **已验证可用**（键名）；签名 **未验证** | S-STR:3747、3751 |
| `stat_exp_gains` | — | `stat_exp`（S-STR:3556） | **已验证可用**（键名）；签名 **未验证** | S-STR:3761、3556 |
| `add_inventory_item` / `remove_inventory_item` | — | `pocket_items` / `key_items` | **已验证可用**（参考 MOD 调用）；函数体 **未验证** | S-ITEM:343-344、356-357；S-STR:3559-3560 |

**副作用汇总口径**：`spawn_rumor` 与 `set_temp_mood` 有真机实测“不清日程覆盖表、不清记忆钩子、坏类型静默忽略”的硬结论（S-PRE:45-63、S-LOG:515）；其余写入键在给定参考源码中均无函数体与真机探针记录，统一 **未验证**，不能据此推断“安全”或“会整包清空”。

---

## 6. Wave 0 静态表纯 JSON 迁移前置盘点

> 任务书禁止运行/构建，以下均为静态只读盘点（`已验证可用`）；运行态全量回归与 `.pck` 打包未执行（`未验证`）。

### 6.1 四张表条目数、常量结构与行号

| # | 源文件 | 实测行数 | 常量/结构 | 条目数 | 关键行号 | 备注 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | `mods/gensokyo_director/taste_fallback_db.gd` | 1,619 行（`v1.5_BACKLOG.md:15` 记 1,620 行） | `const DB := {...}`，**字面量本身 JSON 兼容**（可用 `json.loads` 直接解析）：顶层键 `schema_version`（`"1.2"`）、`archetype_defaults`、`id_alias_map`、`profiles` | `archetype_defaults` 5（`嗜酒`/`吃货`/`文艺雅趣`/`孩童心智`/`default`）；`id_alias_map` 74；`profiles` 67（每条 4 键 `likes_food/dislikes_food/likes_drinks/source`；`source`：`mystia_official` 44、`custom_supplement` 23） | `const DB` :6；`schema_version` :7；`archetype_defaults` :8；`id_alias_map` :87；`profiles` :163 | 文件头注释 :2-4：由 JSON 原样生成、须保持 JSON 兼容、`card_tester.py --taste-db` 会直接解析比对 |
| 2 | `mods/gensokyo_director/indoor_spots_v1_1.gd` | 121 行（`v1.5_BACKLOG.md:16` 记 122 行） | 9 个只读常量表 + 1 条提示字符串 + 2 个静态纯函数（`is_bath_same_gender_spot(sub_spot)`、`classify_indoor_state(node_id, sub_spot)`） | `INDOOR_NODES` 2（:5）；`PRIVATE_ROOMS` 16（:10）；`PRIVATE_KEYWORDS` 6（:29，`Array[String]`：私室/卧室/主卧/寝室/闺房/寝殿）；`BATH_SPOTS_PUBLIC` 2（:33）；`BATH_SPOTS_PRIVATE` 2（:38）；`BATH_SPOTS_INDOOR` 5（:43）；`LODGING_INDOOR_SPOTS` 12（:51）；`PUBLIC_INDOOR_SPOTS` 31（:66）；`OUTDOOR_EXPLICIT_SPOTS` 1（:100）；`INDOOR_LIGHT_HINT`（:104，单条字符串） | 函数 :106-121 | 函数逻辑依赖表内容，迁移时函数须保留或等价搬运，不可改判定顺序 |
| 3 | `mods/gensokyo_director/store.gd` 中 `OPTION_DEFAULTS.nodes` | 全文件 1,423 行 | `const OPTION_DEFAULTS := {...}` 内 `"nodes": { ... }` 字典；每节点行为 Dictionary | **48 个节点键**（`"nodes": {` :84；键行 :85-133） | 键名范围：`human_village` 起至 `th16_backdoor` 止；行字段用到 `access`（`open`/`secluded`）、`max_tier`、`home_group`、`cluster`、`residents`、`visitor_mode`（`prob`/`whitelist`）、`allowed_visitors`、`local_mult`、`traveler_cap`、`invited_cap` | 同文件 `_coerce_nodes()` :590-634 再次以 `OPTION_DEFAULTS.nodes.duplicate(true)` 作默认底表；`_merge_legacy_regions()` :429 合并旧 `remote.regions` |
| 4 | `mods/gensokyo_director/world.gd` 中 `const ROOM_OWNERS` | 全文件 518 行 | `const ROOM_OWNERS := { 房间显示名 → char_id }` | **17 项**（`const ROOM_OWNERS` :7；条目 :8-14；闭合 :15） | 条目如 `八云紫的方格天顶寝殿→char_yukari_th07`、`蓬莱山辉夜的深闺奥座敷→char_kaguya_th08`、`…`、`稗田邸·阿求的卧室→char_akyuu`、`铃奈庵·小铃的卧室→char_kosuzu`；使用点 `ROOM_OWNERS.get(spot.strip_edges(), "")` :170 | 值全为 ASCII `char_*` 标识；键为中文房间名（JSON 可直接存 UTF-8） |

补充：`store.gd` 已有默认资源机制可参照：`DEFAULTS_DIR := "res://mods/gensokyo_director/defaults"`（:10）、`var defaults_dir`（:288），`content()` 只用它给 `CHARACTERS`/`EVENTS` 释放默认表（:356-390），`read_options()`/`_valid_options_doc()`/`_options_from_doc()` 在 :397-427；`mods/gensokyo_director/defaults/` 现有 `gensokyo_director_characters.json`、`gensokyo_director_events.json`、`narrative_templates.json` 三份 JSON。

### 6.2 全仓引用位置（代码/工具/测试）

| 引用对象 | 位置 | 用途/迁移影响 |
| :--- | :--- | :--- |
| `taste_fallback_db.gd` | `mods/gensokyo_director/taste_bridge.gd:9`（`const Fallback = preload(...)`）；使用 `Fallback.DB.archetype_defaults`（:44）、`Fallback.DB.profiles`（:69、:71、:142）、`Fallback.DB.id_alias_map`（:99） | 迁移后 `taste_bridge.gd` 的 preload 与 `Fallback.DB.*` 访问方式需改为 JSON 加载或保持同名对象接口；`profiles.size()` 日志字段依赖 67 条 |
| `indoor_spots_v1_1.gd` | `mods/gensokyo_director/world.gd:5`（preload）；使用 `Spots.BATH_SPOTS_PUBLIC`（:20）、`BATH_SPOTS_PRIVATE`（:22）、`PRIVATE_ROOMS`（:24）、`PRIVATE_KEYWORDS`（:24）、`classify_indoor_state`（:169）、`is_bath_same_gender_spot`（:171、:236）；`mods/gensokyo_director/notes.gd:12`（preload）、`Spots.INDOOR_LIGHT_HINT`（:206） | 9 张表 + 提示串 + 2 函数均为运行时依赖，需整体等价迁移 |
| `store.gd` `OPTION_DEFAULTS.nodes` | `mods/autoloads/GensokyoDirector.gd:424`（配置缺失回退）；`store.gd:591`（`_coerce_nodes` 默认底表）；`tests/v1_4_r1_r6.gd:168`、`tests/_repro_r2.gd:38`（测试夹具 `nodes`）；`tests/v1_3_r1_r9.gd:514-...`（断言 `nodes.size() == 48` 及具体节点 `traveler_cap` 等） | 测试直接依赖 48 节点及具体数值（如 `bamboo_forest_of_the_lost` 0.25、`eientei` 0.15、`hakugyokurou` 0.15，见 `tests/v1_3_r1_r9.gd:514-...`）；迁移不得改数值 |
| `world.gd` `ROOM_OWNERS` | `world.gd:170`（`sample` 输出 `room_owner_id`）；`tests/v1_3_r1_r9.gd:379-382`（断言阿求卧室→`char_akyuu`、小铃卧室→`char_kosuzu`）；`tests/batch_a_world.gd:47-52`（遍历 `Adapter.Spots.PRIVATE_ROOMS` 验证私室房主无串位、有主私室 15 间） | 键为中文房间名，测试按中文键直接取；迁移须保持键与映射逐项一致 |
| 运行时文件清单/打包 | `tests/v1_4_r1_r6.gd:19-31` `RUNTIME_FILES` 含 `indoor_spots_v1_1.gd`（:24）与 `taste_fallback_db.gd`（:28）；`DEFAULT_PATHS` :32-35、`TEMPLATE_PATH` :40；`tools/pack_pck.py:17`（`DEFAULTS_PREFIX`）、:19（`TEMPLATE_FILE`）、:22-35（显式 `FILES` 含 `indoor_spots_v1_1.gd`:27、`taste_fallback_db.gd`:31）、:36-38（`DEFAULT_PACK_FILES`） | 若迁移后删除/替换 `.gd`，必须同步改 `RUNTIME_FILES`、`FILES` 并把新 JSON 纳入打包显式清单，否则 `.pck` 缺文件或测试清单失败；`tests/v1_4_r1_r6.gd:12` 还检查 `res://dist/gensokyo_director.pck` |
| 测试工具解析 | `tools/gensokyo_director_card_tester.py:2238-2239`（`--taste-db` 注释与 `load_taste_gd(TASTE_DB_PATH)`）、:2825（`natural_sync`）、:2840-2842（`load_taste_gd` 正则 `^const DB := (\{.*?^\})` 直接解析 `.gd` 文本）、:2847-2849（`store_sync` 正则 `^const OPTION_DEFAULTS := (\{.*?^\})`）、:3480（`--taste-db` 参数）、:3514（`store_sync(args.store)`）；`tools/gensokyo_director_card_tester_v13.py` 同行号偏移 1 处（:2237、:2825、:3478 等） | 两个工具目前直接按 `.gd` 源码正则读取；若改为 JSON，需要工具同步支持 JSON 读取或保留兼容入口，否则第 9 组口味检查/配置同步检查会失效 |

### 6.3 “纯 JSON 迁移、零逻辑改动”逐项验收检查点

| 表 | 迁移前基线（用于 Diff=0 对照） | 验收检查点 |
| :--- | :--- | :--- |
| 1. `taste_fallback_db.gd` → `defaults/taste_fallback_db.json` | 用 `json.loads` 解析 `const DB` 得到对象：`schema_version=="1.2"`、`archetype_defaults` 5 键、`id_alias_map` 74 项、`profiles` 67 项（每项 4 键，`source` 44/23） | ① 新 JSON 解析后与旧 `DB` **逐键全等**（含键顺序无关的深度比较；数组顺序也保持，如 `likes_food` 顺序）；② `schema_version` 保持 `"1.2"`；③ `taste_bridge.gd` 的读取结果（`profiles`/`id_alias_map`/`archetype_defaults` 与 `mode/mapped/skipped/fallback` 统计）逐项一致；④ `card_tester.py --taste-db` 第 9 组口味桥接检查通过（或工具已同步 JSON 读取且结果不变）；⑤ 若保留 `.gd` 包装器，确保文件头注释仍提醒 JSON 兼容 |
| 2. `indoor_spots_v1_1.gd` → `defaults/indoor_spots.json` | 9 表计数 2/16/6/2/2/5/12/31/1；`PRIVATE_KEYWORDS` 6 项顺序；`INDOOR_LIGHT_HINT` 原文 | ① 9 表逐键全等（含 `PRIVATE_KEYWORDS` 顺序与 `OUTDOOR_EXPLICIT_SPOTS` 的 `我的私宅院落: true`）；② `INDOOR_LIGHT_HINT` 逐字一致；③ `classify_indoor_state` 对空串/`"主区域"`/户外显式/私室/浴室/住宿/公共室内/关键词/未知九类分支结果与原实现逐分支一致（:110-121）；④ `is_bath_same_gender_spot` 对 `BATH_SPOTS_PUBLIC`/`BATH_SPOTS_PRIVATE` 成员与外部值结果一致（:106-108）；⑤ `tests/batch_a_world.gd:47-52` 的 15 间有主私室与场景三态断言全部通过 |
| 3. `store.gd` 48 节点白名单 → `defaults/node_whitelist.json` | `OPTION_DEFAULTS.nodes` 48 键；每键行字典逐字段（`access/max_tier/home_group/cluster/residents/visitor_mode/allowed_visitors/local_mult/traveler_cap/invited_cap` 按实际存在项） | ① 新 JSON 节点数 = 48，键集合与旧表完全一致；② 每个节点行深度全等（数值类型不漂移：int/float 保持，布尔/数组/字符串一致）；③ `_coerce_nodes()` 合并默认行为不变（未知节点仍回退 `{"access":"open","max_tier":5}`）；④ `tests/v1_3_r1_r9.gd` 的 48 节点与 `traveler_cap` 断言（0.25/0.15/0.15 等）通过；⑤ `tests/v1_4_r1_r6.gd`、`tests/_repro_r2.gd` 夹具读取一致；⑥ `GensokyoDirector.gd:424` 配置缺失回退可用 |
| 4. `world.gd` `ROOM_OWNERS` → `defaults/room_owners.json` | 17 项中文房间名→`char_*` 映射（:8-14） | ① 新 JSON 17 项逐键全等（中文键与 ASCII 值均不变，注意 UTF-8 编码）；② `World.sample` 的 `room_owner_id` 对 17 个房间名全部命中、其余房间返回 `""`（:170）；③ `tests/v1_3_r1_r9.gd:379-382` 与 `tests/batch_a_world.gd:47-52` 通过；④ 若改为运行时 JSON 读取，加载失败时须与原 `ROOM_OWNERS.get(..., "")` 的“缺省空串”语义一致（不得抛错） |
| 公共（4 项都适用） | `v1.5_BACKLOG.md:12-19`：纯数据搬运、零运行逻辑改动；迁移前后跑通全量 v1.3 + v1.4 回归；新 JSON 完整打入 `.pck` | ① 全量 v1.3 + v1.4 回归测试通过且断言未改；② `git diff` 仅含数据文件搬移与加载路径改动，无算法/公式/阈值变化；③ `tools/pack_pck.py` 的 `FILES`/`DEFAULT_PACK_FILES` 与 `tests/v1_4_r1_r6.gd` 的 `RUNTIME_FILES`/`DEFAULT_PATHS` 已同步，`.pck` 内含 4 份新 JSON；④ 隐私/打包校验通过（`pack_pck.py` 自带 `PRIVACY` 正则与读回核验）；⑤ 运行态回归与打包结果本次未执行，按任务书标注 **未验证** |

---

## 附：自检与限制

- 本次只读检索未修改任何 `.gd`/`.py`/`.json`/`.pck`/`AGENTS.md`/`SPEC*.md`/`LOG.md`/`PLAYTEST_ISSUES.md`/`v1.5_BACKLOG.md`；唯一写入文件为 `research/v1_5_stage1_interface_probe.md`。
- 主要限制：`core-src` 无 `ScheduleManager` 源码、无可反编译函数体，故 `try_sync_npc_arrival`、`modify_npc_schedule`、`create_commission`、`record_gifted_keepsake`、`refresh_bunbunmaru_issue`、`is_sdm_banquet_day` 等原生实现细节均为 `未验证`；本报告只依据字符串表键名、参考 MOD 调用点、本仓实现与既有真机探针报告下结论。
- 既有真机探针统计（`memory_hooks` 291 条样本、`spawn_rumor`/`set_temp_mood` 行为）来自 `research/v1_1_preflight.md` 与 `LOG.md:515`，本次未重新运行游戏验证。
