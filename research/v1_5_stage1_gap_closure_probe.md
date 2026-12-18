# gensokyo-director v1.5 Stage 1：四项收尾实锤探针（只读隔离）

status: PARTIAL

- 探针日期：2026-12-18
- 唯一正式输出：本文件 `research/v1_5_stage1_gap_closure_probe.md`
- 探针工作目录：`research/_local_refs/pt201_probe_20261218/`（git 忽略区，所有临时解包/脚本/隔离用户目录均在此）

## 输入校验

| 输入 | 结果 |
|---|---|
| 隔离探针基础目录 | 存在且可用 |
| 主包只读副本 | 存在，已用于无头启动 |
| 5 个 MOD `.pck`（东方天空璋 / 纯狐_静海离宫 / 东方沙盒_东方风神录DLC / THWikiAtlas / 任意位置私宅MOD_v1.4） | 全部存在、可读；未写入、未改动 |
| 真实 `<save_slot>` | 可读；SHA256 前缀 `8A5C3C71`、后缀 `3567DF` |
| 前序基线报告 | `research/v1_5_stage1_pt201_live_probe.md` 存在 |
| `core-src/game_state.strings.txt` | **不存在**（仓库与本机均未找到）→ 探项 2 该子项标 `BLOCKED/未验证`，改用 `.gdc` 可打印串扫描 + 运行时反射替代 |
| Godot 4.7.2 无头运行 | 成功（官方 console 版 + `--main-pack`） |

## 隔离与隐私自查

- 全部脚本、解包、探针输出均落在 `research/_local_refs/pt201_probe_20261218/`；5 个 MOD 仅只读解包到 `extract_skyroku / extract_junko / extract_moriya / extract_atlas / extract_estate`。
- 无头运行使用隔离 `APPDATA`（`iso_appdata` / `iso_run_appdata`），只调用 `GameState.load_from_slot(0)` 读取真实存档副本，**全程未调用 `save_to_slot`**。
- 真实存档运行前后 SHA256 一致（`8A5C3C71…3567DF`）；真实 `mods/` 目录近 2 小时无新增/改动文件；游戏运行目录下未生成 `extract/`。
- 本文件不含盘符绝对路径、本机用户名、API Key/Token；不含任何存档剧情正文、对话、日记或角色台词原文。长文本一律 `<str len=N>`，仅保留键名、结构、枚举值、`cid`/`node_id` 与计数。

## 结论总表

| 探项 | 一句话实锤结论 | 三态 |
|---|---|---|
| 1 · 阿吽被拒 | 真实存档 TH16 状态阶段=0（进度书为空），天空璋 MOD 在“未到阶段 5 且未相识/未在场”时把 `char_th16_aunn.bind_node` 临时置空为 `""`，`get_npc_node` 随之为空 → 博丽神社 `sm_has=false`；不是行程排到别处 | 已验证 |
| 2 · 莉莉白恒空 | 她也在 `CardDB.characters`（`bind_node=youkai_mountain`），但真实存档第 6 日为“盛夏”；实测仅把 `day` 改到早春（第 95/100 日）`get_npc_node` 即变为 `sunflower_field`/`hakurei_shrine`。**空串是季节门控，不是永久坏卡**；00:20 还叠加夜间不可到场 | 已验证（`core-src` 子项 BLOCKED） |
| 3 · 两谓词语义 | 二者不是同一条件：`can_npc_visit_player_here` 比 `try_sync_npc_arrival` **更严**（`can ⊆ try`）。`can` 只对 `ROAM_POOLS` 成员在「池目标 ∪ 自身 bind」放行；`try` 对非池角色仍按 bind 放行，因此存在大量 `can=false 但 try=true` 的情况 | 部分验证（灵梦/魔理沙全节点特例未定位） |
| 4 · 新地图抽样 | 风神录DLC（4 公开节点）与 THWikiAtlas（21 节点引用/20 个 `thwiki_*`）可被运行时 `CardDB.locations` + `bind_node/bind_nodes` 识别；纯狐静海离宫（1 节点、1 居民）会被“缺私密关键词”规则误判为公开；任意位置私宅**没有新 node**，静态扫描必认漏 | 已验证 |

---

## §1 探项 1：阿吽 `char_th16_aunn` 真机被拒实锤

### 1.1 `TH16Incident.gd` 的角色隐藏/恢复逻辑

来源：`东方天空璋.pck` → `mods/autoloads/TH16Incident.gd`（隔离解包只读）。

核心事实（非剧情）：

1. **不删卡**：注释明确“未解锁的 TH16 角色只临时隐藏日常刷出节点，绝不把角色卡从 `CardDB.characters` 删掉”。
2. **隐藏方式**：`_th16_sync_cards(enabled)` 维护 `wanted` 名单；对“已认领但不该出现”的卡，若 `_th16_card_in_play(id)==false`，则把 `card["bind_node"]` 改为 `""`，并把原值记入 `_th16_hidden_bind`。
3. **阿吽的解锁条件**：`wanted` 仅在 `stage >= 5` 时加入 `char_th16_aunn`（`MEET[5]`）。
4. **隐岐奈的解锁条件**：仅当玩家当前节点为 `th16_backdoor` 且 `stage != 8` 时加入 `char_th16_okina`。
5. **提前解锁旁路**：`_th16_card_in_play(id)` 只要命中 `companion_ids / lover_ids / spouse_ids / met_characters` 或 `active_portraits / scene_presence_overrides`（GameState 或 ScheduleManager 任一侧），就恢复原始 `bind_node`，不受阶段限制。
6. **所有权保护**：若卡片内容与 MOD 认领时的快照不一致（被其他 MOD/玩家改过），MOD 主动放弃所有权，不再置空或恢复。
7. **莉莉白例外**：`char_lily_th07` 在认领循环中被 `continue` 跳过，MOD 不碰她的原生卡。

### 1.2 真实存档状态（脱敏结构）

| 字段 | 观测值 |
|---|---|
| `last_special_gag_day`（TH16 进度书） | `{}` → `_th16_stage()=0` |
| `met_characters` 含 `char_th16_aunn` | false |
| `met_characters` 含 `char_th16_okina` | false |
| `scene_presence_overrides` | `{}` |
| `roam_plan` 含 `char_th16_aunn` | false（真实 `roam_plan` 共 20 个键，无阿吽） |
| `known_locations` 含 `th16_backdoor` | false |
| 真机 MOD 管理器配置 | `TH16Incident.enabled = true` |
| `character_created` | true |

结论：真实环境里阿吽既未被结识、也未有在场覆盖、也未进入当日/未来行程；TH16 已启用且 `character_created=true`，因此 `_th16_sync_cards(true)` 会把她当作“未到阶段的归属卡”处理。

### 1.3 隔离无头复现（只读，不写真实目录）

在隔离环境中注入天空璋角色卡后，直接调用 `_th16_sync_cards(true)`：

| 场景 | `char_th16_aunn.bind_node` | `get_npc_node(aunn)` |
|---|---|---|
| 注入原始卡（未跑 TH16 同步） | `hakurei_shrine` | `hakurei_shrine` |
| 阶段 0（真实存档等价） | **`""`（空）** | **`""`（空）** |
| 阶段 5（解锁） | `hakurei_shrine` | `hakurei_shrine` |
| 阶段 0 但已 `met_characters` | `hakurei_shrine` | `hakurei_shrine` |

即：**阶段 0 + 未相识 → 博丽神社在场判定必然拿不到节点**。这与 2026-12-18 00:21:55 阿吽在博丽神社 `sm_tbl=true, sm_has=false, sm_n=0` 完全一致。

### 1.4 00:21 一批 7 人被拒的分解

同一时刻玩家在 `hakurei_shrine`。按隔离实测的宿主放行集合分解：

| cid | 角色 | 原始 `bind_node` | 宿主放行？ | 原因 |
|---|---|---|---|---|
| `char_th16_aunn` | 阿吽 | `hakurei_shrine` | 原始卡会放行；**真实环境不放行** | 被 TH16 阶段 0 置空 |
| `char_th16_okina` | 隐岐奈 | `th16_backdoor` | 否 | 不在神社；且阶段 0 同样会被置空 |
| `char_remilia_th06` | 蕾米 | `scarlet_devil_mansion_interior` | 否 | 只在自身 bind 放行 |
| `char_nitori_th09` | 荷取 | `youkai_mountain` | 否 | 只在自身 bind 放行 |
| `char_lily_th07` | 莉莉白 | `youkai_mountain` | 否 | 盛夏无有效节点；且 00:20 不在白天窗口 |
| `char_cirno_th06` | 琪露诺 | `misty_lake` | 否 | 神社不在其漫游池/自身 bind |
| `char_yukari_th07` | 紫 | `mayohiga` | 否 | 只在自身 bind 放行 |

结论：这一批不是“场景级门禁”或“读档静默”，而是**逐角色可达集合**差异；阿吽是其中唯一“本应可达却被 MOD 临时锁掉”的角色，实锤。

---

## §2 探项 2：莉莉白 `char_lily_th07` `get_npc_node` 恒空串实锤

### 2.1 `CardDB.characters["char_lily_th07"]` 结构（隔离无头只读）

| 字段 | 值 |
|---|---|
| `card_id` | `char_lily_th07` |
| `card_type` | `character` |
| `name` | 莉莉霍瓦特 (Lily White) |
| `bind_node` | `youkai_mountain` |
| `bind_nodes` | **不存在该键** |
| `sub_location` | 主区域·山麓树海与玄武涧溪谷 |
| `appearance` | `<str len=117>` |
| `power_tier` | `<str len=91>` |
| `persona_rules` | Array n=3 |
| `likes_dislikes_and_habits` | Dict n=3 |
| `trade_preference` | `<str len=168>` |
| `affection_stage_caps` | Dict n=3 |
| `affection_attitude_tiers` | Dict n=6 |
| `spellcard_and_combat_rules` | Dict n=4 |
| `spring_warmth_and_yuuka_synergy` | Dict n=1 |

补充：她不是缺失 MOD 卡——基础 `CardDB` 启动日志对她的立绘挂载为 138 张差分。

### 2.2 行程与字符串检索

| 检查项 | 结果 |
|---|---|
| 真实存档 `roam_plan` 含 `char_lily_th07` | false（20 个键中无她） |
| 隔离无头 `ScheduleManager.daily_roam_plan` 含她 | false（20 个键中无她） |
| `core-src/game_state.strings.txt` | **文件不存在** → `BLOCKED/未验证` |
| `.gdc` 二进制可打印串检索 `lily` / `char_lily_th07` | `game_state.gdc` 0 命中；`schedule_manager.gdc` 0 命中（token 化字节码，字符串不可直接检索） |

### 2.3 运行时单变量实验：真正原因是季节门控

只改 `day`（时间 12:00，玩家在妖怪之山），其余全部使用真实存档：

| `day` | 季节（`floor((day-1)/30)%4`） | `get_npc_node(lily)` |
|---|---|---|
| 6（真实存档） | 盛夏 | **`""`** |
| 40 | 深秋 | `""` |
| 70 | 寒冬 | `""` |
| 95 | 早春 | `sunflower_field` |
| 100 | 早春 | `hakurei_shrine` |
| 120 | 早春 | `hakurei_shrine` |

只改 `time_mins`（第 6 日、玩家在妖怪之山，`try_sync_npc_arrival([lily])`）：

| 时间 | 结果 |
|---|---|
| 720（12:00） | 成功 |
| 900（15:00） | 成功 |
| 1020（17:00） | 成功 |
| 1021（17:01） | 成功 |
| 1079（17:59） | 成功 |
| 1080（18:00） | 失败 |

结论：

1. **`get_npc_node("char_lily_th07")` 恒空不是坏卡**，而是“当前第 6 日=盛夏 + 非早春”导致的季节无节点；到早春（第 95/100 日）会恢复到 `sunflower_field`/`hakurei_shrine`。
2. 00:24 真机被拒是双重原因：盛夏 `get_npc_node=""`，且夜间不在她的白天到场窗口（18:00 后 `try` 即使在她 bind 节点也不放行）。
3. 用“改 `bind_node` / 加 `met` / 加 `first_met_day` / 加 `known_names`”都无法让盛夏的 `get_npc_node` 非空；季节是唯一命中变量。

---

## §3 探项 3：`can_npc_visit_player_here` 与 `is_char_strict_homebound` 语义实锤

### 3.1 方法

- 隔离无头、每次用例前 `load_from_slot(0)` 重新载入真实存档副本，再设 `day=6 / current_node / time_mins`，避免 `try_sync_npc_arrival` 的副作用污染下一格。
- 为保证 10 人名单完整，运行时只读注入天空璋角色卡（阿吽/隐岐奈）与荷取 MOD 角色卡；**本表为“原始卡、未跑 TH16 隐藏”的基线**。
- 全程未 `save_to_slot`。

### 3.2 博丽神社对照表（00:20 与 12:00）

两轮结果一致；唯一差异是妖梦 12:00 的 `get_npc_node` 变为 `human_village`，但 `can/try` 不变。

| cid | `get_npc_node`（00:20 / 12:00） | `can_npc_visit_player_here` | `is_char_strict_homebound` | `try_sync_npc_arrival`（`ret_n` / `has`） |
|---|---|---|---|---|
| `char_reimu_th06` | hakurei_shrine / hakurei_shrine | true | false | 1 / true |
| `char_th16_okina` | th16_backdoor / th16_backdoor | false | false | 0 / false |
| `char_remilia_th06` | scarlet_devil_mansion_interior / 同 | false | false | 0 / false |
| `char_th16_aunn` | hakurei_shrine / hakurei_shrine | false | false | 1 / true（原始卡） |
| `char_nitori_th09` | youkai_mountain / 同 | false | false | 0 / false |
| `char_lily_th07` | `""` / `""` | false | false | 0 / false |
| `char_cirno_th06` | misty_lake / 同 | false | false | 0 / false |
| `char_yukari_th07` | mayohiga / 同 | false | false | 0 / false |
| `char_marisa_th06` | magic_forest / 同 | true | false | 1 / true |
| `char_youmu_th07` | hakugyokurou / human_village | true | false | 1 / true |

注：阿吽在真实环境会被 §1 的 TH16 逻辑置空 `bind_node`，因此真机应为 `npc="" / can=false / ret_n=0`；表中“原始卡 true”仅用于语义对照。

### 3.3 全 17 节点矩阵（12:00，节选放行集合）

| cid | `can=true` 的节点集合 | `try=true` 的节点集合 |
|---|---|---|
| `char_reimu_th06` | hakugyokurou, hakurei_shrine, human_village, kourindou | **全部 17 个节点** |
| `char_marisa_th06` | bamboo_forest, hakugyokurou, hakurei_shrine, human_village, kourindou, magic_forest, scarlet_devil_mansion_interior | **全部 17 个节点** |
| `char_cirno_th06` | human_village, magic_forest, misty_lake, sunflower_field, youkai_mountain | 与 can 完全一致 |
| `char_youmu_th07` | hakugyokurou, hakurei_shrine, human_village, kourindou | 与 can 完全一致 |
| `char_remilia_th06` | ∅ | 仅 `scarlet_devil_mansion_interior`（自身 bind） |
| `char_th16_aunn` | ∅ | 仅 `hakurei_shrine`（自身 bind） |
| `char_nitori_th09` | ∅ | 仅 `youkai_mountain`（自身 bind） |
| `char_lily_th07` | ∅ | 仅 `youkai_mountain`（白天；夜间为 ∅） |
| `char_yukari_th07` | ∅ | 仅 `mayohiga`（自身 bind） |
| `char_th16_okina` | ∅ | 基础 17 节点全 false（其 bind `th16_backdoor` 不在基础地图中） |

### 3.4 语义结论

1. **`can_npc_visit_player_here` 不是“同节点”判定**：灵梦/魔理沙/琪露诺/妖梦在玩家节点 ≠ `get_npc_node` 时仍会返回 true（部分 true，不是全 false）。
2. `can` 的经验规则与 `ScheduleManager.ROAM_POOLS` 完全吻合：对池成员，`can=true` 当且仅当玩家节点 ∈ `ROAM_POOLS[cid].targets ∪ {bind_node}`；对非池成员，`can` 恒 false（即使玩家就在其 `bind_node`）。
3. **`can` 比 `try` 更严**：所有实测中 `can ⊆ try`，没有出现 `can=true` 而 `try=false`。`try` 对非池角色仍按自身 `bind_node` 放行，因此 `can` 不能作为唯一前置门禁，否则会把“回家/在自家”的合法到场全部误杀。
4. `is_char_strict_homebound` 对 10 人全部为 false（本体 `STRICT_HOMEBOUND_CHARS` 仅含芙兰/帕秋莉），与 PT-201 的 7 人拒绝无关。
5. **对前序结论的修正**：`try_sync_npc_arrival` 的硬条件不是单一 `get_npc_node(cid) == 玩家 current_node`。更准确的表述是“可达集合放行”：池成员按 `targets ∪ bind`，非池成员按 `bind`（莉莉白叠加白天窗口）；灵梦/魔理沙另有“全节点放行”特例。真机日志仍与新模型自洽（神社在灵梦/魔理沙池内，故成功；其余 7 人不在各自可达集合）。
6. **未验证点**：灵梦/魔理沙“全 17 节点均成功”的具体开关未定位。已单变量排除：`char_deep_events`、`affection`（琪露诺提到 30/40）、`last_met_day`、`daily_aff_gained`、`daily_chat_aff_gained`、`npcs_knowing_player`、给蕾米/琪露诺补当日计划、删除蕾米/琪露诺计划；组合加齐后琪露诺在非可达节点仍被拒。

---

## §4 探项 4：真实第三方新地图 MOD 结构抽样

### 4.1 纯狐_静海离宫

| 项 | 结果 |
|---|---|
| 新增地点数 | 1：`junko_palace` |
| 地点卡键 | `card_id / card_type / node_id / name / connected_nodes / safety_zone_rule / era_environment / sub_areas_and_routing` |
| `connected_nodes` | `["youkai_mountain"]` |
| 子地点键 | `front_gate / main_hall / moon_terrace`（值含“静海前庭 / 内殿 / 观月台”等） |
| 自定义字段 `access/is_private/owner` | 均无 |
| 角色反向绑定 | `char_junko`：`bind_node=junko_palace`，`bind_nodes=["junko_palace"]` |
| 私密关键词命中 | 现行 `PRIVATE_KEYWORDS`（私室/卧室/主卧/寝室/闺房/寝殿）**不命中**；“离宫/内殿/观月台”都识别不到 |

自动识别评估：**能发现新节点与 1 名居民，但公开/私密判定有误判风险**。地点名“静海离宫”、子地点“内殿”在叙事上是避世私邸，但按现行关键词表会落到 `open`；只有实现 SPEC 草稿里的“仅 1–2 名避世居民绑定时默认 secluded”启发式，才会得到 `secluded`。

### 4.2 东方沙盒_东方风神录DLC

| 项 | 结果 |
|---|---|
| 新增地点数 | 4：`moriya_shrine`、`moriya_sando`、`moriya_waterfall`、`moriya_ex` |
| 地点卡键 | 基础 7 键 + `fixed_shops_and_keepers`、`economy_and_disguise_mechanics`、`map_pos`、`brief_desc`；两个地点额外有 `visitors`、`description`；**无 `sub_areas_and_routing`** |
| 自定义字段 `access/is_private/owner` | 均无 |
| 角色反向绑定（6 人） | `char_kanako_x1`→shrine；`char_suwako_th10`→ex/shrine；`char_sanae_x1`→sando/shrine；`char_minoriko_th10`→mountain/sando；`char_shizuha_th10`→mountain/sando；`char_hina_th10`→mountain/waterfall |
| 私密关键词命中 | 无（神社/参道/瀑布/洩矢之国均公开语义） |

自动识别评估：**可直接正确识别**。4 个节点都在 `CardDB.locations`，6 名角色通过 `bind_node`/`bind_nodes` 反推出居民；无关键词命中 → 判为 `open`，符合实际。

### 4.3 THWikiAtlas

| 项 | 结果 |
|---|---|
| `cards` 条目 | 21 条；其中 20 个 `thwiki_*` 自定义节点 + 1 个跨 MOD 的 `moriya_shrine` |
| 代表性新节点 | `thwiki_scripturehall`、`thwiki_ropeway`、`thwiki_waterfall`、`thwiki_kappasmarket`、`thwiki_valley`、`thwiki_frogpool`、`thwiki_setdownpool`、`thwiki_nitunting`、`thwiki_aqshouse`、`thwiki_suzunaan`、`thwiki_ryuujin`、`thwiki_temple`、`thwiki_oldhell`、`thwiki_chireipalace`、`thwiki_reactor`、`thwiki_blowhole`、`thwiki_deep_road`、`thwiki_temple_graveyard`、`thwiki_blazing_ruins`、`thwiki_user_<hash>` |
| 地点卡键 | 仅 `node_id / card_id / card_type / name / connected_nodes / safety_zone_rule`；`connected_nodes` 在 `cards` 中为空，实际连线由顶层 `add`（29 条）/`remove`（4 条）/`special`（6 条）另行注入 |
| 子地点/房主 | 无 `sub_areas_and_routing`；PCK 内无角色卡，因此无角色 `bind_node` 反向指向这些新节点 |
| `access/is_private/owner` | 均无 |
| 运行期动态节点 | `atlas_editor.gd` 可生成 `thwiki_user_<hash>`、并允许改线；真实存档 `known_locations` 已出现 `thwiki_kappasmarket`、`thwiki_setdownpool`、`thwiki_valley`，证明这些节点已进入真实世界目录 |

自动识别评估：**节点能认出来，但必须读“运行后”的 `CardDB.locations` + 最终连边**。若只扫 PCK 静态 JSON，会漏掉 `add/remove` 合并后的路由，以及运行期编辑器新建的 `thwiki_user_*`；同时 21 个节点全部无居民、无关键词，默认会判 `open`。其中“旧地狱 / 地灵殿 / 核融合控制中心 / 灼热地狱遗址 / 命莲寺墓地”等按语义并非普通公开街区，存在把高危/半私密地点当公开地点的误判风险。

### 4.4 任意位置私宅MOD_v1.4

| 项 | 结果 |
|---|---|
| 新增 `CardDB.locations` 节点 | **0 个** |
| 机制 | 不新建地点卡；把私宅“挂”在任意现有节点上，节点 id 存于存档 `custom_room_bgs.__estate_node`，等级存 `__estate_level`，访客存 `__estate_visitor` |
| 私密房间 | 复用本体人间之里私宅房间：`我的私宅院落 / 私宅主卧 / 私宅厨房 / 私宅客用厢房 / 私宅偏房 / 私宅茶室与书阁 / 私宅汤池`；由 `get_valid_sub_spots_for_node()` 运行期注入，**不写入地点卡的 `sub_areas_and_routing`** |
| 角色反向绑定 | 无；居民来自配偶/孩子/访客，运行期判定 |
| 当前真实存档 | `custom_room_bgs` 仅有 `__estate_visit_marks`，未放置私宅，因此本次无法实测已存在的私宅节点 |

自动识别评估：**按“读 `CardDB.locations` + 角色 `bind_node/bind_nodes`”的静态规则必认漏**，因为它根本不产生新节点，也不产生角色绑定。要识别必须在运行期读取 `GameState.custom_room_bgs.__estate_node` 与 `get_valid_sub_spots_for_node()`；好消息是房间名含“私宅/主卧/汤池”，只要枚举运行期子地点，关键词规则可以命中并判私密。

### 4.5 自动识别边界与测试建议

| MOD | 新节点能否识别 | 公开/私密判定 | 结论 |
|---|---|---|---|
| 东方风神录DLC | 能（4/4） | 公开（正确） | 可直接自动识别 |
| THWikiAtlas | 能（运行期 20+） | 全部默认公开 | 节点可识别；需改读运行期图 + 对高危点补规则 |
| 纯狐_静海离宫 | 能（1/1） | 关键词不命中 → 误判公开 | 需加“离宫/内殿/观月台”等私密词或“1–2 居民→secluded”启发式 |
| 任意位置私宅 | **不能**（无新节点） | 运行期房间名可命中私密词 | 静态必漏；需读 `custom_room_bgs` + 运行期子地点 |

测试建议：

1. 以“运行后 `CardDB.locations` + `ScheduleManager`/`GameState` 最终状态”为唯一数据源，禁止只扫 PCK。
2. 私密判定拆成三路并集：① 房间/子地点关键词（现有 6 词 + `离宫/殿/御殿/别院/内殿` 等待定词）；② 仅 1–2 名居民且无公共功能字段；③ 存档级私宅覆盖（`custom_room_bgs.__estate_node`）。
3. 用本报告的 4 个真实 MOD 做回归：风神录 4 节点必须全 open；静海离宫必须 secluded；THWikiAtlas 的 `thwiki_oldhell/thwiki_chireipalace/thwiki_reactor` 至少标 restricted；私宅 MOD 在任意宿主节点放置后必须识别为 private_room。
4. THWikiAtlas 的 `add/remove/special` 必须按运行时最终图处理，不能按 `cards[].connected_nodes` 的原值。

---

## §5 未验证与限制

1. `core-src/game_state.strings.txt` 不存在，探项 2 的“字符串文件检索”子项无法按原要求执行；已用 `.gdc` 扫描 + 运行时反射替代，并在 §2.2 明示。
2. 灵梦/魔理沙“全 17 节点 `try` 均成功”的判定开关未定位；仅作为经验事实记录，未经反编译验证。
3. `can_npc_visit_player_here` 与 `ROAM_POOLS` 的吻合是**运行时相关性实锤**（10 人 × 17 节点），未反编译确认内部实现；`try` 对非池角色按 `bind_node` 放行同理。
4. 静海离宫/风神录/THWikiAtlas 的结构来自解包 JSON；未在真实合并环境中逐个挂载验证 `CardDB.locations` 的最终合并结果（THWikiAtlas 的 `known_locations` 已侧面证明其节点进入真实世界目录）。
5. 任意位置私宅因当前真实存档未放置私宅，未能观测实际 `__estate_node`；结论基于源码只读与存档键结构。
6. 所有无头实验均使用真实 `<save_slot>` 的隔离副本，未模拟多 MOD 全部合并顺序；`_merged_mods.pck` 的最终覆盖顺序可能影响个别字段，但不影响本报告的四项核心结论。

---

## §6 可复跑资产（均在隔离目录内）

- `probe_closure.gd / probe_closure2.gd / probe_closure3.gd / probe_closure4.gd / probe_closure5.gd / probe_closure6.gd / probe_closure7.gd / probe_closure8.gd / probe_closure9.gd`
- 输出：隔离 `user://probe_closure*.txt`，仅存在于 `research/_local_refs/pt201_probe_20261218/iso_appdata` 下
- 解包：`extract_skyroku/`、`extract_junko/`、`extract_moriya/`、`extract_atlas/`、`extract_estate/`
- 启动方式：官方 Godot 4.7.2 console 版，`--headless --main-pack <隔离主包> --script <probe.gd>`，`APPDATA` 指向隔离用户目录；整数 `--quit-after` 仅作超时兜底。
