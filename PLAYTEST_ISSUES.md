# PLAYTEST_ISSUES.md（gensokyo-director 实机与模拟错题本）

> 规则（v12.3 Stage 5）：本文件与 `SPEC.md` 彻底分离。试玩与模拟中发现的问题先记在此处，修前统一分诊为 **Type B（SPEC 级架构硬伤）** / **Type A（调参或文案）** / **待取证**。**先根治 Type B，再调 Type A**；已解决并验证的条目移入底部归档区。

---

## 活跃问题列表（待进入 v1.4 分诊与设计）

### Type B（SPEC 级架构硬伤 — 必须先在引擎 SPEC 根治）

- **PT-001｜单池混抽导致角色专属事件被日常卡稀释或挤压**
  - **现象**：把 67 角色 191 张专属事件卡塞进现有 27 张通用日常卡的单一抽奖池后，要么专属事件被日常池淹没难触发，要么拉高专属权重反过来把日常生态打死。
  - **来源**：v1.3-r4 实机与 v1.4 灵梦 12 卡试点模拟。
  - **影响范围**：`director_engine.gd` 抽签通道、`store.gd` 每日配额与冷却。

- **PT-002｜终身限次（`max_triggers`）与 `s.records` 裁剪回放冲突**
  - **现象**：现有 `store.gd` 通过 `_rebuild()` 从 `s.records` 重建计数，而 `trim()` 会裁剪旧记录；若一次性/限次大事件（如 `max_triggers: 1/2`）仅靠近期 `s.records` 重建，记录一裁就会失忆重演。
  - **来源**：v1.4 架构红队盲审与 `store.gd` 源码核查。
  - **影响范围**：`store.gd` 持久化结构、`_valid_slot()`、`_rebuild()`、`void_pending()`。

- **PT-003｜多角色同框（`co_present`）跨房假在场 & `variants` 绕过风险**
  - **现象**：仅凭同大地图判定配角在场会导致“隔墙/不同房间也能触发同框戏”的假在场；且外部内容包若能用 `variants` 覆盖主卡门槛，可能绕过引擎安全不变量。
  - **来源**：v1.4 红队盲审与灵梦试点卡复核。
  - **影响范围**：`world.gd` 在场判定、`director_content.gd` 白名单、`director_engine.gd` 资格过滤。

- **PT-004｜卡片数值分散写死，缺乏参数单一真源**
  - **现象**：灵梦 12 卡试点把 `base_weight` 和 `cooldown_mins` 直接写死在每张卡 JSON 里，扩到 191 张后调平衡会变成改 191 处魔法数字的灾难。
  - **来源**：v1.4 流程审计。
  - **影响范围**：引擎配置 Schema 与 191 卡内容包 Schema 边界。

- **PT-005｜反应层（`reactive`）缺少角色避人/避昼空间域约束与跨区追踪语义（附外部信箱归属误挂）**
  - **现象**：v1.4 实机在白昼 `human_village`（`access=open`）触发 `v14_react_49_kagerou`，引擎以 `p_roll=1.0` 直接通过 `scene_presence_overrides` 将避世/夜行妖怪今泉影狼跨区空投进人间之里街头；同时上游外部信箱（`Gensokyo-VCP-MemoBridge` v1.4.5 `vcp_hook_extractor.py`）因纯正则按日记目录归属，误将“与他人的约定”挂给了当时在场旁观的影狼。
  - **来源**：2026-12-16 v1.4 实机试玩（`human_village` 白昼，触发卡 `v14_react_49_kagerou`）。
  - **影响范围**：`director_engine.gd`（`_layer_row` / `reactive_rows` 空间访问模型）、角色静态数据表（缺避人/避昼区属性）、反应卡跨区追踪语义（`pursue` vs `local_only`）；外部上游另属 `Gensokyo-VCP-MemoBridge`（**已于 2026-12-16 升级至 v1.5 结构化 LLM 账本模式并实测根治旁观者误挂，剩余待修聚焦于本仓引擎端空间域约束**）。

### Type A（调参 / 文案 — 等 Type B 根治后再统一收口）

- **PT-101｜单主体 `when.ids` 锁定防 `{char_name}` 串台**
  - **现象**：一张卡写多个主体 ID 会导致角色台词与触发者错位，同时造成笛卡尔积多行权重膨胀。
  - **处理方向**：内容包强制每张专属卡 `when.ids` 仅锁 1 名主触发角色，其余同框角色走 `co_present`。

- **PT-102｜AI 容易“报菜名”把全部传闻/记忆一次性塞进开场**
  - **现象**：灵梦试点首轮盲测中，AI 把传闻与备忘全盘托出，像播报员且抢玩家回合。
  - **处理方向**：内容包 `director_note` 统一指令“只挑 1–2 条最贴景的细节自然带出、开场姿态留活口、把回应权交还玩家”。

- **PT-103｜部分反应卡 `director_note` 人设腔调偏软/模板化（OOC）**
  - **现象**：`pack_14_reactive_hooks.json` 中 `v14_react_49_kagerou` 将影狼写成“神态端庄而温顺”“被轻慢后的窘迫”，偏离原作直来直去、小虚荣、易慌张的邻家大姐姐口吻。
  - **处理方向**：待 Type B 空间规则定案后，攒批对 `pack_14_reactive_hooks.json` 70 张反应卡做一次集中文案/人设审计清洗。

- **PT-104｜外部钩子日限 1 条导致积压过期**
  - **现象**：2026-12-16 实机 Day 6 消费影狼后，外部信箱积压 9 条活跃钩子（含 Day 2 留下的慧音/萃香约定，Day 7 即将过期），后续钩子还未轮到出场就会静默过期。
  - **处理方向**：将 `reactive` 的 `daily_cap` 挂入 `PACE` 配置（如 `high=2`）或按 `expires_day` 临期优先排序；同时注明上游 `Gensokyo-VCP-MemoBridge`（4B 模型 `qwen3.5-4b-uncensored-q4_k_m`）的串主语问题归上游增加“角色名/别名必须出现在 `source_norm` 原文”的确定性硬过滤，不混入本仓引擎。

- **PT-105｜私宅场景（`other_private`）日常权重被 `scene_mult=0.05` 压到几乎永不触发**
  - **现象**：2026-12-16 21:49 `other_private` 场景 Top3 权重被压至 `0.276 / 0.196`、总权 `41.124`，几乎必空。
  - **处理方向**：温和抬高 `other_private` 的 `scene_mult`（如 `0.15~0.25`）或仅对同住/屋主熟人圈豁免 `0.05` 惩罚。

- **PT-106｜v1.4-r3 `debug.log` 可观测性字段落后**
  - **现象**：r3 运行期日志仍沿用旧壳（`skip gate` / `p_roll` / `floor`），缺失 `track`、`location`、`hook_id`、`nothing_w`、`miss_streak`、`reactive`/`signature` 层 `excluded` 统计、`reactive_cap_reached` 标记及 `taste_bridge` 跳过示例，导致排查半盲。
  - **状态**：已将云端 `BUILTIN_PACKS_DIR` 内置 15 包加载逻辑（含去掉 `.pck` 虚拟路径下 `DirAccess.dir_exists_absolute` 误杀）正式合回本地仓，`v1_4_r1_r6.gd`（9 组 / 2,473 checks / 55 scenes）及 14 套基础回归全绿；已构建 28 条目完整版（`603,333` B，SHA256 `d304088c8e572b2bff6d2b9083be96677101520a8d58e69c8f4cb9d22d6b5a07`，`privacy_hits=0`）并经空白 Godot 4.7.2 无头挂载实测确认 `total=284 / signature=191 / reactive=70 / rejected=0`，已原子替换进游戏 `mods/gensokyo_director.pck`（旧包仍备于 `_mod_backups/gensokyo_director_20261217_pre_pt106.pck`），待游戏内 Mod 框架重新合并 `_merged_mods.pck` 后实机核验。

### 待取证（未确认）

- **PT-201｜`arrival_unconfirmed` 抽后撞墙损耗（`sm_has=false`）**
  - **现象**：2026-12-16 22:01（`ev_013 / char_keine_th06`）及 22:07（`v14_react_fallback_grudge / char_th16_eternity`）均出现抽中后框架未拉入场景。
  - **处理方向**：待取证本体 `try_sync_npc_arrival` 拒收条件后前移至抽签前过滤。

- **PT-202｜SL / 读档后连续触发 `track_b_buffer` 与多次 `cooldown` 的静默期成因**
  - **现象**：2026-12-16 21:31 与 12-17 00:16 `cleanup load` 后连续吃 buffer/cooldown 近 15 分钟无事件。
  - **处理方向**：待核查是旧档本身仍在冷却内还是回档裁剪漏清跨档冷却。

---

## 已解决归档

- *(v1.4 验收通过后将已解决条目移入此处)*
