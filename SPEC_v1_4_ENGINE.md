# SPEC_v1_4_ENGINE.md（gensokyo-director v1.4 引擎设计图纸 · r3 底层根治定稿）

- **版本**：`v1.4-engine-r3`（已批准锁定；基于 `commit:a5d347f` 实施 4 项架构根治 + Option B 去硬编码）
- **风险档位**：**L3 高危改动**（涉及核心抽签算法、存档账本、跨进程只读信箱、配置单一真源、外部模板加载与最终 `.pck` 成品包）
- **引用指南**：`00_VibeCoding_Workflow_Guide_v12.3.md`
- **基线版本**：`v1.3-unified-r4`（`commit:ce9b1c7`） / `v1.4-engine-r2`（`commit:a5d347f`）
- **配套文档**：
  - 内容包格式见 `SPEC_v1_4_CONTENT_PACK.md`（15 包共 280 卡已完结校验：191 张专属卡 + 70 张反应卡 + 19 张高好感日常卡）。
  - 延后需求见 `v1.5_BACKLOG.md`（含 **Wave 0 遗留静态数据表纯 JSON 迁移** 及搭话挽留退场、多人官方通道同时上门、未核验原生接口、主动写回指令）。
  - 外部写入端见 `vcp_memo_bridge` `v1.4.5`（已验收：`vcp_hook_extractor.py` 原子写入本地 JSON 信箱）。

## 1. 目标与明确不做什么

### 本版目标（r3 底层根治 + Option B 去硬编码）
1. **决策 1｜事件（Event）与状态（State）彻底解耦**：
   - 第一层 `reactive`（因果追偿通道）**仅消费瞬时事件钩子**——(a) 原生 `memory_hooks` 中该角色的未履约记录；(b) VCP 外部信箱 `user://mods/gensokyo_director_external_hooks.json` 中的 `grudge` / `unfinished_tease` / `untracked_promise`。
   - **完全独立于正/负好感度**：哪怕角色好感高达 +80，只要存在未了结的 `grudge` / 约定 / 调侃钩子，依然正常走第一层触发；**彻底从 `hook_bus` 与 `consumed_hooks` 中移除 `affection <= -1` 伪钩子**（不再生成静态 `"affection_" + cid` 一次性销账 ID）。
   - **负好感回归常态池**：`affection <= -1` 属于持续状态而非一次性事件，交由日常/状态池中带 `when.max_affection: -1`、`cadence_tier: "long"` 的普通状态卡自然反复驱动，按冷却节流，绝不“一生只发火一次”。
2. **决策 2｜统一全局世界时间坐标（根治跨房 `hist_len` 误杀）**：
   - 外部 VCP 信箱钩子的未来时间防 SL 校验**仅使用全局世界时间**：若钩子带非负整数 `source_total_mins`，则校验 `source_total_mins <= curr_total_mins`；否则回退校验 `source_day <= curr_day`（同时满足 `expires_day >= curr_day`）。
   - **严禁跨房间拿外部钩子的 `hist_len` 去对比当前房间的局部对话长度 `curr_hist_len`**；`hist_len` 仅保留给 `Store.trim()` / `_future()` 用于“同地点、同 `total_mins`”下的精确 SL 读档回滚。不新增任何额外账本或文件。
3. **决策 3｜CK3 标准单池空签槽（Nothing-Weight Slot）+ 冷却/保底平滑**：
   - 废弃固定 `track_b.gate_chance = 0.80` 的两段式硬门禁，改用 **CK3 工业标准单池加权抽签**：将虚拟空签 `"nothing"`（权重 `W_nothing`）与所有合格的 `signature` 候选卡（权重 `W_i`）放进同一个池子一次性抽签：
     - $P(\text{nothing}) = \frac{W_{\text{nothing}}}{W_{\text{nothing}} + \sum W_i}$
     - $P(\text{card}_i) = \frac{W_i}{W_{\text{nothing}} + \sum W_i}$
   - **动态 `W_nothing` 调节**（防跑图党连环轰炸、防蹲点党长草干旱，全天无死上限）：
     - 基础空签权重：`W0 = track_b.nothing_weight`（300 日模拟拟合默认 `120.0`）。
     - 命中后小憩倍率：上一轮合格判定命中 `signature` 后，下一轮 `W_nothing = W0 * track_b.rest_mult`（默认 `rest_mult = 2.0`，平滑拉开间隔）。
     - 连续落空保底除数：候选池非空但连续抽中 `"nothing"` 达 `miss_streak` 次时，`W_nothing = W0 / pow(track_b.pity_div, miss_streak)`（默认 `pity_div = 1.35`，下限保护由配置控制）；一旦命中即清零 `miss_streak`；候选池为空时不计入落空连击。
   - **300 游戏日模拟拟合基线（191 张专属卡）**：`nothing_weight=120.0, rest_mult=2.0, pity_div=1.35` → 蹲点党 `0.60 次/日`、中度跑图（4 图）`2.21 次/日`、重度跑图（8 图）`4.24 次/日`、最长连续落空 `4` 次。
4. **决策 4｜Option B 去硬编码与沉浸感纯净化**：
   - **引擎调参/限幅全部收口 `store.gd` 单一真源（SSOT）**：消除 `director_engine.gd`、`store.gd`、`director_content.gd`、`notes.gd` 中重复或散落的魔法数字（`PACE`、`W_FLOOR`、`TIME_SLOTS`、`stay_budget` `[2, 8]`、`hook_window_size = 16`、`scoring_curves`、`prompt_limits` 含 `BUDGET = 650` / `HOOK_MAX = 70` / `ARRIVAL_MAX = 35` 等）。
   - **叙事与提示模板外置至 `defaults/narrative_templates.json`**：将 `notes.gd` / 引擎中的中文导演提示模板、钩子注入模板、拒绝对话模板全部外置到 JSON；彻底清除破坏沉浸感的元词汇（禁出现 `"玩家"`、禁出现 `"钩子线索："`、摘要为空时**整行省略**而严禁把 `"untracked_promise"` / `"grudge"` 等英文枚举裸露到提示词中）；摘要截断改为**中文/英文标点边界智能截断 + 省略号**，禁止裸 `left(70)` 拦腰砍半。
   - **收尾 Stage 3 测试 P1**：在 `B1-3` 补齐 Track B 裸 `cooldown_mins` 拒收负向用例；隐私扫描覆盖仓库根目录 `README.md` 与 `SPEC*.md`；测试回执与 `LOG.md` 记录最终 commit hash。
5. **既有 v1.4 核心能力保持不变**：
   - 第二层原地不刷新 + 离开逛满 `revisit_away_turns`（默认 3）回合再回重激活 + 同卡每日最多 1 次。
   - 第三层日常兜底 + `custom_daily_cap` / `custom_idle_turns` 自定义覆写（保持 `Rules.pace_block` 签名不变）。
   - 永不裁剪的 `card_triggers` 与 `consumed_hooks`（同步 SL `trim()` 与 `void_pending()`，损坏态 Fail-Closed 按 `pending` 拦截）。
   - 双档同框（`optional_co_present` / `required_co_present`）、`when` 扩展门控（`min_affection` / `max_affection` / `has_promise` / `hook_types`）、`variants` 纯表现层白名单。

### 明确不做什么
- **不修改 `director_ui.gd`**：严守 UI 防臃肿红线，不在常驻侧栏叠新行。
- **不接入 `ForcePortraitsModUI` 硬拉接口**：严禁调用。
- **不改坏 Track A 既有 `Rules.pace_block` 签名与回归行为**：Track A 长冷却不因换图清零。
- **不在 v1.4 搬运 4 张遗留静态数据表**：`taste_fallback_db.gd`（1,620 行）、`indoor_spots_v1_1.gd`（122 行）、`store.gd` 48 个节点白名单、`world.gd` 17 项 `ROOM_OWNERS` 全部划入 `v1.5_BACKLOG.md` Wave 0 做零逻辑纯数据迁移，避免污染 v1.4 回归面。
- **不盲赌未核实原生字段**：不接入 `stood_up_records`、`char_temp_moods`、文文新闻或反向改写日程等未核实接口。

## 2. 外部依赖与源码接口三态核验表（Stage 1.1）

| 依赖 / 接口 | 位置与核实事实 | 状态 |
| :--- | :--- | :--- |
| `World.sample(gs)` 在场数据 | `world.gd:142-173` 已稳定采样 `location`、`spot`、`portraits`、`companions`、`time_slot`、`indoor_state`、`scene_type`、`memory_hooks`；`world.gd:261-299` 提供 `affection` | `verified` |
| `user://mods/gensokyo_director_external_hooks.json` | `vcp_hook_extractor.py` 原子输出，`schema_version: 1`、`hooks[{hook_id, char_id, type, summary, source_day, expires_day, (optional) source_total_mins, hist_len}]`；游戏端纯只读，仅用全局时间 `source_total_mins <= curr_total_mins`（缺省则 `source_day <= curr_day`）与 `expires_day >= curr_day` 校验 | `verified` |
| `defaults/narrative_templates.json` | 新增内置只读模板 JSON，收纳 `notes.gd` 与引擎提示模板（零 `"玩家"`、零 `"钩子线索："`、零裸枚举回退），打包进 `.pck` | `verified`（本版新增） |
| `Content.load_event_packs()` | `director_content.gd` 加载 `user://mods/gensokyo_director_packs`；`_valid_variants()` 仅允许表现层白名单；`when` 支持 `min_affection`、`max_affection`、`has_promise`、`hook_types`；Track B 严禁裸 `base_weight` 与裸 `cooldown_mins` | `verified` |
| `Store.option_schema()` / `OPTION_DEFAULTS` | `store.gd` 统一收纳 `PACE`、`TIME_SLOTS`、`stay_budget`、`hook_window_size`、`scoring_curves`、`prompt_limits`、`reactive`、`track_b`（含 `nothing_weight`、`rest_mult`、`pity_div`）及用户覆写项 | `verified` |
| `Store._valid_slot()` / `trim()` / `void_pending()` | `store.gd` 维护 `s.records`、`card_triggers`、`consumed_hooks` 与 `track_b_miss_streak`（或等价回退安全状态），SL 与 `void_pending()` 原子回退 | `verified` |
| `Rules.pace_block()` / `build_pool()` / `draw()` | `director_engine.gd` 执行三层漏斗 + CK3 单池空签槽，保持 `pace_block` 原签名兼容 | `verified` |
| `Notes.compose()` | `notes.gd` 读取 `defaults/narrative_templates.json` 与 `store.gd` `prompt_limits`，实行标点边界智能截断与空摘要静默省略 | `verified` |
| `director_ui.gd` | 本版明确不改动 | `unverified`（不碰） |
| `ForcePortraitsModUI` / `stood_up_records` / `char_temp_moods` | 侦察确认冲突或未探针核实，本版严禁接入 | `unverified`（禁用） |

## 3. 核心架构与执行顺序（全部已锁定决策）

### 3.1 三层优先级漏斗（单入口顺序执行）
每次触发判定按以下顺序执行，共用同一套账本 `s.records`：
1. **全局前置红线**：先走现有 `red_line`、拥挤度 `_crowded()`、在场访客拦截（未变）。
2. **第一层：因果追偿通道（`reactive`）**
   - **信号池输入（Hook Bus，仅事件态，彻底剥离好感度）**：聚合 2 路瞬时事件线索——
     - (a) 原生 `memory_hooks` 中该角色未履约记录；
     - (b) 外部信箱 `gensokyo_director_external_hooks.json` 中满足 `schema_version == 1`、`expires_day >= curr_day`、全局时间未超前（若有 `source_total_mins` 则 `source_total_mins <= curr_total_mins`，否则 `source_day <= curr_day`）且未在 `s.consumed_hooks` 中的 `hook_id`。
     - **严禁将 `affection <= -1` 写入 Hook Bus 或 `consumed_hooks`**；正负好感均不影响第一层事件钩子的触发资格。
   - **每日限流与防复读**：统计 `s.records` 中 `r.track == "reactive" and r.day == curr_day` 的条数，若 `>= reactive.daily_cap`（默认 `1`），跳过第一层进入第二层。
   - **选卡与销账**：优先从带 `when.hook_types` 或 `when.has_promise` 的反应卡中匹配命中角色（优先角色专属 `common` 反应卡，无专属卡时回退 `rare` 零人设客观兜底卡；绕开日常低好感屏蔽，但仍受红线与在场规则约束）。命中并落地后，记录 `r.track = "reactive"`、`r.location = curr_location`、`r.hook_id = hit_hook_id`，若来源为外部信箱或单次钩子则同步写入 `s.consumed_hooks[hook_id] = {total_mins, hist_len}`，将去元化、标点截断后的钩子摘要注入 `director_note`（摘要为空则省略该行，严禁输出原始英文类型名），**本回合结束**。
   - **不挤占后续额度**：第一层触发不计入第二层驻留锁，也不计入第三层日常当日上限。
3. **第二层：跑图专属通道（`signature`，原 Track B）**
   - 若 `signature_enabled == false`，直接跳过进入第三层。
   - **同地防连发 + 换图清缓冲**：比较 `curr_location` 与 `s.records` 最近一条有效记录的 `location`；若相同且空闲回合 `< track_b.min_global_idle`（默认 `2`），跳过本回合（第二、三层均不触发）；若 `curr_location != last_event_location`（刚进入新大地点），**立即清零防连发缓冲**。
   - **原地不刷新 + 离开 N 回合再回重激活（无全天死上限）**：
     - 若自上次在 `curr_location` 触发 `signature` 以来未曾离开过 `curr_location`，则本次驻留期锁定，跳过第二层进入第三层。
     - 若已离开 `curr_location` 前往其他地点，并在之外经过至少 `track_b.revisit_away_turns`（默认 `3`）回合后再返回，驻留锁自动解除，可再次触发当地专属池中其他当日未触发过的卡片。
   - **CK3 单池空签槽抽签**：
     - 从 `track == "signature"` 候选池过滤出当日未触发过、且满足 `when` / 永久限次 / 冷却 / 红线 / 精确同框的合法候选卡，计算各自权重 `W_i` 与总权重 `sum_W`。
     - 若候选池为空，直接跳过进入第三层（不改变 `miss_streak`）。
     - 若候选池非空，计算动态空签权重 `W_nothing`：
       - 若上一次 `signature` 合格判定刚命中（`just_hit`），`W_nothing = W0 * rest_mult`；
       - 否则 `W_nothing = max(W_nothing_floor, W0 / pow(pity_div, miss_streak))`。
     - 在单池 `{nothing: W_nothing} ∪ {card_i: W_i}` 中执行确定性加权抽取：
       - 抽中 `nothing`：`miss_streak += 1`，本层未命中，继续进入第三层（日常兜底）；
       - 抽中 `card_i`：`miss_streak = 0`，记录 `r.track = "signature"` 与 `r.location = curr_location`，**本回合结束**。
4. **第三层：日常兜底通道（`ambient`，原 Track A）**
   - 仅当前两层未命中、达到限额或关闭时执行。
   - 负好感状态卡（`when.max_affection: -1`、`cadence_tier: "long"`）归属本层，按正常冷却与日常节奏自然反复触发。
   - **统一节奏真源**：沿用 `store.gd` 中唯一定义的 `PACE`（`low: [8,1]`, `medium: [5,2]`, `high: [3,3]`）作为默认模板；若 `custom_daily_cap != 0`（`-1` 不限次，`>0` 自定义每日上限）或 `custom_idle_turns > 0`，展开为有效日常上限与空闲间隔，仅统计 `r.track == "ambient"`（兼容缺省 `track` 老记录）。Track A 长冷却不因换图清零。

### 3.2 永久限次 `card_triggers`、已消费 `consumed_hooks` 与 SL 原子同步
- 每个存档槽位维护永不裁剪的 `card_triggers`（`{ card_id: [{total_mins, hist_len}, ...] }`）与 `consumed_hooks`（`{ hook_id: {total_mins, hist_len} }`），以及可随 SL 正确回退的 `signature` 连续落空状态。
- **SL 读档与撤回原子同步**：`trim(s, total, hist)` 删除未来时间戳时，同步清理两张表中满足 `_future(stamp, total, hist)` 的条目（仅在同地点同 `total_mins` 时使用 `hist_len` 精确区分同分钟回滚）；`void_pending(s, cid)` 撤回未出场访客时，同步回退对应的 `card_triggers`、`consumed_hooks` 与 `s.records`。
- **老存档迁移与损坏兜底**：老存档缺失字段自动初始化为空；字段损坏时标记损坏态——所有带 `max_triggers` 的卡与所有外部信箱钩子一律按 `pending` 拦截，绝不归零放行。

### 3.3 配置单一真源（`store.gd` `OPTION_DEFAULTS`）与模板外置
- `store.gd` 统一定义并导出以下唯一真源（其他 `.gd` 文件严禁再写死副本）：
  - `signature_enabled: true`
  - `custom_daily_cap: 0`
  - `custom_idle_turns: 0`
  - `pace_presets: { "low": [8, 1], "medium": [5, 2], "high": [3, 3] }`
  - `time_slots: [...]`（单一时间段定义）
  - `stay_budget: { "min": 2, "max": 8 }`
  - `hook_window_size: 16`
  - `scoring_curves: { "w_floor": ..., ... }`（原散落于 `director_engine.gd` 的权重底限与倍率常量）
  - `prompt_limits: { "budget": 650, "hook_max": 70, "arrival_max": 35, ... }`
  - `reactive: { "daily_cap": 1 }`
  - `track_b: { "min_global_idle": 2, "revisit_away_turns": 3, "nothing_weight": 120.0, "rest_mult": 2.0, "pity_div": 1.35, "nothing_weight_floor": 10.0, "rarity_weights": {"common": 25.0, "uncommon": 40.0, "rare": 60.0, "landmark": 85.0}, "cadence_cooldown_mins": {"short": 720, "medium": 1440, "long": 2880, "once": 0} }`
- **`defaults/narrative_templates.json`**：收纳 `notes.gd` 与导演注入使用的全部中文自然语言模板；严禁出现 `"玩家"`、`"钩子线索："` 或裸英文类型枚举；缺省模板文件或键缺失时走安全极简自然句兜底且记录告警。
- **标点边界智能截断**：`Notes` 截断超长摘要时，优先在限制长度内回找最近的标点（`。！？；，、,.!?;`）截断并补 `……`，仅当无任何标点时才按字符上限截断并补 `……`。

## 4. 三道现实空跑与极端边界演练（Stage 1.4 & 1.6）

1. **缺数据 / 超时 / 格式损坏怎么处理？**
   - 严格 Fail-Closed：外部信箱缺失、JSON 损坏、`schema_version != 1`、过期或全局时间超前（`source_total_mins > curr_total_mins` 或 `source_day > curr_day`）→ 静默跳过，0 崩溃；`World.sample(gs)` 缺 `portraits`/`companions` → 所有 `required_co_present` 卡按 `pending` 拦截；`card_triggers`/`consumed_hooks` 损坏 → 对应限次卡与钩子按 `pending` 拦截；外部卡包越权或 Track B 夹带裸 `base_weight`/`cooldown_mins` → 加载期整卡拒收。
2. **多数据源 / 多时间单位冲突时听谁的？**
   - 在场冲突以 `s.portraits ∪ s.companions` 为准；外部信箱全局时间与当前存档冲突时以当前存档全局时间为准（绝不拿跨房间局部 `hist_len` 误杀）；驻留刷新、同卡每日 1 次与轨道配额从 `s.records` 实时推导；三层漏斗严格按 `reactive` → `signature` → `ambient` 裁决。
3. **极端玩家行为边界演练（r3 新增强制防漏检）**：
   - **高好感惹毛再犯**：好感 +80 触发外部 `grudge` 钩子 → 进第一层触发并销账；好感 -50 持续低好感 → 走第三层 `when.max_affection: -1` 状态卡，按长冷却反复触发，不再永久卡死。
   - **跨房携带外部钩子**：在博丽神社（`hist_len=80`）惹毛灵梦写入外部信箱，随后切去人里（`hist_len=3`）遇到灵梦 → 因只校全局时间 `source_day <= curr_day`（或 `source_total_mins <= curr_total_mins`），正常触发，不再被 `80 > 3` 误杀。
   - **重度跑图 vs 原地蹲点**：8 图狂奔玩家受 `nothing_weight=120.0` + `rest_mult=2.0` 节流，日均约 4.2 次专属事件而非每换一图必撞墙；原地蹲点玩家受 `pity_div=1.35` 保底，最长连续落空不超过 4 次。

## 5. 不可篡改黑盒验收标准（Stage 3 锁 5）

- **R1 三层隔离 + 事件/状态解耦 + 跨房全局时间**：
  - 高好感（如 `+80`）带外部 `grudge` / `untracked_promise` 钩子照常命中第一层并销账；
  - `affection <= -1` **不再**生成 `affection_*` 钩子或写入 `consumed_hooks`，且负好感状态卡在冷却过后可重复触发；
  - 跨房场景（外部钩子 `hist_len=80` 而当前新房间 `curr_hist_len=3`，但全局时间合法）100% 正常触发，且真正 SL 回到钩子产生前一天（`source_day > curr_day` 或 `source_total_mins > curr_total_mins`）100% 拦截。
- **R2 CK3 单池空签槽 + 同地缓冲 + 换图清缓冲 + 自定义节奏**：
  - 验证 CK3 单池概率分布、命中后 `rest_mult` 冷却与连续落空 `pity_div` 保底生效，且 300 日模拟结果符合拟合区间；
  - 同地第 1 回合拦连发，换新地点首回合清零第二层缓冲而不清第三层冷却；`custom_daily_cap`（含 `-1` 与 `>3`）与 `custom_idle_turns` 生效且不改 `Rules.pace_block` 签名。
- **R3 永久限次 + `consumed_hooks` + SL 回退 + `void_pending`**：
  - `max_triggers=1` 与已消费 `hook_id` 永不二次触发；SL 读档回退（含同地点同 `total_mins` 的 `hist_len` 精确回滚）或 `void_pending()` 后，`card_triggers`、`consumed_hooks`、当日同卡次数与驻留锁同步恢复。
- **R4 双档同框 + 门控 + 变体防绕过 + 裸数字拒收**：
  - `optional_co_present` 缺席切单人版、`required_co_present` 跨房 100% 拦；`min_affection`/`max_affection`/`has_promise`/`hook_types` 精确门控；
  - `variants` 越权卡 100% 拒收；Track B 含裸 `base_weight` **或裸 `cooldown_mins`** 均在加载期 100% 拒收（补齐 `B1-3` 负向用例）；零引用 `ForcePortraits`。
- **R5 去硬编码 SSOT + 沉浸式外置模板 + 坏数据 `pending` 熔断**：
  - 静态扫描确认 `PACE`、`W_FLOOR`、`TIME_SLOTS`、`stay_budget`、`HOOK_MAX`、`ARRIVAL_MAX`、`hook_window_size` 仅在 `store.gd` 定义；
  - `notes.gd` 输出经验证零 `"玩家"`、零 `"钩子线索："`、空摘要零裸枚举回退，超长摘要在标点边界截断；
  - 损坏 `card_triggers`/`consumed_hooks`、缺失 `portraits`、坏 JSON / 未来全局时间外部信箱全部 0 误放行、0 崩溃。
- **R6 L3 成品包 + 全覆盖隐私扫描 + 变更追溯**：
  - 最终未压缩 `.pck`（包含 `defaults/narrative_templates.json`）无头实机运行通过并附 SHA256；
  - 源码/配置、仓库根目录 `README.md` 与 `SPEC*.md`、成品 `.pck`、Git 历史四处隐私扫描 0 命中；
  - 测试回执与 `LOG.md` 记录最终 commit hash 与完整指标；`director_ui.gd` diff 为空。
