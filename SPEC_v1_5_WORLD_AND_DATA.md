# SPEC_v1_5_WORLD_AND_DATA.md（gensokyo-director v1.5 世界目录、数据解耦与准入规格）

- **版本**：`v1.5-world-r1`（Stage 1 已拍板锁定，待 Stage 2 排期施工）
- **风险档位**：**L3 高危改动**（涉及核心配置迁移、动态世界目录、宿主临时行程接口调用与最终 `.pck` 成品包）
- **基线版本**：`v1.4-engine-r3`（`SPEC_v1_4_ENGINE.md`）
- **配套图纸**：
  - 节奏数学、读档重建与到访生命周期：`SPEC_v1_5_ENGINE_FLOW.md`
  - 跨 MOD 公共寄存柜、写回门禁与内容收尾：`SPEC_v1_5_INTEGRATION.md`
- **实证依据**：`research/v1_5_STAGE1_PROBLEM_DOSSIER.md`、`research/v1_5_stage1_gap_closure_probe.md`、`research/v1_5_stage1_trip_and_subspot_probe.md`

## 1. 目标、红线与明确不做什么

### 本图纸目标
1. **Wave 0 静态表纯 JSON 迁移（v1.5 第一步地基）**：将历史遗留的 4 张只读静态表从 `.gd` 源码剥离至 `mods/gensokyo_director/defaults/` 并打入 `.pck`，实现业务数据零硬编码。
2. **真黑名单动态世界目录（`WorldCatalog`）**：彻底废除 48 地点静态白名单；运行期动态读取 `CardDB.locations`，未知第三方新地图默认开放（`open`），防 OOC 依靠角色侧黑名单标签与极简中文私密房间词匹配，不再猜测地图结构。
3. **非漫游池角色安全临时来访通道（根治 `PT-201`）**：通过实测验证的 `ScheduleManager.add_future_roam_trip(..., append_mode=true)` 通道，在严格遵守宿主/MOD 硬锁与不抢原生日程的前提下，让非漫游池角色也能在当前节点合法到场。

### 绝对红线与明确不做什么
- **本体零依赖红线**：`.pck` 永久保持 100% 纯确定性 GDScript + 静态 JSON；严禁引入 LLM、HTTP 请求、外部进程或 `ForcePortraitsModUI`（直接覆写 `active_portraits`）。
- **不修改 `director_ui.gd`**：新增配置项收口至 JSON 配置文件与 `README.md`，不在常驻侧栏增加新行。
- **严禁猜测第三方地图语义**：不得以“居民数 1–2 人 = 闭塞”“0 居民 = 荒野”或硬编码第三方 MOD 私人存档键（如 `custom_room_bgs`）来推断地图隐私或开放度。
- **严禁调用 `apply_story_schedule_change`**：该接口留给游戏本体剧情/约会系统，且存在独立故事层与全天清空风险，导演端禁用。
- **严禁调用 `add_future_roam_trip(..., append_mode=false)`**：覆盖模式会抹除目标当日原生日程，导演端禁用。

## 2. 外部依赖与源码接口三态核验表

| 依赖 / 接口 | 核实事实与约束 | 状态 |
| :--- | :--- | :--- |
| `CardDB.locations` | `Dictionary[node_id -> Dictionary]`，条目含 `card_id / name / card_type / connected_nodes / sub_areas_and_routing`（`node_id` 未必等于 `card_id`） | `verified` |
| `CardDB.characters[cid]` | 含 `bind_node`（String）及可选 `bind_nodes`（Array）；TH16 第 0 阶段等 MOD 会将锁定角色 `bind_node` 置空为 `""` | `verified` |
| `ScheduleManager.get_npc_node(cid)` | 返回 String；季节/时段/MOD 锁定角色（如盛夏或 18:00 后莉莉白）返回 `""` | `verified` |
| `ScheduleManager.try_sync_npc_arrival(raw_arrival)` | 传 `[cid]` 返回 Array（成功人数）；依赖 `get_npc_node(cid) == current_node`；不写 `active_portraits` | `verified` |
| `ScheduleManager.add_future_roam_trip(cid, target_day, trip, append_mode)` | 返回 `Nil`；`append_mode=true` 支持当日与次日放行非漫游池角色、保留原生日程、不污染其他角色、跨天自动清理；**宿主对 `trip` 零校验** | `verified` |
| `ScheduleManager.conclude_active_trip_on_departure(cid)` | 返回 `Nil`；截断普通行程行 `end=now-1, concluded=true`，但宿主到达判定有约 ±60 分钟宽限 | `verified` |
| `ScheduleManager.daily_roam_plan` / `future_roam_plans` | 运行期日程真源（`future_roam_plans` 顶层日键为 String 如 `"7"`）；`GameState.roam_plan` 运行期不存在 | `verified` |
| `ScheduleManager.can_npc_visit_player_here(cid)` | 对非漫游池角色恒返回 `false`（即便合法可进场）；**禁止用作唯一前置门禁** | `verified`（限制） |
| `GameState.current_node` / `GameState.current_sub_spot` | 主区域存 `""`，室内子房间在所有样本中均存中文显示名（如 `神社偏院厢房`、`私宅主卧`、`静海离宫内殿`） | `verified` |
| `GameState.get_valid_sub_spots_for_node` / `find_owner_node_for_sub_spot` / `resolve_node_id` | 前者为 UI 动作/房间混合表且对第三方仅返 `[主区域]`；后两者对第三方中文房名会误判（如误判至 `eientei`）；**禁止用于隐私与归属判定** | `verified`（禁用） |
| `ScheduleManager.apply_story_schedule_change` | 固定 2.5 小时且存在独立故事层；留给游戏本体约会，本 MOD 禁用 | `verified`（禁用） |

## 3. Wave 0：遗留静态表纯 JSON 迁移（前置基线）

将以下 4 份只读数据迁出 `.gd` 源码至 `mods/gensokyo_director/defaults/` 并纳入 `tools/pack_pck.py` 打包清单：
1. `taste_fallback_db.gd` → `defaults/taste_fallback_db.json`（完整保留 `schema_version`、`archetype_defaults`、`id_alias_map`、`profiles`）。
2. `indoor_spots_v1_1.gd` → `defaults/indoor_spots.json`（保留 9 张表与 `INDOOR_LIGHT_HINT`，保留 `classify_indoor_state` 与 `is_bath_same_gender_spot` 等价函数逻辑）。
3. `store.gd` 48 节点表 → `defaults/node_overrides.json`（定位由“合法地点白名单”转为“已知地点精细调参覆写层”）。
4. `world.gd` 17 项 `ROOM_OWNERS` → `defaults/room_owners.json`（UTF-8 中文键名不变，缺省返回 `""`）。

**迁移验收门禁**：4 份纯数据迁移须保持 v1.3/v1.4 既有回归测试零新增失败，且 `tools/gensokyo_director_card_tester.py` 同步支持 JSON 读取。

## 4. 真黑名单动态世界目录（`WorldCatalog`）

### 4.1 三层解析优先级（高 → 低）
1. **玩家显式配置覆写 / 拉黑层（最高优先级）**：用户在配置文件中对任意 `node_id` 或 `sub_spot` 指定的属性覆写或黑名单开关（如 `disabled_nodes`、`private_sub_spot_keywords_extra`、自定义 `nodes[id]`）。
2. **已知地点调参覆写层**：`defaults/node_overrides.json` 与 `defaults/room_owners.json`，仅为已知 48 地点与已知房间提供精细参数与屋主绑定。
3. **运行时动态发现与默认开放兜底层**：
   - 运行期防御性读取 `CardDB.locations` 获取当前活动地点集合；
   - 对未出现在覆写层中的第三方新地图（如风神录 DLC、静海离宫、THWikiAtlas、`thwiki_user_*` 等），**一律默认开放**（`access: "open"`、`visitor_mode: "prob"`、`max_tier: 5`、`local_mult: 1.0`、`traveler_cap: 0.25`）；
   - 仅从已加载角色卡的 `bind_node` / `bind_nodes` 自动关联本地居民列表 `residents`（用于本地加权与房主关系查询，不用于反推闭塞度）。

### 4.2 私密空间判定（极简中文私密词）
- 判定输入严格限定为 `GameState.current_node` + `GameState.current_sub_spot` 原始字符串：
  - `current_sub_spot == ""` 视为大地图主区域（非私密室内）；
  - 非空时，直接以原始中文字符串匹配极简私密词表（默认：`卧室`、`主卧`、`寝室`、`私室`、`汤池`、`浴室`、`闺房`、`寝殿`，允许通过外置 JSON 增删）。
- 若第三方 MOD 未来写入英文子房间键，可作为可选展示回退读取 `CardDB.locations[node].sub_areas_and_routing[key]` 的 `【...】` 前缀，但**隐私判定不依赖英文键翻译**，且不调用 `find_owner_node_for_sub_spot` 或 `resolve_node_id`。

## 5. 四阶段抽前准入谓词与非漫游池安全来访

### 5.1 抽前准入过滤（Early-Out，剔除者不占权重分母）
1. **Stage P1（结构与宿主硬锁）**：
   - 排除当前已在场、扮演主角（`played_canon_id`）、`is_recently_departed(cid)`、病患/仇敌/约会占用、永久限次已满卡片及异变黑幕禁用角色；
   - **无条件尊重宿主/MOD 硬锁**：若 `CardDB.characters[cid].bind_node == ""` 或 `ScheduleManager.get_npc_node(cid) == ""`，直接剔除，绝不强拉。
2. **Stage P2（角色侧空间/昼夜黑名单 — 治本 `PT-005`）**：
   - 角色表支持可选 `domain_tags`（`nocturnal` 夜行、`reclusive` 避世、`indoor_only` 仅室内）与 `home_nodes`；
   - 硬红线：`nocturnal` 角色禁止白昼空投公开街头（`public_street`）；`reclusive` 角色禁止在非归属公开街头入池（自身 `home_nodes` 与室内子地点豁免，避免候选池饥饿）。
3. **Stage P3（反应卡追踪语义 — `reach_mode`）**：
   - 反应卡新增 `reach_mode`（默认 `local_only`，可选 `pursue` 跨区追偿）；
   - `pursue` 允许跨区追访，但默认仍服从 Stage P2 昼夜/空间硬红线（延迟至合适时段/室内触发），仅卡片显式声明 `ignore_time_domain: true` 时破例。
4. **Stage P4（原生日程冲突预检与会话负向缓存）**：
   - 检查运行期 `ScheduleManager.daily_roam_plan[cid]`：若目标角色在当前时刻已有正在生效的**原生外部行程**（`node != current_node` 且 `start <= now < end` 且未 `concluded`），视为**日程撞车**，抽前直接剔除（不抢人）；
   - 维护纯内存会话级负向缓存 `arrival_reject_cache`（键 `(cid, location, time_slot, day)`），SL 触发 `_rebuild(s)` 时强制清空。

### 5.2 非漫游池角色临时来访与“撞车零消耗”铁律
当抽中合法候选角色 `cid` 后，按以下路径执行到场：
1. 若 `ScheduleManager.get_npc_node(cid) == current_node`（已在当前节点或属漫游池可达），直接调用 `try_sync_npc_arrival([cid])`。
2. 若目标不在当前节点且无原生日程撞车，走安全临时行程通道：
   - **调用前强校验**：由导演端构造完整且类型严格合法的行程字典：`{"node": current_node (非空 String), "start": float(curr_mins), "end": float(min(curr_mins + trip_window_mins, 1439)), "sub_spot": current_sub_spot (String), "reason": "gd_visit"}`；任何字段不合法直接中止，绝不写入宿主。
   - **仅限追加模式**：调用 `ScheduleManager.add_future_roam_trip(cid, curr_day, trip, true)`，随后立即调用 `try_sync_npc_arrival([cid])` 并核验 `scene_presence_overrides[cid] is Dictionary`。
3. **撞车与拒收零消耗铁律**：
   - 若因原生日程优先重叠或宿主拒收导致到场未确认，**本次事件彻底作废**：不写入 `s.records`、不扣任何冷却、不重置或推进 `miss_streak`、不消耗 `custom_daily_cap`、不销账 `consumed_hooks`；将该角色记入 `arrival_reject_cache`，在单回合上限内（`MAX_ARRIVAL_RETRIES`）改抽池中下一合格候选；若重试耗尽或池空，本回合干净空过。
4. **退场与宽限期防护**：
   - 访客自然退场时可按需调用 `conclude_active_trip_on_departure(cid)` 截断导演追加的普通行程行，但**严禁依赖宿主在 `now+59` 分钟宽限期内立刻拦截重复入场**；重复来访隔离完全以导演侧角色冷却与在场状态机为准。

## 6. 不可变黑盒验收基准（Stage 3 Lock 5）

- **W-1（Wave 0 零漂移）**：4 份静态表迁出 JSON 后，原 v1.3 + v1.4 离线套件 0 新增失败；PCK 包含全部新 JSON 且隐私扫描 0 命中。
- **W-2（第三方新地图默认开放）**：注入无任何 `node_overrides` 条目的未知新节点（如 `junko_palace`、`thwiki_suzunaan`、`thwiki_user_test`）后，默认 `access == "open"` 且正常进入抽签池，不因不在 48 节点表中被拦截。
- **W-3（中文私密房间拦截）**：玩家在 `current_sub_spot == "私宅主卧"` / `"私宅汤池"` / `"静海离宫内殿"`（配置加词后）与主区域 `""` 下，私密判定结果准确；不因误调模糊反查把第三方房间错归属到本体节点。
- **W-4（宿主/MOD 硬锁尊重）**：`bind_node == ""`（TH16 阶段 0 阿吽）与 `get_npc_node == ""`（盛夏/夜间莉莉白）在 Stage P1 100% 剔除，绝不调用 `add_future_roam_trip`。
- **W-5（非漫游池安全到场与零污染）**：非漫游池角色（如蕾米/荷取/紫）在神社经 `add_future_roam_trip(..., true)` 当日合法到场；其余角色 `daily_roam_plan`、`bind_node`、`ROAM_POOLS` 0 改动；畸形 `trip` 字典在调用前被拦截，0 畸形行写入宿主。
- **W-6（撞车不抢人与零消耗）**：目标在当前时段存在原生外部行程时，不覆盖其原生日程、不强拉、不记账、不进冷却、不扣保底进度。
