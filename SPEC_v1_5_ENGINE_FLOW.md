# SPEC_v1_5_ENGINE_FLOW.md（gensokyo-director v1.5 节奏调度、读档重建与来访生命周期规格）

- **版本**：`v1.5-engine-r1`（Stage 1 已拍板锁定，待 Stage 2 排期施工）
- **风险档位**：**L3 高危改动**（涉及核心抽签概率数学、SL 账本纯函数重建、多人原子事务、挽留状态机与 6 组原生存档信号接入）
- **基线版本**：`v1.4-engine-r3`（`SPEC_v1_4_ENGINE.md`）
- **配套图纸**：
  - 世界目录与安全到场通道：`SPEC_v1_5_WORLD_AND_DATA.md`
  - 跨 MOD 公共寄存柜、写回门禁与内容收尾：`SPEC_v1_5_INTEGRATION.md`
- **实证依据**：`research/v1_5_STAGE1_PROBLEM_DOSSIER.md`、`research/v1_5_stage1_runtime_probe.md`、`research/v1_5_stage1_pt201_live_probe.md`

## 1. 目标、红线与明确不做什么

### 本图纸目标
1. **统一双轴节奏模型**：彻底废除 `PACE` 每日硬上限与 `reactive.daily_cap = 1`，以时间轴指数衰减张力 + 有效回合轴保底平滑控节奏；同时根治 `PT-104`（钩子临期优先）、`PT-105`（私宅关系分段）与 `PT-202`（纯事件溯源 `_rebuild(s)` 根治读档静默）。
2. **来访完整生命周期**：落地 `#1` 纯导演侧搭话挽留宽限期状态机与 `#2` 顺序单元素 `[cid]` 编排式多人原子上门 Saga。
3. **原生信号与过期约定催办**：接入 `#3` 6 组已核实原生存档字段与 `#4` 双轨过期约定催办。

### 绝对红线与明确不做什么
- **严禁触碰 `active_portraits` / `ForcePortraitsModUI`**：多人上门与挽留全程仅走官方 `try_sync_npc_arrival` 与导演侧停留状态。
- **不调用未验证的 `protect_intimate_stay`**：挽留续住纯在导演侧控制，绝不修改宿主退场锁。
- **数值常数不写死在规格书**：本图纸仅锁公式结构、配置键名与安全边界；具体节奏拟合常数收口 `store.gd` 单一真源（SSOT），由 300 游戏日多画像模拟定标。

## 2. 取消每日硬上限与双轴节奏数学

### 2.1 废除硬上限与 `PACE` 角色重定义
- 移除 `PACE` 中的每日硬上限（原 `[8,1] / [5,2] / [3,3]`）与 `reactive.daily_cap = 1`。
- 保留高级配置 `custom_daily_cap`（默认 `0` 表示无限制；仅当玩家显式设置正整数时对全轨道触发总数生效）。
- `low / medium / high` 三档仅控制节拍配置组：`min_idle_turns`、`tau_mins`、`nothing_scale`、`relax_min_mins`、`pity_div`（键名与范围校验收口 `store.gd`）。

### 2.2 双轴解耦（时间轴 × 有效回合轴）
1. **时间轴（`total_mins = day * 1440 + mins`）— 防刷屏与 Relax 冷却**：
   - 采用闭式指数衰减张力：$I_{\text{now}} = I_{\text{prev}} \cdot e^{-\Delta t / \tau}$，每次成功提交事件后叠加增量 $\Delta I$（按轨道可配置）。
   - 当 $I_{\text{now}}$ 超过阈值或距上次成功事件不足 `relax_min_mins` 时进入 `Relax` 状态（温和压制 `ambient` 轨道，不硬锁 `reactive` 临期事件）。
   - 衰减张力同步放大 CK3 单池空签权重 $W_{\text{nothing}}$，使刚遇完人后自然降温、过一段时间自然回升。
2. **有效回合轴（`hist_len`）— 防睡眠跳时误爆保底**：
   - `min_idle_turns` 计数与 PRD 有效落空连击 `miss_streak` 仅在**“候选池非空且本回合抽中 `nothing`”**时递增 1；
   - 若因 P1–P4 准入过滤导致候选池为空、或因撞车/拒收导致零消耗作废，**严禁递增或重置 `miss_streak`**；
   - 跨夜睡眠跳时只衰减时间轴张力 $I_{\text{now}}$，不凭空制造保底连击。

### 2.3 三大体验硬伤根治
- **`PT-104`（钩子临期优先）**：
  - 废除反应层日限 1 条后，按 `d_rem = expires_day - curr_day` 计算紧急度乘数 $U(d_{\text{rem}})$；
  - 当 `d_rem <= 0`（当日到期）时触发临期旁路：豁免 `Relax` 与张力压制，仅要求距上次成功事件 `>= 1` 回合；
  - 对无到期日的原生钩子设定温和提权上限（`1.5x`），防止长期霸占或饿死。
- **`PT-105`（私宅社会关系分段）**：
  - 将 `other_private` 场景惩罚由一刀切改为按房主关系分档：房主为同行者或高好感熟人 `0.85`（房主本人反应卡豁免至 `1.0`）、普通相识 `0.60`、陌生人私宅 `0.25`（具体数值收口 `store.gd` 配置表）。
- **`PT-202`（纯事件溯源 `_rebuild(s)` 根治读档静默）**：
  - 删除持久化存档中独立的易错可变冷却/缓冲字段（消除 `idle_base=0` 跳过迁移与读档后叠加 `cooldown` + `track_b_buffer` 的根因）；
  - 修复 `Store.trim()` 与 `_observe()` 两处边界漏洞：
    1. 同分钟（`total_mins == total`）下按 `(location, hist_len)` 精确判未来，防止跨地点误裁或漏裁；
    2. 识别“读档恰好换了地点且时刻未倒退（`total >= _last.total`）”的快照变化，不再落入纯 `move` 分支跳过 `trim`；
  - 所有运行期节奏状态（$I_{\text{now}}$、`idle` 计数、单卡/单角冷却、`miss_streak`）统一由纯函数 `_rebuild(s)` 按 `(total_mins, hist_len)` 顺序从 `s.records` 确定性折叠重算。

## 3. 来访生命周期：`#1` 挽留宽限期 FSM 与 `#2` 多人原子 Saga

### 3.1 `#1` 纯导演侧搭话挽留宽限期状态机
- **数据结构**：`_stays[cid]` 新增 `grace_used: int`（硬上限 `MAX_GRACE_TURNS = 2`）、`offered: bool`（一旦输出告辞提示即不可逆置 `true`，此后禁止再续期，防叙事割裂）与 `last_engaged_turn: int`。
- **判定逻辑（启用 `_on_pb_turn(payload, player_action)`）**：
  1. **告别词一票否决**：玩家发言命中告别/送客词表时，直接放行退场，绝不续期；
  2. **一次来访限挽留 1 次、最多续 2 回合**：达到上限或 `offered == true` 后不再续期；
  3. **单访客在场**：若玩家发言非纯移动/睡觉指令且未命中告别词，允许隐式触发挽留续期；
  4. **多访客同场（保守消歧）**：仅当玩家明确呼语点名、别名+第二人称指向该角色，或延续上回合单对象对话时才为对应角色续期；泛泛群聊或向他人提及第三者名字时**保守不续期**；
  5. **完全服从宿主离场**：仅延迟导演侧 `due` 告辞提示输出，若宿主 `departed_chars` 已令角色离场则立即同步收口。

### 3.2 `#2` 多人结伴上门顺序单元素 `[cid]` 原子 Saga
鉴于探针已实锤原生 `try_sync_npc_arrival` 传多人数组为部分写入且无回滚，多人组合卡（含 `arrival_chars`）强制采用编排式 Saga：
1. **Phase 0（现场保护快照）**：记录调用前已在场的宿主角色集合 `pre_existing`，后续任何回滚严禁误删 `pre_existing` 成员。
2. **Phase 1（`STAGING` 顺序逐人入场）**：对 `arrival_chars` 逐一执行单元素 `[cid]` 入场（必要时先走 `SPEC_v1_5_WORLD_AND_DATA.md` §5.2 临时行程追加通道），并逐人核验 `scene_presence_overrides[cid] is Dictionary`。
3. **Phase 2（提交或逆序全量回滚）**：
   - 全员确认成功 → 提交共享 `group_id` 并统一记账；
   - 任一人失败 → 立即逆序对本次已拉入的导演归属角色执行 `_erase_owned(cid)` + `_store.void_pending()`，将失败角色记入 `arrival_reject_cache`；若出现无法清除的残余则记录 `COMPENSATION_RESIDUAL` 诊断告警；
   - **回滚后回合动作**：本次组合卡零消耗作废，允许本回合静默重抽普通单人卡（最多 1 次），再失败则干净空过。

## 4. `#3` 原生世界信号适配器与 `#4` 过期约定催办

### 4.1 6 组已核实原生存档字段只读适配器（缺失一律 `pending`）
| 信号组 | 持久化字段 / 运行期真源 | 缺失与异常策略 |
| :--- | :--- | :--- |
| 文文新闻 | `GameState.bunbunmaru_*` | 缺字段/非预期类型标 `pending` 跳过，绝不强转 0 |
| 告示栏与委托 | `GameState.village_board_quests`（5 键）/`commissions` | 逐条校验必填键，坏项跳过 |
| 宴会倒计时 | `GameState.next_*_banquet_day` / `player_banquet` | 缺失或非整型标 `pending` |
| 爽约/嫉妒/信物 | `GameState.stood_up_records` / `jealousy` / `char_gifted_keepsakes` | 仅按精确 `cid` 只读查询 |
| 随身与状态 | `GameState.pocket_items` / `key_items` / `drunk_level` / `stamina` | 类型异常按 `pending` 处理 |
| 环境与行程 | `current_weather` / `current_node` / `current_sub_spot` / `node_visit_counts`；日程运行期读 `ScheduleManager.daily_roam_plan` / `future_roam_plans`（兼容 3 键/8 键行） | 禁止运行期读取不存在的 `GameState.roam_plan` |

### 4.2 `#4` 双轨过期约定自动催办
1. **原生确定性轨（公开版默认）**：仅扫描原生 `memory_hooks` 中严格匹配 `(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]` 的未履约条目，提取到期日与 `curr_day` 比较；**禁止匹配裸 `第(\d+)天`**（防止误判过去式记录），无日期条目静默跳过。
2. **可选伴生增强轨**：若外部信箱 `gensokyo_director_external_hooks.json` 条目携带整型 `due_day`，直接执行确定性比较 `curr_day > due_day`，超期时按 `PT-104` 规则抬升催办权重，落地后写入 `consumed_hooks` 防复读。

## 5. 不可变黑盒验收基准（Stage 3 Lock 5）

- **E-1（去硬上限 + 300 日拟合达标）**：`low / medium / high` 在默认 `custom_daily_cap = 0` 下不再出现单日硬截断；300 游戏日三画像（蹲点/跑图/高频 SL）模拟输出完整明细报表（日均触发、最长连空、各轨道占比），无睡眠误爆保底、无连环刷屏；手动设 `custom_daily_cap > 0` 时严格生效。
- **E-2（`PT-202` 读档纯重建）**：覆盖同分钟跨图 SL、换地点非倒退 SL、连续回档 3 次等场景，`_rebuild(s)` 重算结果与未发生未来事件时的状态逐字段一致，无虚假 `cooldown` / `track_b_buffer` 静默锁死。
- **E-3（`PT-104` / `PT-105`）**：当日到期钩子可穿透 `Relax` 触发；私宅三档关系倍率排序严格满足 `companion/close > acquaintance > stranger`。
- **E-4（`#1` 挽留 FSM）**：单访客挽留最多续 2 回合且仅 1 次；告别词一票否决；`offered == true` 后不可逆；多访客未点名保守不续；宿主 `departed_chars` 优先收口。
- **E-5（`#2` 多人 Saga 原子性）**：双人卡第 2 人被拒时，第 1 人 100% 撤回且不误删 `pre_existing` 原住民；组合卡零消耗作废，重抽单人卡限 1 次，全程 0 触碰 `active_portraits`。
- **E-6（`#3` / `#4` 容错）**：6 组原生字段任一缺失/损坏时无报错、均降级 `pending`；过去式 `第N日` 不误触发过期催办，合法 `明日(第N天)` 与伴生 `due_day` 准确触发并销账。
