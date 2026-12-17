# SPEC_v1_3.md — gensokyo-director v1.3「空间一致性与在场通道重构版」设计规格书

- **规格版本**：`v1.3-unified-r4`（对应 MOD 发布版本 `v1.3.0`，状态：**闭塞地点分流、原著白名单与 `exempt_nodes` 数值已由用户本地实测拍板锁定，准予交付 Step 2–4 编码**）
- **定稿日期**：2026-12-14
- **风险档位**：**L3 高危改动**（重构 `world.gd` / `director_engine.gd` / `director_content.gd` / `store.gd` / `{agenda}` 渲染点 / `gensokyo_director_events.json` 候选人与事件卡过滤管线，并产出 `.pck` 成品）
- **遵循规范**：`VibeCoding_Projects/00_VibeCoding_Workflow_Guide_v12.2.md`
- **基线引用**：
  - `SPEC.md`（v1.1-r1）与 `research/SPEC_v1.2_DRAFT.md`（v1.2.1 已发版基线）
  - `research/v1_1_location_and_roster_probe.md`（46 节点 + `th16_backdoor` 与 69 角色全表实证）
  - `research/v1_3_stat_sim_report.md`（3 随机种子 × 2000 抽云端预演统计验证报告）
  - `research/v1_3_power_tier_probe.md`（Gate 0 + Gate 0.1 本地 Godot 4.7.2 `--headless` 实机只读探针：67 人原生 `power_tier`、`hieda_residence`、`owner_circle` 与 `card_tester.py` 状态机实锤）

---

## 1. 一句话目标与范围边界

### 核心目标
彻底根治《东方幻想乡沙盒》中由“全局 69 人无差别瞬移抽签”引发的空间一致性破防问题（典型实机事故：① Day 5 01:07 正在旅笼睡觉的普通人类 `char_renko` 被瞬移进 `eientei`；② Day 5 11:20 博丽神社的 `char_reimu_th06` 借“顺路路过”刷进 `bamboo_forest_of_the_lost` 并硬凹“盘点赛钱箱顺脚路过”）。

不采用“多层补丁叠豁免”的打地鼠做法，而是将分散的地理/偏远/实力/行程/关系规则收口为**三项正交底层概念**：
1. **单一地点档案表**（`store.gd -> OPTION_DEFAULTS.nodes`，3 表合 1，覆盖全部 48 个已验证节点；室内外与私室属性直接复用 `world.gd` + `indoor_spots_v1_1.gd` 单一真源，严禁重复建表）；
2. **先定人：`presence_of(cid, p, s)` 单次在场通道分流**（严格按“物理铁律 → 本地身份 → 熟人邀请 → 外地访客”单行道依次判定，命中即止；私室权重层 `owner_circle` 同步收口至仅认房主双向 `close_to`）；
3. **再配卡：`encounter` 三态枚举 + 异地隐藏 `{agenda}`**（明确“公共开放区域允许自然偶遇，偏僻秘境仅允许本地人自然偶遇”，消灭死字段 `appointment`、重复 `地底` 叠乘与异地老家日常出戏）。

### 明确非目标（延后至 v1.4）
1. **不改变** v1.1/v1.2 已拟合验证的底层权重公式与参数（`W_floor`、`SCENES`、`M_world`、`PACE`、`char_cooldown` 与 650 字便签硬预算）；注：由于秘境候选池收窄会合法改变本地/外地概率分布，须通过 §4 的多随机种子统计底线检验；
2. **不做**单次 LLM 软提案/反顺从拦截、右侧面板 UI 改动、齿轮弹窗或独立导卡工具；
3. **不做**离线全图 A-Life 寻路状态机（仅只读复用游戏本体 `CardDB.bind_node` 与 `ScheduleManager.daily_roam_plan`）。

---

## 2. 外部依赖三态核验表

| 外部依赖 / 接口 | 当前状态 | 实机核验结论（Gate 0 / Gate 0.1） |
| :--- | :--- | :--- |
| `world.gd` `sample()` 的 `location` / `spot` / `mins` / `time_slot` / `indoor_state`（复用 `indoor_spots_v1_1.gd`）/ `scene_type` / `room_owner_id` | **已验** | `time_slot == "night"` 精确覆盖 `mins >= 1260 or mins < 360`（`21:00–06:00`）；`world.gd:7-14` 的 `ROOM_OWNERS` 现役缺少铃奈庵 MOD 卧室，**v1.3 须显式补全 `"稗田邸·阿求的卧室": "char_akyuu"` 与 `"铃奈庵·小铃的卧室": "char_kosuzu"`** |
| `ScheduleManager.daily_roam_plan`（含 `node`、`start`、`end`、可选 `sub_spot`/`reason`/`concluded`/`stood_up_settled`/`target_day`） | **已验** | 来自 `v1_1_location_and_roster_probe.md` §3 及实机存档核验（须同时检查 `node` 与 `sub_spot`/`reason`） |
| `world.gd` `social()` 的 `people[cid].bind_node` 与 `people[cid].close_to` | **已验** | `bind_node` 读自 `CardDB.characters[cid]`；实测 `SuzunaanUI` 会在 `09:00–18:00` 把 `char_akyuu.bind_node` 动态切至 `suzunaan`，其余时段切回 `hieda_residence`，故阿求两处私宅均须在 `nodes` 表显式配置 `residents: ["char_akyuu"]` |
| 48 节点（原版 17 + 地图/剧情 MOD 12 含 `hieda_residence`/`th16_backdoor` + THWikiAtlas 19）与 69 角色对账表 | **已验** | 来自 `v1_1_location_and_roster_probe.md` + `v1_3_power_tier_probe.md` §2 & §7.1；`hieda_residence` 与 `thwiki_aqshouse` 为无别名关联的并列节点 |
| `CardDB.characters[cid]["power_tier"]` 原生字段 | **已验（Gate 0）** | `String` 类型，运行期 **67/67 全覆盖（0 缺值）**，正则 `^T\s*(\d{1,2})` 提取整数 `0..5`；实测分布：`T0: 10, T1: 12, T2: 11, T3: 21, T4: 9, T5: 4`（配置 69 另 2 张为 `enabled=false` + `禁足`） |
| `director_engine.gd` 现役 `SCENES` 乘法链与 `owner_circle` | **已验（Gate 0.1）** | `SCENES` 在 `:589` 为单点连乘，无分支覆盖；但 `:271-296` 现役 `owner_circle` 含单向 `close_to` 及同 `bind_node` 透传（给 `×1.0`），**v1.3 必须同步收口为仅认 `room_owner_id` 双向 `close_to`** |

---

## 3. 统一底层架构设计（单行道优先级 + 3 个核心概念）

### 3.0 强制执行顺序（单行道，严禁互相覆盖）

```text
[Stage 1 · 先定人：presence_of(cid, p, s)，命中第一档即止]
  Step A · 物理硬约束（不可被任何关系或 special 卡穿透）
      unavailable（生病/战斗/积怨/冷却/禁启用/洗浴性别）
      scheduled_elsewhere（别处进行中行程，或本图私室/客房歇息且玩家不在该子地点）
          ↓（通过）
  Step B · 实力与夜间安全辅助量（char_tier / night_blocked）
          ↓
  Step C · 唯一互斥到场身份（高优先级命中即止）
      1. local（真实本地：bind_node / 节点显式 residents / 开放节点同城 home_group / 有效 roaming_here / room_owner_id）
      2. invited（有效邀请：is_lover，或与房主/本地常驻居民双向 close_to；非伴侣仍受夜禁）
      3. traveler（普通外地访客：须过 max_tier 与夜禁，否则判 inaccessible）
          ↓
[Stage 2 · 再配卡：encounter 三态适配 + 室内外门控]
      special 可跳过 inaccessible，但严禁改写或跳过 Step A 物理硬约束
      casual / purposeful 按 node.access、indoor_state、presence 门控
          ↓
[Stage 3 · 权重计算与便签渲染]
      既有权重公式（owner_circle 仅认房主双向 close_to）× secluded_traveler_mult（仅秘境 traveler）
      presence != "local" 时按配置隐藏 {agenda}
```

---

### 3.1 概念 1：单一地点档案表（`store.gd -> OPTION_DEFAULTS.nodes`）

废除旧版 `OPTION_DEFAULTS.remote.regions`（平滑兼容：若用户旧 `config.json` 仍配置 `remote.regions`，读取时按低优先级合并进 `nodes[id].cluster`，不报错），所有地点属性统一收口在 `OPTION_DEFAULTS.nodes` 单一真源（室内外属性继续直接复用 `world.gd` 的 `indoor_spots_v1_1.gd`，不在 `nodes` 中重复造字段）：

每条节点记录形状：
```json
{
  "access": "open" | "secluded",
  "max_tier": 0..5,
  "cluster": "underworld" | "backdoor" (可选，供 M2 偏远区压权与来访理由使用),
  "home_group": "village" (可选，同城生活圈标识；仅对 access == "open" 节点付与同城 local),
  "residents": ["char_akyuu"] (可选，供 CardDB.bind_node 指向别处或动态切换的独立私宅补齐真实屋主),
  "visitor_mode": "prob" | "whitelist" (仅 secluded 节点使用；默认 "prob"，"whitelist" 表示仅放行 local + invited + allowed_visitors),
  "allowed_visitors": ["char_reimu_th06"] (可选，仅 visitor_mode == "whitelist" 时生效的官方/原著访客白名单),
  "local_mult": 2.3 (可选，覆盖全局 immersion.secluded_local_mult),
  "invited_cap": 0.30 (可选，覆盖全局 immersion.secluded_invited_cap),
  "traveler_cap": 0.20 (可选，覆盖全局 immersion.secluded_traveler_cap)
}
```
- **第三方未知地图节点默认策略**：未出现在 `nodes` 表中的新地点统一默认 `{"access": "open", "max_tier": 5}`，保障第三方地图 MOD 零误杀。
- **全部 48 个已验证节点初始档案（已按 Gate 0 实测 67 人实力分布校准：`T0–T2 = 33 人`、`T3 = 21 人`、`T4 = 9 人`、`T5 = 4 人`；本地居民走 `local` 通道天然不受 `max_tier` 限制）**：

| 分类 | `access` | `max_tier` | 可选 `cluster` / `home_group` / `residents` | 涵盖已验证 `node_id`（共 48 个） |
| :--- | :---: | :---: | :--- | :--- |
| **人里同城开放枢纽** | `open` | `5` | `home_group: "village"` | `human_village`, `suzunaan`, `thwiki_suzunaan`, `thwiki_nitunting`, `thwiki_ryuujin` |
| **人里同城私宅（并列双节点）** | `secluded` | `5` | `home_group: "village"`, `residents: ["char_akyuu"]` | `thwiki_aqshouse`, `hieda_residence`（两处稗田邸均不向全村开放同城 `local`；阿求无论白天 `bind_node` 是否切往 `suzunaan`，均由 `residents` 稳定认作 `local`，小铃等由双向 `close_to` 认作 `invited`） |
| **其他安全开放枢纽 / 神社 / 湖畔** | `open` | `5` | — | `hakurei_shrine`, `kourindou`, `misty_lake`, `moriya_shrine`, `moriya_sando`, `thwiki_temple`, `thwiki_ropeway` |
| **中危开放道路 / 妖怪街市** | `open` | `3` | — | `beast_path`, `thwiki_kappasmarket`, `thwiki_setdownpool` |
| **地底开放街区** | `open` | `2` | `cluster: "underworld"` | `old_hell_street`, `thwiki_oldhell` |
| **中危偏僻野外 / 洋馆大门** | `secluded` | `3` | — | `bamboo_forest_of_the_lost`, `magic_forest`, `scarlet_devil_mansion_gate`, `youkai_mountain`, `nameless_hill`, `moriya_waterfall`, `scene_096d6n`, `thwiki_frogpool`, `thwiki_valley`, `thwiki_temple_graveyard` |
| **地底入口洞穴（中危）** | `secluded` | `3` | `cluster: "underworld"` | `underground_cave` |
| **高危秘境核心 / 闭锁馆舍 / 仙界 / 异界** | `secluded` | `2` | — | `eientei`, `kasen_palace`, `moriya_ex`, `scarlet_devil_mansion_interior`, `sunflower_field`, `road_of_reconsideration`, `sanzu_river`, `hakugyokurou`, `mayohiga`, `thwiki_scripturehall`, `thwiki_user_9edd3ea7c129a41e` |
| **地底核心秘境** | `secluded` | `2` | `cluster: "underworld"` | `chireiden`, `thwiki_chireipalace`, `thwiki_blowhole`, `thwiki_deep_road`, `thwiki_blazing_ruins`, `thwiki_reactor` |
| **后户之国** | `secluded` | `2` | `cluster: "backdoor"` | `th16_backdoor` |

- **全局浸入感配置键（`store.gd -> OPTION_DEFAULTS.immersion`）**：
  - `enabled`（`bool`，默认 `true`）
  - `pending_power_tier`（`int`，默认 `5`，范围 `[0, 5]`）
  - `curfew_min_tier`（`int`，默认 `5`，范围 `[0, 6]`；`6` 等价关闭）
  - `nocturnal_tag`（`String`，默认 `"夜行"`）
  - `secluded_local_mult`（`float`，默认 `2.3`，范围 `[1.0, 4.0]`；闭塞节点 `local` 通道权重倍率）
  - `secluded_invited_cap`（`float`，默认 `0.30`，范围 `[0.0, 0.6]`；闭塞节点 `invited` 通道池占比封顶）
  - `secluded_traveler_cap`（`float`，默认 `0.20`，范围 `[0.0, 0.6]`；闭塞节点 `traveler` 通道池占比封顶）
  - **7 个核心闭塞地点锁定配置（r4 实测拍板）**：
    - `bamboo_forest_of_the_lost`（迷途竹林）：`visitor_mode: "prob"`, `traveler_cap: 0.25`
    - `eientei`（永远亭）：`visitor_mode: "prob"`, `traveler_cap: 0.15`
    - `hakugyokurou`（白玉楼）：`visitor_mode: "prob"`, `traveler_cap: 0.15`
    - `hieda_residence` / `thwiki_aqshouse`（稗田邸双节点）：`visitor_mode: "prob"`, `traveler_cap: 0.30`, `local_mult: 2.6`
    - `kasen_palace`（华扇的仙界）：`visitor_mode: "whitelist"`, `allowed_visitors: ["char_komachi_th09", "char_reimu_th06"]`（注：天子见于茨歌仙46话但当前 67 人库未收录）
    - `chireiden`（地灵殿）：`visitor_mode: "whitelist"`, `allowed_visitors: ["char_reimu_th06", "char_marisa_th06"]`
    - `scarlet_devil_mansion_interior`（红魔馆内部）：`visitor_mode: "whitelist"`, `allowed_visitors: ["char_reimu_th06", "char_marisa_th06", "char_aya_th09", "char_alice_th07", "char_youmu_th07", "char_yuyuko_th07", "char_yukari_th07", "char_komachi_th09", "char_sanae_x1", "char_cirno_th06", "char_reisen_th08"]`
  - `hide_nonlocal_agenda`（`bool`，默认 `true`）
  - `rest_spot_keywords`（`Array[String]`，默认 `["客房", "卧室", "私室", "寝殿"]`）
  - `rest_reason_keywords`（`Array[String]`，默认 `["歇息", "休息", "睡觉", "就寝"]`）

---

### 3.2 概念 2：Stage 1 先定人 — `presence_of(cid, p, s)` 单次在场通道分流

在进入事件卡循环之前，对每位候选角色执行一次 O(N) 纯函数 `presence_of(cid, p, s)`，输出唯一互斥状态（命中即止，零嵌套豁免）：

#### 房主私室真源补全与权重层收口（r3 必做）
1. **`world.gd` `ROOM_OWNERS` 补全**：在 `world.gd:7-14` 的 `ROOM_OWNERS` 中新增两条铃奈庵 MOD 卧室映射：
   - `"稗田邸·阿求的卧室": "char_akyuu"`
   - `"铃奈庵·小铃的卧室": "char_kosuzu"`
2. **`director_engine.gd` `owner_circle()` 权重层同步收口**：现役 `director_engine.gd:271-296` 将同 `bind_node` 居民与单向 `close_to` 纳入 `circle`（`other_private` 权重 `×1.0`，较 `known ×0.05` 高 20 倍），会在权重层绕过 v1.3 私室锚点。v1.3 **必须**将 `owner_circle()` 收口为**仅包含与 `room_owner_id` 存在双向 `close_to` 关系的角色**，删除 `:293-294` 的同 `bind_node` 透传分支；并同步更新 `tools/gensokyo_director_card_tester.py` 的 `owner_circle` 镜像（`:843-864`）及对应 selftest 断言（`:2525-2532`）。

#### Step A：物理铁律否决（任何卡/任何关系不可穿透）
1. **`unavailable`**：沿用现有硬排除（`char_disabled`、`cast_excluded`、`arrival_unavailable`、`char_cooldown`、`bath_gender`、`is_character_eligible` 生病/战斗/积怨/赴约保护/黑幕）。
2. **`scheduled_elsewhere`**（防跨图分身 + 防把客房睡觉角色拽上大街）：
   - `world.gd` 只读遍历游戏本体 `ScheduleManager.daily_roam_plan`，仅采集有效活跃记录：满足 `start <= mins < end`、`concluded != true`、`stood_up_settled != true`，且 `target_day` 缺省或等于当前 `day`。
   - 若某角色存在活跃记录且 `rec.node != s.location` → 记入 `roaming_elsewhere[cid] = true`，直接判 **`scheduled_elsewhere`** 出局。
   - 若某角色存在活跃记录且 `rec.node == s.location`，但该记录的 `sub_spot` 命中 `rest_spot_keywords` 或 `reason` 命中 `rest_reason_keywords`，且玩家当前 `s.spot` 与 `rec.sub_spot` 不同 → 视为正在客房/私室休息不打扰，同样判 **`scheduled_elsewhere`**（不入 `roaming_here`，绝不给 `×2.0` 拽出来）。

#### Step B：实力档位归一与夜间安全检定辅助量
- **实力档位 `char_tier`**（`0` = T0 最强，`5` = T5 普通人）：
  - 优先级：`characters.json` 可选显式覆盖 `power_tier`（`director_content.gd` 白名单新增此可选键，支持整数或 `T0..T5` 字符串） > `CardDB.characters[cid]["power_tier"]`（用正则 `^T\s*(\d{1,2})` 提取整数并钳位到 `0..5`） > 缺失/非法判 **`pending`**（保守回退为 `immersion.pending_power_tier = 5`）。
- **夜间安全检定 `night_blocked`**：
  - 当 `s.time_slot == "night"`（或 `s.time_slot` 缺失/非法 `pending`）且 `char_tier >= immersion.curfew_min_tier` 且 `immersion.nocturnal_tag not in p.tags` 时为 `true`。

#### Step C：唯一互斥通道定级（按优先级命中第一档即止）
1. **`local`（真实本地在场）**：满足以下任一条件：
   - `p.bind_node == s.location`（真实常驻居民，无论节点是 `open` 还是 `secluded`）；
   - `cid in node.get("residents", [])`（独立地标或动态切换 `bind_node` 私宅的显式屋主，如 `thwiki_aqshouse` / `hieda_residence` 的 `char_akyuu`）；
   - **开放节点同城主场互认**：**仅当 `node.access == "open"`** 且 `node.home_group` 非空且 `nodes[p.bind_node].home_group == node.home_group` 时生效（例如阿求/小铃去人里大街算 `local`，但人里路人进 `secluded` 私宅稗田邸**不**获得 `local`）；
   - `roaming_here.has(cid)`（游戏本体 `daily_roam_plan` 排定此刻人就在本图且非客房歇息）；
   - `cid == s.room_owner_id`。
   - **语义**：此人此刻本来就在本节点，**天然免受** `max_tier` 门槛、深夜跨区门禁与秘境外地衰减。
2. **`invited`（有效熟人圈 / 伴侣）**：
   - **锚点收口规则**：
     - 若玩家位于有明确房主的私室（`s.room_owner_id` 非空，如幽幽子私室、蕾米私室、阿求卧室、小铃卧室），双向 `close_to` **仅认 `s.room_owner_id` 本人**，不认整座大宅其他常驻居民；
     - 否则（非房主私室），双向 `close_to` 认本节点的 `local` 常驻居民集合（**严格剔除同行者 `companions` 与路人立绘 `portraits`**）。
   - 满足 `p.is_lover == true` 或与上述锚点存在双向 `close_to` 即判入通道。
   - **检定**：免受 `max_tier` 实力门槛（熟人领路/做东），但若 `night_blocked == true`（且非伴侣 `is_lover`），则判 **`inaccessible`** 出局。
3. **`traveler`（普通外地访客）**：其余所有角色。
   - **检定**：
     - 若 `node.access == "secluded"` 且 `node.get("visitor_mode", "prob") == "whitelist"` 且 `cid not in node.get("allowed_visitors", [])` → 直接判 **`inaccessible`** 出局（彻底拦截无关路人与无关 MOD 角色）；
     - 若 `char_tier > node.max_tier`（除非 `lore_mobility_floor(cid) >= 1.0`，如古明地恋）或 `night_blocked == true` → 判 **`inaccessible`** 出局；否则保留为 **`traveler`**。

---

### 3.3 概念 3：Stage 2 再配卡 — `encounter` 三态枚举 + 异地隐藏 `{agenda}`

#### 1. 卡片模型简化（`director_content.gd` & `gensokyo_director_events.json`）
- `card` 新增 `encounter` 枚举（默认 `"purposeful"`，允许值 `"casual" | "purposeful" | "special"`）；`card.when` 新增可选 `outdoor_only: bool`（默认 `false`）。
- 废弃死字段 `appointment` 的业务逻辑依赖（校验器可保持向后兼容允许读取旧 JSON 中的 `appointment` 键，不炸旧自定义卡包）。
- 清理 10 张通用 `motive_*` 卡中与 M2 `remote` 重复叠乘的 `地底 ×0.2` 权重项。
- **统一匹配规则（严格复用 `world.gd` 的 `s.indoor_state`）**：
  - 若 `card.when.get("outdoor_only", false) == true`：要求 `s.indoor_state == "outdoor"`（`"indoor"` / `"private"` / `"unknown"` / 缺失 `pending` 一律拦截）。
  - **`encounter == "casual"`（偶遇 / 顺路 / 闲逛）**：
    - 要求 `s.indoor_state == "outdoor"`，**且**（`node.access == "open"` **或** `presence == "local"`）。
    - *产品语义*：**公共开放区域**（人里大街、博丽神社、雾之湖等）允许合规外地人自然偶遇；**偏僻秘境**（竹林、永远亭、红魔馆、白玉楼、地灵殿、稗田邸等）仅允许本地人自然偶遇，100% 拦死外地人“顺路路过”。
  - **`encounter == "purposeful"`（专程来访，默认）**：
    - `local` 正常放行；在 `node.access == "secluded"` 下，最终池汇总阶段按 `node.local_mult`（默认 `immersion.secluded_local_mult = 2.3`）加权；
    - `invited` 正常放行；在 `node.access == "secluded"` 下，池汇总阶段受 `node.invited_cap`（默认 `0.30`）分桶占比封顶；
    - `traveler` 在 `node.access == "secluded"` 下：要求 `p.known == true`（除非 `lore_mobility_floor(cid) >= 1.0`），且池汇总阶段受 `node.traveler_cap`（默认 `0.20`）分桶占比封顶，彻底防止 50+ 路人（或大量 MOD 角色）靠人数稀释本地与熟人占比；
    - **角色定点豁免 `exempt_nodes`（r4 新增）**：角色档案支持可选数组 `exempt_nodes`（如 `char_yukari_th07` 设置 `exempt_nodes: ["hakugyokurou"]`）。当 `s.location in p.get("exempt_nodes", [])` 时，Room 2 对 `local_exempt_penalty_tags`（如 `["宅居"] ×0.6`）视同 `local` 予以豁免，防止“平时宅居但爱去特定好友处串门”的角色被误压权。
  - **`encounter == "special"`（破格设定）**：
    - 允许跳过 Stage 1 的 `inaccessible`（如古明地恋 `koishi_whim`），但**严禁改写或跳过** `unavailable` 与 `scheduled_elsewhere`。

#### 2. 全量 27 张卡的精确标注调整
- **`casual` 卡**：`motive_passing_by`、`motive_share_news`、`reimu_shrine_funds`、`sanae_faith_pitch`、`kasen_lecture`（本地主场华扇在华扇宫由 `presence == "local"` 自动放行）。
- **`purposeful` 卡（含文案微调，保留老家玩法）**：
  - `motive_food`：保持 `purposeful`，删去卡面文案中的“顺路”二字；
  - `motive_craft`：保持 `purposeful`，删去“顺路”二字；
  - `aya_scoop_visit`：标为 `purposeful` + `when.outdoor_only: true`；
  - `marisa_borrow_item`：保持 `purposeful`，文案开头“兴冲冲路过”微调为“兴冲冲找来”；
  - `komachi_slack`：保持 `purposeful` + `when.outdoor_only: true`。
- **`special` 卡**：`koishi_whim`。
- **2 张场外卡（`type: "offstage"`）防出戏修正**：
  - `offstage_market_bell`：改为精确 `when.locations: ["human_village", "old_hell_street", "thwiki_oldhell", "thwiki_kappasmarket", "thwiki_ryuujin", "thwiki_nitunting"]` + `when.outdoor_only: true`。
  - `offstage_distant_rumor`：补充 `when.outdoor_only: true`。

#### 3. 异地隐藏 `{agenda}`（切断大模型硬编老家顺路的元凶）
- 在便签渲染环节（`notes.gd` / `GensokyoDirector.gd` 渲染 `{agenda}` 占位符处）：当 `immersion.hide_nonlocal_agenda == true` 且本次抽中角色的在场通道 **`presence != "local"`** 时，将 `{agenda}` 置空（由既有空占位符整句省略机制干净吞掉，不留残句），仅保留卡面动机 + `{last_memo}` + `{pending_promise}`。

---

## 4. 三道现实校验、离线回归矩阵（R1–R9）与多随机种子统计底线

### 三道现实校验
1. **缺数 / 异常 → `pending`**：`power_tier` 缺值按 `5` 保守兜底；`indoor_state` 缺值或 `"unknown"` 拦截 `outdoor_only` 与 `casual`；`time_slot` 缺值保守视同夜间；`nodes` / `immersion` 配置损坏逐键回退默认值，旧 `remote.regions` 平滑兼容不炸配置；`daily_roam_plan` 坏记录跳过不误封。
2. **多源冲突优先级**：`power_tier` 以 `characters.json` 覆写 > `CardDB` 原生字段 > `pending(5)`；节点档案以 `config.json` 覆写 > `store.gd` 默认表 > 未知节点默认（`open` / `max_tier=5`）。
3. **底层权重参数不变 + 统计底线与基线口径**：保留 `W_floor`、`SCENES`、`M_world`、`PACE` 不变；在 `gensokyo_director_card_tester.py` 中同步新逻辑（含 `owner_circle` 收口），除带 `--taste-db mods/gensokyo_director/taste_fallback_db.gd` 跑通 `--engine --store --selftest` 外（注：v1.2 基线既有 2 项探索型 high 档 1.862 / 1.720 < 2.0~2.8 FAIL 属旧验收线标定，**严禁私自篡改旧期望值**，v1.3 不得新增 FAIL），须额外基于真实 `power_tier` 跑通 **3 随机种子 × 2000 抽** 的四大不翻车底线：
   - **底线 1（不抽干）**：6 个代表性秘境（竹林、永远亭、红魔馆内部、白玉楼、地灵殿、华扇宫）候选池非空，单抽有效触发率无断崖暴跌（相对 v1.2 降幅 < 5 个百分点）；
   - **底线 2（不误杀角色，四级口径）**：全图 48 节点昼/夜遍历下，总角色 69 → 启用 67 → 扣除原版自带 `禁足` 1 名（`char_flandre_th06`）后应可达 66 → 实测 **66/66（100%）可达**，0 名符合条件的启用角色全局不可达；
   - **底线 3（本地/熟人主导，区分多居民 vs 单居民点）**：多居民秘境（竹林、永远亭、红魔馆内部、白玉楼、地灵殿）本地 + 熟人占比稳过半（≥ 55%）；单居民隐居点（华扇宫、`hieda_residence`、`thwiki_aqshouse`）单列报告，要求屋主本人稳居单人频率第 1 位；
   - **底线 4（不连续刷屏）**：配合既有 `char_cooldown` / `STREAK_DECAY` 下无单一角色连续刷屏异常。

### 必过离线回归用例（R1–R9，R1/R2 须先写失败复现单测）

| # | 场景描述 | 预期结果 |
| :---: | :--- | :--- |
| **R1** | **实机 Bug 1 复现**：`char_renko`（T5，Day 5 01:07 在 `human_village` 旅笼客房歇息）在 `eientei` 抽 `motive_share_news` | **拦截**（`scheduled_elsewhere`；无行程时亦被 `inaccessible` + `casual` 拦死） |
| **R2** | **实机 Bug 2 复现**：`char_reimu_th06`（T0，住 `hakurei_shrine`）在 `bamboo_forest_of_the_lost` 11:20 抽 `motive_passing_by` | **拦截**（`traveler` 在 `secluded` 禁抽 `casual`）；改抽 `motive_ask_help`（`known=true`）则按 `×0.25` **放行**且**不注入 `{agenda}`** |
| **R3** | **本地人不误杀 + T3 拦截**：① `char_mokou_th06` 在 `bamboo_forest_of_the_lost` 室外抽 `motive_passing_by`、`char_yuyuko_th07` 在 `hakugyokurou` 抽 `motive_food`、`char_kasen` 在 `kasen_palace` 室外抽 `kasen_lecture` → **全部放行**（`local`）；② 本地 T3 角色（如 `char_koakuma_th06` 在红魔馆、`char_tewi_th08` 在永远亭）走 `local` **放行**；③ 外地 T3 无熟人角色（如 `char_cirno_th06`）在 `chireiden`（`max_tier: 2`）→ 判 `inaccessible` **拦截** | **全部符合预期** |
| **R4** | **熟人圈与防同行穿透**：① `char_kosuzu`（T5，`close_to` 魔理沙）白天在 `magic_forest` 抽 `motive_inquire` → **放行**（`invited`），但抽 `motive_passing_by` → **拦截**；② 玩家带 `char_reimu_th06` 同行进 `chireiden`，`char_akyuu`/`char_kosuzu` 抽 `motive_inquire` → **拦截**（同行者不授予 `invited`） | **全部符合预期** |
| **R5** | **开放同城互认 + 客房歇息过滤 + 夜行不误伤**：① `char_kosuzu`（`bind_node=suzunaan`）22:30 在 `human_village`（`open`）抽 `motive_inquire` → **放行**（`local`）；② `char_renko` 01:07 行程在 `human_village / 竹叶旅笼·秘封客房 / 歇息`，玩家在 `human_village` 主区域 → 判 `scheduled_elsewhere` **拦截**；③ `char_kagerou_th14`（T3）22:30 在竹林 → **放行** | **全部符合预期** |
| **R6** | **古明地恋与文文特例**：`char_koishi_th11` 在 `hakugyokurou` 抽 `koishi_whim`（`special`）→ **放行**（但在 `scheduled_elsewhere`/`unavailable` 时仍**拦截**）；`char_aya_th09` 在 `bamboo_forest_of_the_lost` 室外抽 `aya_scoop_visit` → 放行，但在 `scarlet_devil_mansion_interior`（室内）→ **拦截**（`outdoor_only`） | **全部符合预期** |
| **R7** | **场外卡防出戏**：`offstage_market_bell` 在 `hakurei_shrine` / `misty_lake` → **拦截**，在 `human_village` 室外 → **放行**；`offstage_distant_rumor` 在 `scarlet_devil_mansion_interior`（室内）→ **拦截** | **全部符合预期** |
| **R8** | **未知第三方地图 + 缺字段 `pending` 兜底**：① 第三方节点 `custom_mod_town` 室外白天 T5 抽 `motive_passing_by` → **放行**；② 无 `power_tier` 角色白天在 `eientei`（无熟人）→ 按 `pending(5)` 判 `inaccessible` **拦截**；③ 过期 `target_day != day` 或 `concluded: true` 的旧行程不触发 `scheduled_elsewhere` | **全部符合预期，零报错** |
| **R9** | **私宅双节点 + 房主卧室补全 + `owner_circle` 权重收口**：① 非阿求且与阿求无双向 `close_to` 的人里村民（如 `char_renko`）白天在 `thwiki_aqshouse` 或 `hieda_residence`（均为 `secluded`）→ **不得**通过 `home_group` 判 `local`，而 `char_akyuu` 即使白天 `bind_node == "suzunaan"` 仍由 `residents` 判 `local`；② `稗田邸·阿求的卧室` / `铃奈庵·小铃的卧室` 实测命中 `room_owner_id`；③ 玩家在 `hakugyokurou / 幽幽子的本殿私室` 或 `蕾米莉亚的馆主私室`，仅同 `bind_node` 或仅单向 `close_to` 的角色（如 `char_koakuma_th06`）→ **不得**判 `invited` 且在权重层落入 `known (×0.05)` 而非 `circle (×1.0)` | **全部符合预期** |

---

## 5. L3 验收门禁

1. **Gate 0 / Gate 0.1 探针实证（已完成）**：`research/v1_3_power_tier_probe.md` 已实锤 `power_tier`、`hieda_residence`、`owner_circle` 与 `card_tester.py` 基线。
2. **离线全量测试全绿**：Godot 4.7.2 `--headless` 跑通既有全部单测 + R1–R9 新增边界单测，`0` 失败、`0` 报错；`gensokyo_director_card_tester.py --engine --store --taste-db mods/gensokyo_director/taste_fallback_db.gd --selftest --days 1000` 除 2 项既有基线外零新增 FAIL，且 3 种子 × 2000 抽真实实力底线全绿。
3. **跨家族独立盲审**：仅提供本 `SPEC_v1_3.md`、`commit:<sha7>` diff 与原始测试输出，由异家族模型独立盲审通过。
4. **最终 `.pck` 成品与三处隐私扫描**：盲审通过后再打包未压缩 `gensokyo_director.pck`，对成品、现役代码/配置、Git 历史执行三处隐私扫描零命中，实机加载验收通过后更新 `README.md`。
