# SPEC_v1_5_INTEGRATION.md（gensokyo-director v1.5 跨 MOD 集成、安全写回与内容收尾规格）

- **版本**：`v1.5-integration-r1`（Stage 1 已拍板锁定，待 Stage 2 排期施工）
- **风险档位**：**L3 高危改动**（涉及引擎级元数据清理防闪退、宿主写回熔断器与最终 `.pck` 成品包隐私门禁）
- **基线版本**：`v1.4-engine-r3`（`SPEC_v1_4_ENGINE.md`）+ `SPEC_v1_4_CONTENT_PACK.md`
- **配套图纸**：
  - 世界目录与安全到场通道：`SPEC_v1_5_WORLD_AND_DATA.md`
  - 节奏调度与来访生命周期：`SPEC_v1_5_ENGINE_FLOW.md`
- **实证依据**：`research/v1_5_STAGE1_PROBLEM_DOSSIER.md`、`research/v1_5_stage1_pt201_live_probe.md`、`research/v1_5_stage1_trip_and_subspot_probe.md`

## 1. 目标、红线与明确不做什么

### 本图纸目标
1. **`#6` 零依赖纯 Variant 公共寄存柜（`Engine.set_meta` Schema v1）**：面向下游自用或第三方 MOD（如 `Scene-Cast-Sync`、`VcpMemoBridge`）提供只读状态快照与事件通知，且未安装下游 MOD 的公开版玩家完全零感知、零报错。
2. **`#5` 受控世界写回门禁（`HostWritebackGate`）**：仅默认开启实测安全的两项后置写回（传闻、临时心情），其余未验证接口默认关闭，并配三态熔断保护。
3. **`#7` 远期《缘织》只读预留与 `PT-103` 内容收尾排期**：明确远期探测约定，并排定 v1.5 核心验收后的 70 张反应卡 OOC 清洗收尾批次。

### 绝对红线与明确不做什么
- **严禁在 `Engine.set_meta` 存入引用/脚本对象**：基于 Godot 4 已知退出崩溃缺陷（`godotengine/godot#123712`），严禁存入脚本化 `RefCounted`、`Node`、`Signal` 或 `Callable`。
- **v1.5 不开放第三方权重/条件写回调**：公共寄存柜 v1.5 锁死“纯数据只读快照 + 事件通知”，权重修正回调仅预留扩展键位，延后至有第二消费方时再评审。
- **不启用任何未验证写回接口**：`add_commission`、`tick_commissions`、`create_rumor`、`protect_intimate_stay` 在 v1.5 一律保持默认关闭（`enabled: false`）；已确认不存在的 `modify_npc_schedule`、`create_commission` 彻底移除；`apply_story_schedule_change` 留给本体约会系统，禁止接入。
- **不在 v1.5 锁入《缘织》业务逻辑**：仅保留只读存在性探测约定。

## 2. `#6` 零依赖纯 Variant 公共寄存柜（Schema v1）

### 2.1 存储契约
- **Meta 键名**：`&"gensokyo_director_v1"`。
- **允许存储的类型**：仅限纯内置 Variant（`int`、`float`、`bool`、`String`、`StringName`、`Array`、`Dictionary`），每次发布快照均执行 `duplicate(true)` 深拷贝，确保下游篡改不影响导演内部状态。
- **数据结构（Schema v1）**：
  - `schema_version: 1`
  - `director_version: String`
  - `owner_instance_id: int`（导演主节点 `get_instance_id()`）
  - `revision: int`（每次状态更新单调递增）
  - `capabilities: Dictionary`（声明当前支持的能力标志，如 `{"readonly_snapshot": true, "weight_hooks": false}`）
  - `snapshot: Dictionary`（当前在场导演访客列表、最近触发轨道/卡 ID、当前节点/子房间归类、节奏状态摘要等轻量脱敏只读字段，严禁写入玩家私密剧情原文）
  - `listeners: Dictionary`（按 `mod_id -> {"target_id": int, "method": StringName}` 登记的通知目标；回调前必须以 `instance_from_id(target_id)` + `is_instance_valid()` 校验，死对象自动修剪）

### 2.2 加载顺序无关与退出清理
- **双向握手**：
  - 导演 `_enter_tree()` 初始化时，若 `Engine.has_meta(&"gensokyo_director_v1")` 已存在下游预注册的 `listeners`，合并保留而不覆盖，并向 `&"gensokyo_director_listeners"` 节点组发出就绪通知；
  - 导演不主动查找、不等待、不依赖任何外部 MOD。
- **退出清理（防 Godot 4 退出泄漏/闪退）**：
  - 在 `_exit_tree()` 与 `NOTIFICATION_WM_CLOSE_REQUEST` 中校验 `owner_instance_id` 匹配后，调用 `Engine.remove_meta(&"gensokyo_director_v1")` 彻底清理。

## 3. `#5` 受控世界写回门禁（`HostWritebackGate`）

全部世界写回统一定义为**尽最大努力的后置副作用（Best-Effort Post-Effect）**：事件主流程提交并记账后才尝试写回；写回失败绝不回滚已提交事件，仅记诊断日志并更新熔断状态。

### 3.1 分级开关矩阵
| 档位 | 接口清单 | v1.5 默认状态 | 依据与边界 |
| :--- | :--- | :--- | :--- |
| **Tier A（已实测安全）** | `spawn_rumor`（写 `ScheduleManager.active_rumors`）、`set_temp_mood`（写 `GameState.char_temp_moods`） | **默认开启（`enabled: true`）** | v1.0 探针实测生效，不清空日程覆盖表与记忆钩子 |
| **已确认不存在（移除）** | `modify_npc_schedule`、`create_commission` | **彻底移除** | Stage 1 反射实锤 `ScheduleManager` 无此方法 |
| **专属通道（不走写回门禁）** | `add_future_roam_trip(..., append_mode=true)` | 由 `SPEC_v1_5_WORLD_AND_DATA.md` 到场控制器专管 | 仅作到场前临时行程追加，不属于事件后置写回 |
| **明确禁用** | `apply_story_schedule_change` | **硬禁用** | 留给游戏本体剧情约会系统 |
| **Tier B（未验证，留待后续版本）** | `add_commission`、`tick_commissions`、`create_rumor`、`protect_intimate_stay` | **默认关闭（`enabled: false`）** | 未经独立单回合副作用探针验证，v1.5 不开放 |

### 3.2 写前校验与三态熔断器
1. **写前校验**：调用前检查宿主单例存在、`has_method(...)`、目标容器类型合法及入参非空/类型匹配；不通过直接短路返回，不抛运行时错误。
2. **三态熔断器（按接口独立计数）**：
   - `CLOSED`（正常放行）：调用成功清零失败计数；
   - `OPEN`（会话熔断）：同一接口连续失败 **2 次** 自动切换为 `OPEN`，本会话内静默跳过后续调用并降级为导演侧纯叙事表达；
   - `DISABLED`（结构熔断）：若检测到宿主方法缺失或签名/容器类型不匹配，直接切换为 `DISABLED`，本会话不再重试。

## 4. `#7` 远期《缘织》只读预留

- v1.5 不实现《缘织》6 维感情选角或加权逻辑；
- 仅在适配层文档与探测约定中预留只读检查键 `GameState.first_met_day.has("__moon_weave_v1__")`，未命中时保持原版 `affection` 逻辑完全不变。

## 5. `PT-103` 内容收尾批次排期（紧接核心引擎验收后）

- **执行时机**：在 `SPEC_v1_5_WORLD_AND_DATA.md`、`SPEC_v1_5_ENGINE_FLOW.md`、`SPEC_v1_5_INTEGRATION.md` 三份引擎图纸全部完成编码、离线回归与实机核验稳定后，立即开启 v1.5 最终收尾批次执行 `PT-103`，不与底层代码改造混在同一提交中。
- **范围（对应 `SPEC_v1_4_CONTENT_PACK.md` v1.5 增量）**：
  1. 对 `pack_14_reactive_hooks.json` 70 张反应卡进行集中 OOC 审计与腔调清洗（收紧过宽触发条件、修正模板化 `director_note`）；
  2. 为反应卡补齐 `reach_mode`（`local_only` / `pursue`）标注；
  3. 按需为多人组合卡补齐 `arrival_chars` 字段校验。
- **验收**：全部卡包通过 `Content.load_event_packs()` 零拒收校验与确定性隐私扫描（`privacy_hits = 0`）。

## 6. 不可变黑盒验收基准（Stage 3 Lock 5）

- **I-1（公共寄存柜纯 Variant 与退出清理）**：检查 `Engine.get_meta(&"gensokyo_director_v1")` 递归遍历全部键值，0 个 `Object`/`Callable`/`Signal` 实例；外部修改返回的 `snapshot` 不影响导演内部状态；`_exit_tree()` 后 `Engine.has_meta(&"gensokyo_director_v1") == false`。
- **I-2（双向握手与死对象修剪）**：先注册监听再挂导演、先挂导演再注册监听均可收到通知；释放监听对象后再次通知无报错且自动移除失效条目；无任何下游 MOD 时 0 报错。
- **I-3（写回门禁分级与三态熔断）**：Tier A（`spawn_rumor`、`set_temp_mood`）正常生效；Tier B 接口默认关闭且拒绝执行；注入模拟连续 2 次失败后状态切 `OPEN` 停止调用且不回滚已提交事件；方法缺失直接切 `DISABLED`。
- **I-4（成品包与隐私）**：最终 `.pck` 经隔离无头冒烟全绿，源码/配置/文档/成品包/Git 历史隐私扫描均 `privacy_hits = 0`。
