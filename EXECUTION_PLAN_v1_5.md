# EXECUTION_PLAN_v1_5.md（gensokyo-director v1.5 分波施工与派单计划 · Stage 2）

- **依据定稿规格**：
  - `SPEC_v1_5_WORLD_AND_DATA.md`（`v1.5-world-r1`）
  - `SPEC_v1_5_ENGINE_FLOW.md`（`v1.5-engine-r1`）
  - `SPEC_v1_5_INTEGRATION.md`（`v1.5-integration-r1`）
- **基线版本**：`v1.4-engine-r2`（`commit:96e10b3`）
- **风险档位**：**L3 高危改动**（需过过程 `ai review` + L3 五把独立审核锁 + L3 五道硬门）
- **引用指南**：`v12.4`（详见 `AGENTS.md`）

---

## 一、全局绝对红线（全波次生效）

1. **严禁手抄 SPEC 参数**：所有阈值、常量、公式与验收基准一律以 3 份 `SPEC_v1_5_*.md` 原文及单一真源 `store.gd` / `defaults/*.json` 为准，任务书严禁手抄数值。
2. **严禁修改 `mods/gensokyo_director/director_ui.gd`**：新增配置项仅收口至 JSON 配置文件与 `README.md`，不在常驻侧栏叠新行。
3. **严禁触碰 `active_portraits` / `ForcePortraitsModUI`**：到场、挽留与多人上门仅走官方 `try_sync_npc_arrival` 与导演侧停留状态。
4. **严禁调用禁用宿主接口**：硬禁用 `ScheduleManager.apply_story_schedule_change` 与覆盖模式 `ScheduleManager.add_future_roam_trip(..., false)`；禁止调用 `protect_intimate_stay` 及未验证的 Tier B 写回接口；移除不存在的 `modify_npc_schedule` / `create_commission`；禁止使用 `find_owner_node_for_sub_spot` / `resolve_node_id` / `get_valid_sub_spots_for_node` 做隐私或归属判定。
5. **严禁放宽或篡改既有测试断言**：所有已批准的 v1.3 / v1.4 回归用例及 v1.5 不可变黑盒验收基准（`W-1~W-6`、`E-1~E-6`、`I-1~I-4`）只可增加覆盖，不可删减或放宽。

---

## 二、分波施工排期与文件边界矩阵

| 波次 | 轨道 | 依据图纸 | 独占文件边界（物理隔离，零冲突） | 验收门禁 & 质检 |
| :--- | :--- | :--- | :--- | :--- |
| **Wave 0（纯静态表迁移地基）** | 主线 A | `SPEC_v1_5_WORLD_AND_DATA.md` §3 | **新增 4 JSON**：`mods/gensokyo_director/defaults/taste_fallback_db.json`、`indoor_spots.json`、`node_overrides.json`、`room_owners.json`<br>**改造**：`taste_fallback_db.gd`、`indoor_spots_v1_1.gd`、`store.gd`（仅 48 节点改读 JSON，保持原行为 100% 等价）、`world.gd`（仅 17 屋主改读 JSON）、`tools/pack_pck.py`、`tools/gensokyo_director_card_tester.py` | `W-1` + 原 v1.3/v1.4 全套 0 新增失败 + `pck_smoke` 全绿 + `ai review --full` |
| **Wave 1A（真黑名单世界 + 安全来访）** | 主线 A | `SPEC_v1_5_WORLD_AND_DATA.md` §4–§5 | `world.gd`（`WorldCatalog` 三层解析 + 极简中文私密词）、`director_content.gd`（`domain_tags` / `home_nodes` / `reach_mode` / `ignore_time_domain` / `arrival_chars`）、`store.gd`（覆写/黑名单配置键）、`director_engine.gd`（Stage P1–P4 抽前准入 + `arrival_reject_cache` 预留 `clear_arrival_reject_cache()` 钩子）、`GensokyoDirector.gd`（`add_future_roam_trip(..., true)` 强校验安全来访与撞车零消耗重试）<br>**新测试**：`tests/v1_5_world_and_arrival.gd` | `W-2 ~ W-6` 全绿 + 原回归 0 失败 + `ai review --full` |
| **Wave 1B（独立外围模块，可与 1A 并行）** | 并行线 B | `SPEC_v1_5_ENGINE_FLOW.md` §4 + `SPEC_v1_5_INTEGRATION.md` §2–§4 | **纯新建模块（零碰核心文件）**：<br>• `mods/gensokyo_director/world_signals.gd`（`#3` 6 组只读存档适配 + `#4` 双轨过期催办 + `#7` `__moon_weave_v1__` 只读预留）<br>• `mods/gensokyo_director/public_locker.gd`（`#6` 纯 Variant `Engine.set_meta` Schema v1 + 双向握手 + 退出清理）<br>• `mods/gensokyo_director/writeback_gate.gd`（`#5` Tier A 放行 / Tier B 默认关闭 / 三态熔断器）<br>**新测试**：`tests/v1_5_signals.gd`、`tests/v1_5_integration.gd` | `E-6`、`I-1 ~ I-3` 全绿 + `ai review --full` |
| **Wave 2（节奏引擎 + SL 纯重建 + 来访生命周期，按 2A→2B→2C 串行）** | 主线 A | `SPEC_v1_5_ENGINE_FLOW.md` §2–§3 + 挂载 Wave 1B | • **2A `store.gd`**：废除每日硬上限、保留 `custom_daily_cap = 0`、去除可变冷却/缓冲持久化字段、修复 `trim()` 同分钟 `(location, hist_len)`<br>• **2B `director_engine.gd`**：时间轴指数衰减张力 × 有效回合 `miss_streak`、纯函数 `_rebuild(s)` 折叠重算、换图非倒退 SL 识别、`PT-104` / `PT-105`、接入 `world_signals.gd`<br>• **2C `GensokyoDirector.gd`**：`#1` `_on_pb_turn` 挽留 FSM、`#2` 顺序单元素 `[cid]` 多人原子 Saga、挂载 `public_locker.gd` 与 `writeback_gate.gd`<br>• **拟合定标**：300 游戏日三画像（蹲点/跑图/高频 SL）模拟输出明细报表，定标 `store.gd` 五元组 SSOT<br>**新测试**：`tests/v1_5_engine_flow.gd`、`tests/v1_5_sim_300d.gd` | `E-1 ~ E-5` + 全量回归 0 失败 + 300 日明细报表人工可读 + `ai review --full --hardcode` |
| **Wave 3（Stage 3–4 L3 终审与裸包交付）** | Stage 3–4 | `v12.4` L3 + `SPEC_v1_5_INTEGRATION.md` `I-4` | `dist/gensokyo_director.pck`（未压缩裸包 + SHA256）、`tests/pck_smoke.gd`（补 v1.5 冒烟）、`LOG.md` 一页交付回执 | `I-4` + 三处隐私扫描 `privacy_hits = 0` + 云端跨家族无前情盲审（绑 `commit:<sha7>`）→ 待本人实机核验 |
| **Wave 4（内容收尾，严格在引擎验收后）** | 并行线 B（云端） | `SPEC_v1_5_INTEGRATION.md` §5 | 仅改卡包 JSON（`pack_14_reactive_hooks.json` 70 张反应卡 OOC 审计与腔调清洗、补齐 `reach_mode`、按需校验多人卡 `arrival_chars`），零触碰引擎 `.gd` | `Content.load_event_packs()` 零拒收 + `gensokyo_director_card_tester.py` 全绿 + 隐私扫描 `privacy_hits = 0` |

---

## 三、每波标准收活门禁

1. 波次完成后，主控核查工作树 `git status -sb` 与 `git diff --stat`，确认零越界文件改动与零测试断言放宽。
2. 执行本机只读盲审 `ai review --full --task <TASK.md> --developer <执行CLI> --tests <测试输出>`，对照对应 `SPEC_v1_5_*.md` 逐项验真裁决。
3. 全项通过后按波次提交干净 snapshot commit，再推进下一波次。
