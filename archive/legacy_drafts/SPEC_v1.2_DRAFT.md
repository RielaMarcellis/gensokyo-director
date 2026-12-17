# gensokyo-director v1.2 设计规格草案（SPEC_v1.2_DRAFT — 已拍板 + T0-1 探针终验基线）

- **定位**：《更真实的幻想乡：主动社交生态（Gensokyo Heartbeat）》v1.2 架构与规格基线（3 项核心设计决策、人群拥挤上限 5/3 分档、`is_player_date` 赴约保护均已于 2026-12-12 拍板锁定，且全部外部依赖已按 `research/v1_2_interface_probe.md` 实机探针完成终验）。
- **核心原则**：延续 v1.0 / v1.1「**只读零存档污染、Mode A 绘卷总线、650 字便签硬预算、零崩溃优雅降级**」铁律，不修改任何外部 MOD 或本体存档，只通过权重、门控与单行轻挂载提升幻想乡的鲜活度与跨 MOD 生态联动。
- **数据驱动调参原则**：规格书只锁定**公式结构、护栏形态与边界条件**，绝不在纸面上拍脑袋锁死具体乘子/封顶常数；所有待拟合常数均在实现阶段基于真实存档与 `card_tester.py` 蒙特卡洛模拟实测校准。
- **调研依据**：融合 RimWorld、Crusader Kings 3、Stardew Valley / SMAPI、S.T.A.L.K.E.R. A-Life、Kenshi、Battle Brothers、Dwarf Fortress、The Sims 4、Baldur's Gate 3、东方夜雀食堂及 PbtA / SillyTavern 成熟设计范式。

## 一、v1.2 模块总览与 v1.3 边界切分

| 模块 | v1.2 纳入范围（轻量、低风险、直接复用现行引擎） | 明确留给 v1.3（避免拖慢 v1.2） |
| :--- | :--- | :--- |
| **M0 人群拥挤上限分档（Crowd-Cap）** | 将 `R6 crowded` 一刀切的 `>= 3` 拆为按场景分档：**公共场景 `>= 5` 拦截**、**私密/独处/亲密场景维持 `>= 3` 拦截**（`crowd_limit_public` / `crowd_limit_private` 仅放 `config.json`，配合 `SceneCastSync` 零自动补人） | 按地图节点细分的自定义人数曲线 |
| **M1 世界状态只读感知** | 异变感知（前置 MOD 热挂载三接口，缺失优雅降级）、季节公式、活跃流言只读（`ScheduleManager.active_rumors` 组合键去重与淡化）、角色异常状态与 `is_player_date` 赴约保护统一门控 | 跨日多阶段异变专属剧情链、动态改变地图设施状态 |
| **M2 偏远区域软压权与异变破例** | 基于角色标签自动推导基础出行倾向 + 未探索偏远区软压权 + 远客池比例封顶 + 异变自动放宽 + 按群落拆分的强制来访理由槽位 | 完整离线行军/旅途时间模拟、多角色结伴跨区大迁徙 |
| **M3 跨 MOD 只读饮食联动** | 只读桥接「幻想美食纪行」`res://mods/data/card_tastes.json`（仅 `likes/dislikes/drinks`，禁用全空 `dislikes_drink`）+ 中文显示名映射 + 内置补充库三层回退；饮食作为轻社交引子并防复读 | 写入/消费外部 MOD 物品背包、双向交易或烹饪小游戏联动 |
| **M4 隐私亲密边界与软动作注记** | `config.json` 新增 `allow_intimacy_visitor`（默认 `false`，不改右侧面板 4 控件，README 说明）；开启后仅白名单放行伴侣/恋人 + 两段式软动作（Soft Move） | 多人修罗场复杂情感状态机、自定义关系规则编辑器 |

## 二、M0：人群拥挤上限分档（Crowd-Cap Upgrade）

- **背景**：v1.1 实机日志显示，公共区域常驻 3 人以上时频繁触发 `skip R6 crowded`，压低了大街/神社等热闹地点的随机串门体验；而私密房间与洗浴场景仍需严格保持低密度防喧宾夺主。
- **分档规则**：
  - 在 `user://mods/gensokyo_director_config.json` 的 `options` 中新增 `crowd_limit_public`（默认 `5`，范围 `[1, 20]`）与 `crowd_limit_private`（默认 `3`，范围 `[1, 20]`），不回写默认值、不在右侧面板新增控件。
  - **公共场景（`scene_type == "public"` 且非亲密回合）**：`portraits.size() >= crowd_limit_public`（默认 `5`）时拦截并记 `R6 crowded`。
  - **私密/洗浴/亲密场景（`other_private` / `home_bedroom` / `public_bath` / `private_bath`，或 `allow_intimacy_visitor` 放行的亲密回合）**：`portraits.size() >= crowd_limit_private`（默认 `3`）时拦截并记 `R6 crowded`。
  - PB 与 GS 两端统一使用同一分档判定，配合 `SceneCastSync` 的 `transition_auto_show_resident_limit: 0` 协同控场。

## 三、M1：世界状态只读感知（异变 / 季节 / 流言 / 角色状态与赴约保护）

### 外部依赖三态核验表（T0-1 实机探针终验版）

| 外部依赖 / 接口 | 当前状态 | T0-1 实机探针结论与 Gate 0 处理 |
| :--- | :--- | :--- |
| 季节公式 `GameState.SEASONS[int((day - 1) / 30) % 4]` | **已验** | 直接复用（`盛夏 / 深秋 / 寒冬 / 早春`）；表缺失或长度非 4 时返回 `""`（`pending`） |
| 伴侣字段 `lover_id` / `lover_ids` / `spouse_id` / `spouse_ids` | **已验** | 已从 `game_state.gdc` 核实字段名与类型 |
| 异变三接口 `GameState.is_incident_active` / `get_incident_stage` / `get_incident_data` | **已验（前置 MOD 依赖）** | **纯本体不存在**，由「幻想乡动态异变录 v0.4」热挂载到 `GameState`（非 `IncidentManager`）；未启用时返回 `available=false` 并降级 `pending`。`get_incident_data()` 返回内部引用，严禁修改。无 `culprit_ids`/`related_regions`/`age_days` 键，改映射 `current.culprit_id`、`clues[].node ∪ culprit_node`、`day - current.start_day`、`get_incident_stage()`（`0~3`） |
| 流言列表 `ScheduleManager.active_rumors` | **已验** | `Array[Dictionary]`（严禁误读 `GameState.rumors`）；单条键为 `topic / source / holders / day` 及可选 `discussed_by`，**无 `id`/`rumor_id`**，以 `day\|source\|topic` 组合键去重与淡化 |
| 外部饮食库「幻想美食纪行」`res://mods/data/card_tastes.json` | **已验** | 运行态唯一可用路径，`FileAccess.READ` 只读可用；`chars`（74 条）以**中文显示名**为键，需别名表/`CardDB` 映射；仅读 `likes / dislikes / drinks`，`dislikes_drink` 全空（74/74）禁止使用；缺失静默降级 `fallback_only` |
| 角色异常状态（生病 / 离场 / 战斗 / 积怨 / 自由受限） | **部分已验 / 其余不存在** | 已验：`ScheduleManager.sick_npcs` & `is_char_sick(cid)`、`GameState.is_recently_departed(cid)`、`GameState.danmaku_state`（`active/opponent_id`）、`ScheduleManager.grudge_npcs`（只收字符串元素）。通用监禁/封印/重伤/昏迷/精神崩溃字段**不存在**，跳过不猜 |
| 正式约定字段 `ScheduleManager.daily_roam_plan`（`is_player_date` / `target_day` / `met_player` / `stood_up_settled`） | **已验** | 顶层为 `Dictionary[char_id -> Array[Dictionary]]`，时间窗 `start/end`（分钟）、地点 `node`，四约定键为可选键；仅只读用于赴约保护与 `{pending_promise}` 精准升级，严禁写入 |

### 行业成熟参考
- **Crusader Kings 3**（`on_actions` + `trigger` 硬门控 + `weight_multiplier` 软乘子 + 角色级 `cooldown`）：避免轮询与事件表组合爆炸。
- **Valve Dynamic Dialog（GDC 2012）**：将世界状态扁平化为只读事实表（Context Facts），以“单行氛围挂载”替代整卡重写。
- **Dwarf Fortress Rumor**：传闻随时间自然淡化，且每次拜访最多只携带 1 条传闻，防止信息倾泻。
- **CK3 `is_available_ai_adult` & RimWorld Pawn Filter**：收口为单一全局可用性门控函数，防止病号/黑幕/赴约角色瞬移喝茶。

### v1.2 规格设计
1. **只读世界快照扩展（`world.gd`）**
   - `season_of(gs, day)`：由 `GameState.SEASONS[int((day - 1) / 30) % 4]` 计算（`盛夏 / 深秋 / 寒冬 / 早春`），异常返回 `""`（`pending`）。
   - `incident_of(gs, day)`：先检 `GameState` 是否同时具备三方法（缺任一即 `available=false` 降级 `pending`）；活跃时只读提取 `{available: bool, active: bool, id: String, stage: int, culprit_id: String, faction_chars: Array[String], raider_ids: Array[String], related_nodes: Array[String], start_day: int, age_days: int}`，绝不保留或修改 `get_incident_data()` 内部字典引用。
   - `rumors_of(sm)`：只读 `ScheduleManager.active_rumors`（严禁读 `GameState.rumors`），以 `day|source|topic.strip_edges()` 组合键去重后按 `day` 降序返回，再结合账本过滤超龄与满次数条目后取 Top 3。
   - `availability(gs, sm, ...)` + `is_character_eligible(cid, card, snap)`：统一拦截已探明可用的 6 类不可用态（未提供通用字段的维度如通用监禁/重伤按 `pending` 不猜）：
     1. 生病失能（`ScheduleManager.is_char_sick(cid)` 或 `sick_npcs[cid] > 0`）；
     2. 刚离场冷却（`GameState.is_recently_departed(cid)`）；
     3. 异变黑幕锁定（`incident.active && cid == incident.culprit_id`，除非卡面显式声明 `allow_culprit: true`）；
     4. 冲突/战斗态（`GameState.danmaku_state.active && opponent_id == cid`，或 `cid` 在 `ScheduleManager.grudge_npcs` 字符串项中）；
     5. 场景互斥态（已在场、同行、同角色冷却中）；
     6. **正式赴约保护态（硬保护）**：凡角色今日在 `daily_roam_plan` 中挂着 `is_player_date == true` 且 `met_player != true`、`stood_up_settled != true`、`concluded != true` 且已进入约定前保护窗（`mins >= start - date_guard_mins` 且 `mins < end`），严禁随机拉去其他节点串门；若玩家此刻正处于未完成约定的地点与时间窗内（`date_window == true`），压制一切无关随机访客硬插抢戏。
   - **缺数与异常判待定（Pending）兜底（v12.2 规范）**：任何世界状态、异变、流言或角色状态字段出现缺失、空值、超时或类型异常时，一律视为**待定（`pending`）**——该维度乘子回退为中性 `1.0`，绝不当作 `0`、绝不默认放行高危动作、绝不抛错中断主循环。
2. **世界状态软乘子与防疲劳护栏（`director_engine.gd`）**
   - **总乘子钳制结构**：
     $$M_{\text{world}} = \text{clamp}(M_{\text{season}} \times M_{\text{incident}} \times M_{\text{rumor}},\ M_{\min},\ M_{\max})$$
     - 季节匹配温和抬权，反季温和降权（非硬杀）；季节限定卡使用 `when.seasons` 硬门控（季节 `pending` 时不放行）。
     - 异变加权仅作用于带 `正事 / 猎奇 / 调查` 标签的卡片，并设 **Salience Window（异变热度衰减窗，初始参考 3 日满额 + 3 日线性回落至 `1.0`）**，防止长异变劫持日常。
   - **传闻淡化与硬上限（记入 `gensokyo_director_state.json`，仅存组合键哈希，不落盘正文，随读档 `trim` 回滚）**：
     - 同一组合键在本档累计被导演注入达到上限（参考 2 次）或存在超过时效（参考 5 游戏日），直接退出活跃传闻池。
     - 每次拜访最多注入 **1 条** 单行 `{world_hook}`（预算严格 **≤ 70 字**，从 650 字总预算中动态切分，绝不挤占角色人设与主线动机）。
   - **只读升级 `{pending_promise}` 与绝对零写入红线**：
     - `{pending_promise}` 优先只读检索 `daily_roam_plan` 中今日未赴约的正式约定条目（未到约定时间窗在其他地点偶遇时，自然带出稍后的正式约定提醒），无命中再回退 v1.1 文本备忘。
     - **严禁写入红线**：`gensokyo-director` 绝对禁止写入或伪造 `is_player_date: true`（随机串门只走 `try_sync_npc_arrival()`），避免玩家忽略随机访客却被原版判爽约扣好感。

## 四、M2：偏远区域软压权、标签自推导与异变破例放行（已拍板）

### 行业成熟参考
- **S.T.A.L.K.E.R. A-Life & Dwarf Fortress Visitor**：远方来客不是“凭空刷新”，而是带明确远行目的（补给/打探/避难）的小概率事件，并受全局访客配额限制。
- **Kenshi World States & Battle Brothers 后期危机**：大事件爆发时按阶段放宽外围势力进入核心枢纽的权重，危机结束自动回退清理，避免“幽灵滞留”。
- **CK3 Trait-Driven Modifier + 权重稀释防护**：角色移动/出行倾向直接由既有性格/特质标签自动推导（无需人工维护僵硬分档），并叠加**远客池比例封顶**（同 v1.1 `stranger_cap` 思路），彻底避免偏远区人数增多时合计权重反超本地角色。

### v1.2 已拍板规格设计
1. **已锁定的初始偏远区域清单（配置驱动、支持未来 MOD 扩展）**
   - 在 `gensokyo_director_config.json` 中维护可扩展的 `remote.regions` 节点/归属映射表。基于东方原设地理隔绝度与当前实装 47 节点 / 69 角色核对结果，初始默认纳入：
     - **地底 / 旧地狱系（9 节点，8 角色）**：`chireiden`、`old_hell_street`、`underground_cave`，以及 `thwiki_chireipalace`、`thwiki_oldhell`、`thwiki_blowhole`、`thwiki_deep_road`、`thwiki_blazing_ruins`、`thwiki_reactor`。
       - **设定特例白名单**：古明地恋（`char_koishi_th11`）因无意识漫游设定，配置 `lore_mobility_floor = 1.0`，不受未探索压权限制且不计入远客池/来访理由。
     - **后户之国（1 节点，3 角色）**：`th16_backdoor`（仅在 TH16 节点注册时生效）。
   - **保留在常规地表池的原版外缘区域**：白玉楼（`hakugyokurou`）、三途河（`sanzu_river`）、迷途之家（`mayohiga`）——对应角色在原设与日常中频繁往返地表，不划入偏远压权池。
   - **未来 MOD 预留扩展口**：月之都、天界、魔界、新地狱、畜生界等未实装区域通过 `remote.regions` 配置表热扩展，后续安装对应地图/角色 MOD 即可直接接入，无需改引擎代码。
2. **标签自动推导 + 探索与异变联动公式（锁结构、实盘拟合常数）**
   - 对归属 `remote.regions` 且**尚未相识**的角色，其未探索乘子由既有 `characters.json` 人设/性格标签自动推导，不再手工硬编码角色分档：
     $$m_{\text{explore}}(c) = \begin{cases} 1.0, & \text{玩家已踏足该区域 或 已相识 } c \\ \max\!\Big(\text{lore\_mobility\_floor}(c),\ \text{clamp}\big(b_{\text{base}} \times f_{\text{tags}}(c) \times m_{\text{crisis}},\ m_{\text{floor}},\ 1.0\big)\Big), & \text{未踏足且未相识} \end{cases}$$
     - `f_tags(c)`：从 `characters.json` 既有标签（如好动/爱热闹/爱搞事/猎奇 vs 宅居）自动计算连续系数；
     - `m_crisis`：平时为 `1.0`；当 `incident.active == true` 时按 `crisis_by_stage[stage]` 自动抬升（若角色归属群落命中由 `incident.related_nodes` 映射出的 `related_clusters` 则再乘 `related_mult`）；异变结束后随只读快照立即归位，零残留；
     - **常数实盘拟合**：`b_base`、标签系数、异变放大系数及下限 `m_floor` 均不在此纸面锁死，统一在编码后用真实存档 + `card_tester.py` 蒙特卡洛模拟校准。
3. **两道防违和硬护栏**
   - **远客池比例封顶 + 冷却（防权重稀释）**：参照 v1.1 `stranger_cap`，对所有“未探索偏远区角色”的合计权重施加统一池占比上限（平时 `cap_normal`、异变期放宽至 `cap_incident`，具体百分比由 `card_tester.py` 实测拟合），并配最小间隔冷却（`cooldown_mins`，读档 `trim` 自动回滚）。
   - **按群落拆分的强制来访理由槽位（`{arrival_reason}`，≤ 35 字）**：只要通过低概率惊喜或异变破例抽中未探索偏远区角色，按所属群落（`underworld` / `backdoor` / `_default`）与场景（`normal` / `incident` / `related`）自动附加 1 句轻理由，严禁在地表/后户群落出现地底措辞；`lore_mobility_floor >= 1.0` 或已踏足区域跳过理由。

## 五、M3：「幻想美食纪行」只读口味联动与防复读护栏

### 行业成熟参考
- **Stardew Valley SMAPI & RimWorld `MayRequire`**：延迟探测 + 宽容字段解析（单条损坏只跳过该条）+ 独立 ID 别名映射 + 分层回退（外部实时库 → 内置补充库 → 原型兜底），绝不回写外部 MOD 文件。
- **东方夜雀食堂 & The Sims 4 Preferences**：口味以“风味标签画像 + 少量标志性特例”为主，仅作温和权重与前 20% 开场借口，避免 NPC 沦为“见到玩家就复读菜名的食物机器人”。

### v1.2 规格设计
1. **四段式只读适配器（`mods/gensokyo_director/taste_bridge.gd`）**
   - **Probe**：启动完成时只读探测 `res://mods/data/card_tastes.json`（严格**仅读取 `likes`、`dislikes`、`drinks` 三列**，禁止读取 74 条全空的 `dislikes_drink` 与旧兼容列）；文件缺失则静默进入 `fallback_only`（仅记 1 条日志，零报错）。
   - **Parse & Validate**：逐角色宽容解析，任何字段类型漂移只跳过该字段或该条目，绝不整表报错。
   - **Map & Merge（三层优先级）**：`通用原型默认（官方风味/酒水标签）` ← `内置补充库（67 人档案 + 74 条中文显示名映射）` ← `外部 card_tastes.json 实时校验通过项`。
   - **Immutable Query API**：向 `director_engine.gd` 与 `notes.gd` 暴露只读方法 `get_taste_profile(cid)`、`pick_social_treat(cid, time_slot, season)` 与 `find_shared_tastes(cid_a, cid_b)`，并在日志汇报连接健康度（`connected / fallback_only`）。
2. **防“食物机器人”三道 UX 护栏**
   - **以食为媒（20/80 原则）**：饮食偏好只作为约饭/带茶/带酒类卡片的开场引子（跳过 `流行喜爱`/`流行厌恶` 元标签），不覆盖角色自身的 `agenda`、备忘与人际主线。
   - **独立主题冷却**：在账本中记录 `taste_used` 时间戳（随读档 `trim` 回滚），同一角色连续 `cooldown_visits`（默认 2 次，设为 0 时关闭冷却）拜访禁止重复触发饮食偏好梗。
   - **情绪/危机压制**：异变高危期（`stage >= suppress_stage`）或负好感状态下自动压低日常茶饮点心邀约权重。

## 六、M4：亲密回合伴侣放行开关与非侵入式软动作注记（已拍板）

### 行业成熟参考
- **The Sims 4 Romantic Boundaries & Baldur's Gate 3 Camp Events**：隐私场景默认封闭（Default-Safe）、单场景独占防基调割裂，放行必须由玩家显式 Opt-in 且严格限定伴侣白名单。
- **PbtA / Dungeon World Soft Move & SillyTavern Depth 实践**：自动注入只做“软动作”（抛出门外征兆与可选钩子），绝不代写玩家反应、绝不直接替场景结算“破门闯入”。

### v1.2 已拍板规格设计
1. **配置入口（方案 A：仅 `config.json` + README 说明）**：
   - 在 `user://mods/gensokyo_director_config.json` 的 `options` 中新增 `allow_intimacy_visitor: bool`（**默认 `false`**）。
   - **右侧面板保持极简 4 控件不变**，不在 UI 上新增开关；在 `README.md` 中清晰说明该配置项的默认关闭状态、开启方法及“仅限伴侣/恋人白名单”安全机制。
   - **UI 防膨胀长期铁律（已定稿）**：右侧常驻面板永不硬塞新行、永不做原地折叠套娃；未来仅当低频偏好开关累积达到 **≥ 3 项**时，统一在标题栏右上角增加一个极小 `⚙` 图标，点击弹出扁平无嵌套的独立设置小窗集中收纳。
2. **严格白名单门控**：
   - `false`（默认）：完全保持 v1.1 亲密红线行为，直接静默跳过、零注入。
   - `true`（玩家主动开启）：在亲密回合先按私密拥挤上限（`crowd_limit_private`）兜底拦截，再仅放行 `relation == "lover"`（由本体 `lover_id / lover_ids / spouse_id / spouse_ids` 认证），其余全部角色（含高好感熟人与生面孔）及场外动静硬过滤剔除。
3. **两段式软进入模板（`notes.gd`）**：
   - 亲密回合命中伴侣时，强制使用专属 Soft Move 轻提示（约 58~70 字），仅描述“门外传来熟悉的脚步声与轻叩/轻唤，尚未推门”等可婉拒信号，明确约束“不破门闯入、不代写玩家动作，把是否开门或回应完全留给玩家决定”。

## 七、已拍板决策归档与下一步衔接

- **决策 1（已锁）**：偏远区出行权重由 `characters.json` 性格标签自动推导 + 远客池封顶 + 异变自动放宽；只锁公式结构，具体常数在实现阶段以真实存档 + `card_tester.py` 实测拟合。
- **决策 2（已锁）**：初期偏远区为「地底/旧地狱系（9 节点 8 人，古明地恋为无意识漫游特例）+ 后户之国（`th16_backdoor`）」；原版白玉楼/三途河/迷途之家留常规地表池；配置文件保留 `remote.regions` 扩展口供未来月都/天界/魔界等 MOD 接入。
- **决策 3（已锁）**：`allow_intimacy_visitor`（默认 `false`）及人群上限 `crowd_limit_public / crowd_limit_private`（默认 `5 / 3`）仅放进 `config.json` 并在 `README` 说明，右侧面板保持极简 4 控件先跑通；同步锁定 UI 防膨胀铁律——右侧栏永不加行、永不套折叠抽屉，未来低频开关 ≥ 3 项时统一改由标题栏右上角 `⚙` 独立扁平弹窗收纳。
- **决策 4（已锁）**：T0-1 实机只读接口探针与 `is_player_date` 赴约保护已全部合入本规格书，作为 Phase 1–4 编码与盲审的唯一真相源。

## 八、行业参考来源索引

- **Crusader Kings 3**：[Event modding](https://ck3.paradoxwikis.com/Event_modding)｜[Struggle modding](https://ck3.paradoxwikis.com/Struggle_modding)｜[Triggers](https://ck3.paradoxwikis.com/Triggers)｜[Defines](https://ck3.paradoxwikis.com/Defines)
- **RimWorld**：[AI Storytellers](https://rimworldwiki.com/wiki/AI_Storytellers)｜[RimWorld 1.1 `MayRequire` Notes](https://store.steampowered.com/news/app/294100/view/1705113791243949630)
- **Stardew Valley / SMAPI**：[Schedule data](https://stardewvalleywiki.com/Modding:Schedule_data)｜[Passive Festival data](https://stardewvalleywiki.com/Modding:Passive_Festival_data)｜[SMAPI Integrations](https://stardewvalleywiki.com/Modding:Modder_Guide/APIs/Integrations)
- **Valve / L4D**：[The AI Systems of Left 4 Dead (PDF)](https://steamcdn-a.akamaihd.net/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf)｜[GDC 2012 Dynamic Dialog](https://www.gdcvault.com/play/1015317/ai-driven-dynamic-dialog-through)
- **S.T.A.L.K.E.R. / Kenshi / Battle Brothers / Dwarf Fortress**：[Inside the AI of S.T.A.L.K.E.R.](https://www.gamedeveloper.com/game-platforms/interview-inside-the-ai-of-i-s-t-a-l-k-e-r-i-)｜[Kenshi World States](https://kenshi-modding.fandom.com/wiki/FCS:_World_States)｜[Battle Brothers Holy War](https://battlebrothers.fandom.com/wiki/Dev_Blog_141:_Holy_War)｜[Dwarf Fortress Rumor](https://dwarffortresswiki.org/index.php/Rumor)｜[Dwarf Fortress Visitor](https://www.dwarffortresswiki.org/index.php/Visitor)
- **Sims 4 / Baldur's Gate 3 / PbtA / SillyTavern**：[Sims 4 Romantic Boundaries](https://help.ea.com/en/articles/the-sims/the-sims-4/gender-romance-attraction-guide/)｜[BG3 Camp Events](https://bg3.wiki/wiki/Camp_Events)｜[Dungeon World Soft/Hard Moves](https://www.dungeonworldsrd.com/gamemastering/)｜[SillyTavern Author's Note](https://docs.sillytavern.app/usage/core-concepts/authors-note/)
- **Touhou Canon Geography**：[Touhou Wiki: Gensokyo](https://en.touhouwiki.net/wiki/Gensokyo)｜[Hell](https://en.touhouwiki.net/wiki/Hell)｜[Heaven](https://en.touhouwiki.net/wiki/Heaven)｜[Makai](https://en.touhouwiki.net/wiki/Makai)｜[Lunar Capital](https://en.touhouwiki.net/wiki/Lunar_Capital)
