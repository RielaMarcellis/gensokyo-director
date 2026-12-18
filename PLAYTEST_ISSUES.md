# PLAYTEST_ISSUES.md（gensokyo-director 实机与模拟错题本）

> 规则（v12.3 Stage 5）：本文件与 `SPEC.md` 彻底分离。试玩与模拟中发现的问题先记在此处，修前统一分诊为 **Type B（SPEC 级架构硬伤）** / **Type A（调参或文案）** / **待取证**。**先根治 Type B，再调 Type A**；已解决并验证的条目移入底部归档区。

---

## 活跃问题列表（待进入 v1.5 分诊与设计）

### Type B（SPEC 级架构硬伤 — 归入 v1.5 治本）

- **PT-005｜反应层（`reactive`）缺少角色避人/避昼空间域约束与跨区追踪语义（附外部信箱归属误挂）**
  - **现象**：v1.4 实机在白昼 `human_village`（`access=open`）触发 `v14_react_49_kagerou`，引擎以 `p_roll=1.0` 直接通过 `scene_presence_overrides` 将避世/夜行妖怪今泉影狼跨区空投进人间之里街头；同时上游外部信箱（`Gensokyo-VCP-MemoBridge` v1.4.5 `vcp_hook_extractor.py`）因纯正则按日记目录归属，误将“与他人的约定”挂给了当时在场旁观的影狼。
  - **来源**：2026-12-16 v1.4 实机试玩（`human_village` 白昼，触发卡 `v14_react_49_kagerou`）。
  - **影响范围**：`director_engine.gd`（`_layer_row` / `reactive_rows` 空间访问模型）、角色静态数据表（缺避人/避昼区属性）、反应卡跨区追踪语义（`pursue` vs `local_only`）；外部上游另属 `Gensokyo-VCP-MemoBridge`（**已于 2026-12-16 升级至 v1.5 结构化 LLM 账本模式并实测根治旁观者误挂，剩余待修聚焦于本仓引擎端空间域约束**）。

- **PT-201｜`try_sync_npc_arrival` 游戏本体拒收门槛（`sm_has=false` 抽后撞墙损耗）**
  - **现象**：2026-12-18 凌晨（00:08–00:38）在博丽神社实机游玩中，连续抽中隐岐奈、蕾米、阿吽、荷取、莉莉白、琪露诺、紫时，游戏本体 `try_sync_npc_arrival` 均返回 `sm_has=false`（被本体拒收），直到抽中灵梦才返回 `sm_has=true`；导演侧安全重试并兜底，未引发报错，但产生明显抽后撞墙损耗（另曾于 2026-12-16 22:01/22:07 在 `ev_013 / char_keine_th06` 与 `v14_react_fallback_grudge / char_th16_eternity` 复现）。
  - **归属结论**：2026-12-18 实机实锤为游戏本体拒收门槛问题，不阻塞 v1.4 收口；正式升级为 Type B，留待 v1.5 与 `PT-005`（避人/避昼空间域）一并前移至抽签前准入过滤治本。

### Type A（调参 / 文案 — 移交 v1.5 统筹收口）

- **PT-103｜部分反应卡 `director_note` 人设腔调偏软/模板化（OOC）**
  - **现象**：`pack_14_reactive_hooks.json` 中 `v14_react_49_kagerou` 将影狼写成“神态端庄而温顺”“被轻慢后的窘迫”，偏离原作直来直去、小虚荣、易慌张的邻家大姐姐口吻。
  - **处理方向**：待 v1.5 Type B 空间规则定案后，攒批对 `pack_14_reactive_hooks.json` 70 张反应卡做一次集中文案/人设审计清洗。

- **PT-104｜外部钩子日限 1 条导致积压过期**
  - **现象**：2026-12-16 实机 Day 6 消费影狼后，外部信箱积压 9 条活跃钩子（含 Day 2 留下的慧音/萃香约定，Day 7 即将过期），后续钩子还未轮到出场就会静默过期。
  - **处理方向**：纳入 v1.5 取消 `PACE` 每日硬次数上限统筹改造，并按 `expires_day` 临期优先排序；上游伴生工具的串主语过滤保留在上游确定性过滤层，不混入本仓引擎。

- **PT-105｜私宅场景（`other_private`）日常权重被 `scene_mult=0.05` 压到几乎永不触发**
  - **现象**：2026-12-16 21:49 `other_private` 场景 Top3 权重被压至 `0.276 / 0.196`、总权 `41.124`，几乎必空。
  - **处理方向**：纳入 v1.5 核心调度权重调整，温和抬高 `other_private` 的 `scene_mult`（如 `0.15~0.25`）或对同住/屋主熟人圈豁免 `0.05` 惩罚。

### 待取证（未确认 — 移交 v1.5）

- **PT-202｜SL / 读档后连续触发 `track_b_buffer` 与多次 `cooldown` 的静默期成因**
  - **现象**：2026-12-16 21:31 与 12-17 00:16 `cleanup load` 后连续吃 buffer/cooldown 近 15 分钟无事件。
  - **处理方向**：纳入 v1.5 引擎调度与读档边界排查，核查是旧档本身仍在冷却内还是回档裁剪漏清跨档冷却。

---

## 已解决归档

- **PT-001｜单池混抽导致角色专属事件被日常卡稀释或挤压**（v1.4 已解决：`director_engine.gd` 三层优先级漏斗 + 独立配额与 `v1_4_r1_r6.gd` / 2026-12-17~18 实机验证通过）。
- **PT-002｜终身限次（`max_triggers`）与 `s.records` 裁剪回放冲突**（v1.4 已解决：`store.gd` 永久账本 `card_triggers` / `consumed_hooks` 与 `records` 裁剪隔离，回归全绿）。
- **PT-003｜多角色同框（`co_present`）跨房假在场 & `variants` 绕过风险**（v1.4 已解决：`world.gd` 同房在场判定 + `variants` 仅允许覆盖呈现层字段）。
- **PT-004｜卡片数值分散写死，缺乏参数单一真源**（v1.4 已解决：统一 `cadence_tier` 与引擎唯一配置表真源，去卡片魔法数字）。
- **PT-101｜单主体 `when.ids` 锁定防 `{char_name}` 串台**（v1.4 已解决：15 包 280 卡内容包统一单主体 `when.ids` 锁定，其余同框角色走 `co_present`）。
- **PT-102｜AI 容易“报菜名”把全部传闻/记忆一次性塞进开场**（v1.4 已解决：内容包 `director_note` 统一限制仅挑 1–2 条贴景细节自然带出）。
- **PT-106｜v1.4-r3 `debug.log` 可观测性字段落后 & 内置 15 包全量加载**（v1.4 已解决：补齐 `track`/`location`/`hook_id`/`nothing_w`/`miss_streak`/`reactive_cap`/分层 `excluded` 与 `taste_bridge` 跳过示例，合并 `BUILTIN_PACKS_DIR` 修复 `.pck` 虚拟路径加载，`v1_4_r1_r6.gd` 9 组 2,473 checks 全绿，28 条目完整包 `total=284 / rejected=0` 并于 2026-12-17~18 实机验证通过）。
