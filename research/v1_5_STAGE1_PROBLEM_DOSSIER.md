# v1_5_STAGE1_PROBLEM_DOSSIER（gensokyo-director v1.5 Stage 1 问题全景与根治待议档案）

- **日期**：2026-12-18
- **状态**：待架构定调（未进入编码，供云端与主人讨论底层系统根治方案）
- **基线**：`v1.4-engine-r3`（`SPEC_v1_4_ENGINE.md`）+ `v1.5_BACKLOG.md` + `PLAYTEST_ISSUES.md` + 本轮 4 份 Stage 1 实证探针

---

## 0. 核心设计原则与红线（已确认）

1. **拒绝“一个特例一个补丁”**：不靠堆砌关键词表、不靠硬编码特定第三方 MOD 的私人字段、不靠越维护越死的白名单。要求给出系统性的底层根治机制。
2. **准入原则倾向「黑名单制」而非「白名单制」**：
   - 默认所有地点开放、默认全图角色可自然相遇，避免退化成“只有少数几个写死地点/人物才能触发”的死板体验；
   - 仅拉黑/关闭极少数明显 OOC 或不可达的硬红线（如极少数见光死/深居角色白天不上闹市、私人卧室不乱闯、被 MOD/季节/宿主明确锁定的角色不强拉）。
3. **本体零依赖红线**：`gensokyo-director` `.pck` 本体永久保持 **100% 纯确定性 GDScript + 静态 JSON 数据驱动**，严禁引入 LLM、HTTP 网络请求、外部进程调用或 `ForcePortraitsModUI`（直接覆写 `active_portraits`）。
4. **可选伴生增强层**：自由文本语义理解（长日记归属、旁观者排除、自动销账、可选整型 `due_day` 换算）统一留在外围伴生信箱（`user://mods/gensokyo_director_external_hooks.json`），缺失或异常一律 `fail_open`。

---

## 1. 四大底层系统问题（含 Stage 1 实证事实）

### 问题 1（总开关）：「黑名单自由度」与「游戏本体 `try_sync_npc_arrival` 死白名单」的正面冲突

这是卡在最前面的根本架构矛盾，连带绑定了 `PT-201`（博丽神社连拒 7 人）、`PT-005`（白天街头刷避世角色）、48 地点硬编码与第三方新地图兼容 4 个问题。

#### 本机实测事实（已验证）
1. **游戏本体 `ScheduleManager.try_sync_npc_arrival` 自己是一套死白名单**（`research/v1_5_stage1_gap_closure_probe.md` §3）：
   - **灵梦、魔理沙**：全 17 个基础节点均放行（特例）。
   - **漫游池角色（如琪露诺、妖梦）**：仅当玩家位于 `ROAM_POOLS[cid].targets ∪ {bind_node}` 时放行（例如琪露诺可去人里/魔法森林/雾湖/太阳花田/妖怪山，来不了博丽神社）。
   - **非漫游池角色（如蕾米、荷取、紫、阿吽等多数角色）**：**仅当玩家就在其自身 `bind_node` 时才放行**，在其他任何节点一律返回 `sm_has=false` 拒收。
   - **`can_npc_visit_player_here(cid)` 更严**：对非漫游池角色恒返回 `false`（即便玩家就在其 `bind_node`），因此不能直接用来做唯一前置判断。
2. **阿吽、莉莉白的真机被拒实因**（`research/v1_5_stage1_gap_closure_probe.md` §1–§2）：
   - **阿吽（`char_th16_aunn`）**：真实存档中《东方天空璋》处于 stage 0 且未相识，`TH16Incident.gd` 会将其 `card["bind_node"]` 临时置空为 `""`，`get_npc_node` 随之为空 → 本体在博丽神社拒收。
   - **莉莉白（`char_lily_th07`）**：真实存档第 6 天为「盛夏」，本体存在季节门控（盛夏/深秋/寒冬 `get_npc_node` 均返回 `""`，调至早春第 95/100 天恢复），且 18:00 后夜间窗口本体不放行。
   - **排除项**：单变量实验已排除 H2 离场冷却、H3 病患标记、H4 相识门槛、H5 `active_portraits` 占用。
3. **4 个真实第三方新地图 MOD 的结构差异**（`research/v1_5_stage1_gap_closure_probe.md` §4）：
   - `东方沙盒_东方风神录DLC.pck`：在 `CardDB.locations` 新增 4 个节点，6 名角色有 `bind_node`/`bind_nodes` 反向绑定，无自定义 `access`/`owner` 字段。
   - `纯狐_静海离宫.pck`：新增 1 节点 `junko_palace`，子地点名为“静海前庭 / 内殿 / 观月台”，**不命中**现有 `PRIVATE_KEYWORDS`（私室/卧室/主卧/寝室/闺房/寝殿），无自定义 `access` 字段。
   - `THWikiAtlas.pck`：20 个 `thwiki_*` 节点 + 运行期玩家新建 `thwiki_user_<hash>`；静态 JSON 里 `connected_nodes` 为空，连线在运行期通过 `add`/`remove`/`special` 注入；无角色 `bind_node` 指向、无子地点、无 `access` 字段（包含旧地狱、地灵殿、核融合炉等高危/半私密场所）。
   - `任意位置私宅MOD_v1.4.pck`：**不新增任何 `CardDB.locations` 节点**，将私宅挂在任意现有节点上（存于 `GameState.custom_room_bgs.__estate_node`），私密房间仅由运行期 `get_valid_sub_spots_for_node()` 注入。

#### 留待云端共议的底层根治命题
1. **核心冲突**：如果导演侧采用**黑名单制**（仅屏蔽少数明显 OOC 情况，希望各地点能自然遇到各路角色），但一旦抽中“不在本体白名单/可达集合内”的角色（如在博丽神社抽到荷取、蕾米、紫或新 MOD 角色），调用 `try_sync_npc_arrival` 就会被本体直接拒收。
   - 要么：**找到游戏本体合法突破/扩展可达集合的通用底层机制**（例如核验 `apply_story_schedule_change`、`add_future_roam_trip` 等真实存在的方法，或与宿主漫游池协同），让黑名单放行的角色也能被本体合法放进屋；
   - 要么：**在架构上明确本体准入边界与替代机制**，避免“导演想请人，本体不放门，又不敢沦为只能遇灵梦魔理沙和本地原住民的死白名单”。
2. **新地图与空间属性识别**：如何避免靠不断堆砌关键词和 MOD 私人字段（如硬编码 `custom_room_bgs`）来打补丁，从更底层的「运行时状态特征 + 极简黑名单」解决公开/私密/OOC 边界？

---

### 问题 2：「节奏控制」——拆掉互相打架的旧补丁，统一调度模型

绑定需求：取消 `PACE` 每日硬上限、`PT-104`（外部钩子积压过期）、`PT-105`（私宅冷清）、`PT-202`（读档静默）。

#### 实测事实（已验证）
1. **日记实证**（`research/v1_5_stage1_pt201_live_probe.md` §1.3）：
   - `2026-12-18 00:08–00:38` 实机半小时静默主因是 `skip daily_limit` + `reactive_cap=reached`（`PACE` 每日上限 + 反应层日限 1 条双封顶）。
   - `2026-12-16`～`12-17` 三次读档静默真实命中链：`cleanup load → skip track_b_buffer → skip cooldown`。
2. **代码根因**（`research/v1_5_stage1_runtime_probe.md` §2）：
   - `record()` 写入 `idle_base=0` 使 `migrate_clock` 跳过，读档后被 `PACE` 强制吃满 `idle` 门禁（5/8/3 回合 `cooldown`）并叠加同地点 `track_b_buffer`；
   - `Store.trim` 在 `total_mins == total` 时仅用按地点各自计数的 `hist_len` 判未来，换地点可能漏裁；
   - `_observe` 若读档恰好换了地点且时刻未倒退（`total >= _last.total`），会落入 `move` 分支而完全跳过 `trim`。

#### 待定治本方向
- 彻底废除 `PACE` 每日硬上限与 `reactive.daily_cap = 1`（保留可选 `custom_daily_cap` 默认无限制）；
- 用同一套统一数学机制接管节奏（时间轴衰减防刷屏 + 有效回合保底防冷场 + 睡眠跳时不误爆保底 + `expires_day` 临期提权 + 私宅按关系分段 + 删除独立可变冷却状态改为从 `s.records` 纯函数折叠重算 `_rebuild(s)`）。

---

### 问题 3：「一次来访的完整生命周期」——多人入场事务 + 聊着天挽留

绑定需求：#1 在场搭话挽留与退场控制、#2 多人官方通道同时上门。

#### 实测事实（已验证）
1. **#2 多人调用实测**（`research/v1_5_stage1_pt201_live_probe.md` §2.3）：
   - `ScheduleManager.try_sync_npc_arrival(raw_arrival: Variant) -> Array` 传入多人数组（如 `[灵梦, 蕾米]`、`[蕾米, 灵梦]`、`[阿吽, 隐岐奈]`）时，**逐人处理、部分写入、无事务回滚**（能进的直接写入 `scene_presence_overrides`，不能进的跳过，返回数组长度 = 成功人数）；且原生调用不写入 `active_portraits`。
2. **#1 退场与对话字段实测**（`research/v1_5_stage1_interface_probe.md` §2 & `pt201_live_probe.md` §2.4）：
   - `ScheduleManager` **不存在**原生 `extend_stay` / `postpone_departure` / `stay_turns` 接口；存在未验证的 `protect_intimate_stay(char_id, hold_mins, override_node, override_sub, override_reason)` 与 `conclude_active_trip_on_departure(cid)`。
   - 原生没有“玩家这句话是对谁说的 vs 向别人提起姓名”的结构化字段；导演现有 `_on_pb_turn(payload, _player_action)` 忽略了玩家输入字符串。

#### 待定治本方向
- 统一管理「预检快照（护住原住民）→ 入场（全有或全无回滚）→ 在场停留与保守挽留 → 离场收口」状态机，确保既不穿帮也不无限锁死角色。

---

### 问题 4：「闭源宿主 + 多 MOD 生态下的隔离边界」

绑定需求：#3 批量原生世界/关系接口、#4 过期约定催办、#5 官方写入型底层指令、#6 `Engine.set_meta` 跨 MOD 公共寄存柜、#7 远期《缘织》只读预留。

#### 实测事实（已验证）
1. **#3 6 组原生存档字段实测**（`research/v1_5_stage1_runtime_probe.md` §3）：
   - `bunbunmaru_*`、`village_board_quests`（固定 5 键）/`commissions`、`next_*_banquet_day`/`player_banquet`、`stood_up_records`/`jealousy`/`char_gifted_keepsakes`、`pocket_items`/`key_items`/`drunk_level`/`stamina`、`current_weather`/`current_node`/`current_sub_spot`/`node_visit_counts`/`roam_plan` 均稳定存在于 `GameState` 持久化 JSON（无 `null`）。
   - `roam_plan` 实测同时存在 3 键旧版与 8 键新版两套行结构；`daily_roam_plan` 仅存在于运行期 `ScheduleManager` 内存。
2. **#5 写入型接口反射修正**（`research/v1_5_stage1_pt201_live_probe.md` §2.4）：
   - `ScheduleManager` 方法列表中**确认不存在** `modify_npc_schedule` 与 `create_commission`；
   - 真实存在的是 `apply_story_schedule_change(raw_change: Variant) -> String`、`add_future_roam_trip(...)`、`add_commission(comm: Dictionary) -> String`、`tick_commissions(mins: int)`、`create_rumor(...)`、`protect_intimate_stay(...)`（除 `spawn_rumor` / `set_temp_mood` 外均未跑写入副作用实测）。
3. **#6 Godot 4 退出泄漏风险**：云端调研已提示 `godotengine/godot#123712`（`Engine.set_meta` 存脚本化 `RefCounted`/`Signal`/`Callable` 会在退出清理阶段触发对象泄漏或崩溃），仅可存纯内置 Variant + 深拷贝快照。

---

## 2. 延后收口项（待上述四大问题定调后再落）

- **Wave 0**：`taste_fallback_db.gd`、`indoor_spots_v1_1.gd`、`store.gd` 48 节点表、`world.gd` `ROOM_OWNERS` 迁出为纯 JSON（等待问题 1 确定地图层结构后决定新配置契约，避免迁移两次）。
- **`PT-103`**：`pack_14_reactive_hooks.json` 70 张反应卡集中 OOC 与腔调清洗。

---

## 3. 本轮 Stage 1 已产出参考资产索引

- 接口与 Wave 0 静态盘点：`research/v1_5_stage1_interface_probe.md`
- `PT-202` 代码追踪 & 6 组真实存档 Schema：`research/v1_5_stage1_runtime_probe.md`
- `gensokyo_director_debug.log` 真实日志 & `PT-201` / 多人调用 / 方法反射：`research/v1_5_stage1_pt201_live_probe.md`
- 阿吽 / 莉莉白 / `can_npc_visit_player_here` 17 节点矩阵 / 4 个新地图 MOD 抽样：`research/v1_5_stage1_gap_closure_probe.md`
- 初版架构草图（已暂停待重构）：`research/SPEC_v1_5_DRAFT.md`
- 云端首轮行业调研参考：`AGY_Task_Bridge/gensokyo-director-v15-arch-research_20261218-120500/out/REPORT.md`
