# SPEC.md — gensokyo-director（幻想乡动势 / 随机事件导演 MOD）

- **规格版本**：`v1.1`（已批准）
- **定稿日期**：2026-12-09
- **修订日期**：2026-12-10
- **遵循流程**：`VibeCoding_Projects/00_VibeCoding_Workflow_Guide_v12.1.md`（风险档位：**L3 高危改动**）
- **技术基线与实证引用**：
  - `AGENTS.md`（v12.1 开机 6 条家法）
  - `research/spike_report.md`（本机引擎/总线/现有 MOD 技术探针硬结论）
  - `research/algorithm_research.md`（成熟游戏导演与社交选人算法调研）
  - `research/four_mods_reference_audit.md`（4 个社区参考 MOD 解包实证）
  - `research/weighted_algorithms_compendium.md`（加权抽签、防淹没、防刷屏与熟悉度曲线参考大全，供 Phase 2 实测对比调参）

---

## 1. 一句话目标与明确非目标

### 核心目标

为《东方幻想乡沙盒》（Godot 4 + 绘卷总线 v2）开发「幻想乡动势 / 随机事件导演」MOD：在不污染原版存档、不触发双结算、不与名单锁/正史守护冲突、不破坏正文沉浸感的前提下，通过本地可自定义双 JSON 与确定性加权算法，让熟人按人设与关系主动上门、生面孔偶尔破冰偶遇、场外动势自然切入，由规则定「发生什么」、AI 演「怎么演」。

### 明确非目标（本版仍不实现）

1. **不适配手机端**（不做手机单文件限制，但仍严格遵守绘卷总线 v2 规范）。
2. **不做悬浮胶囊**，仅做右侧收纳栏（`RightPanel`）极简面板。
3. **不复用原版 `proactive_visitor` / `proactive_conf_*`**，**严禁使用 `set_script` / `.remap` 包装 `PromptBuilder` 或任何原版脚本**（绘卷总线 v2 模式 A 规定：有总线只注册钩子）。
4. **不写入未实测的引擎底层扩展接口**：本版不启用 `spawn_rumor`、`set_temp_mood`；保留通过导演备注引导 AI 原生填写 `add_memory_hooks`。
5. **不做**：永琳试药状态机、夜访私室、小报复好感硬改、聊天正文系统弹窗/播报条、事件历史回看列表、游戏内手动刷事件按钮、IAUS 多维补偿公式（当前维度 < 4 无需引入）。

---

## 2. 工程与 L3 安全硬红线

### 2.1 绘卷总线 v2 模式 A 接入与 F12 禁用遵从

- 延迟 2 帧获取 `/root/ModManagerUI`，校验 `str(mm.call("get_bus_version")) == "2.0"`；无总线则静默休眠，绝不降级 `set_script`。
- 仅通过总线注册 `register_pb_turn_hook`、`register_pb_sys_hook`（按需）、`register_gs_turn_hook`；`_exit_tree()` 中调用 `unregister_mod_hooks(MOD_ID)` 防热重载残留。
- `GS_TURN` 拉人优先级设为 **`960~990`**（高于名单锁 `900` 与正史守护 `950`，避开 `DirectorModeFW` 的 `9999`）。
- **F12 禁用零注入**：每次钩子入口必须检查框架 `is_mod_disabled`（及自身总开关）；禁用态下必须零提示词注入、零拉人、零状态改写。

### 2.2 常规回合不改立绘 + 精准账本清理（防「鬼跟人」与防误删）

- **常规回合不改立绘**：导演在 `GS_TURN` 中**只调用 `ScheduleManager.try_sync_npc_arrival([cid])`** 拉人，并将 `cid` 记入临时来访账本 `_director_visitors`。`PB_TURN` 和 `GS_TURN` 均不修改 `GameState.active_portraits` 或 `main._last_portraits`。下回合由导演备注提示 AI 描写该角色开口并在 `cast_sync_cast` 中列出她，立绘由名单锁 `900` 统一对齐。
- **候选人硬排除**：排除 `GameState.played_canon_id`（玩家自身扮演的原著角色）、`GameState.companion_ids`（已在同行角色）、当前已在 `GameState.active_portraits` 中的角色。
- **精准退场清理**：换地图、自然告辞结算后、读档/切档或紧急清场时，只逐项删除 `ScheduleManager` / `GameState` 的 `scene_presence_overrides` 中仍属导演账本的条目，**不整表清空，不动他方条目（包括同 `cid` 的接管条目）**。退场后在下 1 次可注入的 `PB_TURN` 附带一句自动过期的反惯性提示（如「{char_name} 刚刚已告辞离开当前地点」），不写入持久记忆。
- **唯一立绘例外**：玩家主动执行 `emergency_clear_visitors()` 时，先释放导演账本及其在场覆盖，再从存在且类型正确的 `GameState.active_portraits` 和 `main._last_portraits` 中逐项删除本次真正清离的导演 `cid`。保留其余立绘；主场景舞台就绪时调用 `_update_vn_stage()` 立即刷新，否则跳过刷新。清场后刷写独立账本；结果的 `cleared` / `cleared_names` 不含仍被他方留场的角色，`portrait_synced` 表示实际调用了舞台刷新，`ok` 表示清场获准且账本没有待写入的更改。

### 2.3 双结算幂等、游戏绝对时刻冷却与读档时间裁剪

- **双结算幂等防重**：`PB_TURN` 每回合生成唯一回合令牌；`GS_TURN` 校验令牌，同令牌二次进入立刻 `return`（防两代 GS 护盾导致重复拉人或双扣冷却）。
- **游戏绝对时刻计冷却**：
  - 定义绝对时刻 `total_mins = day * 1440 + time_mins`。
  - 冷却按「下次可触发的绝对时刻 `next_eligible_total_mins`」记录，**不按回合数记冷却**；每日触发上限按游戏内 `day` 计数。
  - 三档默认节奏（可经由 Phase 2 的 1000 回合模拟微调并同步更新本节）：
    - **低**：冷却 `360` 分钟（6 游戏小时），每日上限 `1` 次；
    - **中（默认）**：冷却 `180` 分钟（3 游戏小时），每日上限 `2` 次；
    - **高**：冷却 `90` 分钟（1.5 游戏小时），每日上限 `3` 次。
- **独立状态持久化与读档时间裁剪**：
  - 所有导演运行时状态（按世界指纹分槽的冷却时刻、事件记录、近 10 次出场表、活跃临时来访账本）一律存于 `user://mods/gensokyo_director_state.json`，**绝不向原版 `GameState` 存档写入任何自定义键**。
  - **换世界才全清**：世界指纹变更（换档 / 新开档 / `character_created` 变化）时，`_world_epoch += 1`，清空上一档临时在场并切换槽位。
  - **同世界读档按 `(total_mins, hist_len)` 裁剪**：每条触发/冷却记录均保存当时的 `total_mins` 与 `hist_len = recent_history.size()`。检测到同世界读档回退时，**自动作废所有满足 `record.total_mins > cur_total_mins` 或 `record.hist_len > cur_hist_len` 的未来记录**，保留早于当前时刻的历史记录（既防未来冷却锁死当前，又防通过读档重置每日次数，且覆盖同分钟内 SL）。
  - **坏文件自愈**：状态文件或自定义 JSON 缺失/损坏/格式非法时，静默重建空状态或回退内置保底卡并写本地排查日志，绝不报错卡死游戏。
- **存档原生确定性种子（防 SL + 防 0 分钟回合撞车）**：
  - 每回合独立 `RandomNumberGenerator` 种子仅由存档原生字段生成：`hash(world_fingerprint + "|" + str(day) + "|" + str(time_mins) + "|" + str(recent_history.size()))`，严禁依赖导演自记回合号。

### 2.4 「绝不打扰」保守退让红线（踩任一条立刻跳过，不拉人、不扣冷却）

1. `GameState.character_created == false`；
2. `ai_data.get("narrative", "")` 为空或命中拒答特征；
3. `ai_data.get("trigger_danmaku") != null`（弹幕战）；
4. `ai_data.get("ending_and_special_triggers")` 中 `is_game_over` / `trigger_ending` / `trigger_special_scene` 任一激活；
5. `ai_data.get("family_updates", {}).get("reproductive_intimacy", false) == true` 或当前地点命中私室/卧室关键词；
6. 当前在场人数 `GameState.active_portraits.size() >= 3`；
7. 本回合刚发生移动（`force_move_to` / `voluntary_move_to` 非空或地点变更，此时先执行临时在场精准清理再跳过触发）或刚切档/读档；
8. 读取 `GameState` 关键字段出现缺失或异常。

### 2.5 提示词、UI 与本地排查日志约束

- **提示词增量**：每次注入严格控制在 **200~500 字**；正文绝不弹系统播报。若事件涉及约定/邀约，备注中明确提示 AI：「若形成了具体约定，请在回复 JSON 的 `state_and_memory_updates.add_memory_hooks` 中记录一条」。
- **右侧收纳极简面板**：仅挂载 `RightPanel`（根用 `Panel + clip_contents`，禁 `PanelContainer`），含 4 项控件：① 总开关；② 频率档位（低/中/高）；③ 今日次数与下次可触发时刻只读显示；④「立即清空临时在场角色」紧急按钮。配置走 `OPT_META` 读写 `user://mods/gensokyo_director_config.json` 并同步 `root.set_meta("_gensokyo_director_cfg")`。
- **暂停与隐藏分开**：面板总开关只暂停回合钩子，不隐藏面板或禁用紧急清场；只有 F12 禁用或 `set_external_hide_ui(true)` 隐藏面板。F12 禁用时不执行配置更新或紧急清场。`get_ui_snapshot()` 不改任何状态；`enabled` 是用户开关，`f12_enabled` 是框架开关，`hidden_by_framework` 是外部隐藏标记。
- **本地排查日志**：写入 `user://mods/gensokyo_director_debug.log`（含大小上限轮转），记录每回合触发/跳过原因、红线命中项、通道抽签、Top-3 候选打分与衰减明细。

---

## 3. 核心算法规格（纯函数独立模块 `director_engine.gd`，零引擎依赖）

### **口径优先级**：本 `SPEC.md` 优先级高于 `research/algorithm_research.md`；`events.json` 单卡冷却字段统一使用 `cooldown_mins`（绝对游戏分钟），彻底废弃 `cooldown_turns`、Weibull 曲线与 IAUS 补偿公式。

### 3.1 事件与选人管线

1. **硬排除（权重置 0）**：`GameState.played_canon_id`、`GameState.companion_ids`、`GameState.active_portraits` 已在场角色、尚在游戏绝对时刻冷却中的角色/事件、事件卡明面显式禁用条件未满足者。
2. **单池统一加权（取消「三通道死比例大骰子」）**：所有通过硬门控的 `(事件卡, 角色)` 组合进入同一个抽签池统一算权重；默认事件卡全开放（`need_met` 等限制须显式写在卡明面），`affection`（可正可负）只影响权重与导演备注语气。
3. **连续熟悉度（不分硬档）**：基于 `GameState.char_episodic_memos[cid]`（及实测确认后可并入 `char_deep_events[cid]`）计算连续熟悉度 $F \in [0, 1]$，熟悉度权重系数为连续缩放（例如 $0.3 + 0.7 \cdot F$），使生面孔、一面之缘与老熟人平滑过渡。具体饱和函数形式（指数饱和 vs Michaelis-Menten 双曲线）及参数在 Phase 2 施工前基于本机真实存档分布对比标定。
4. **生面孔总份额等比封顶 (`stranger_cap`)**：计算全部生面孔（不在 `GameState.met_characters` 且不在 `first_met_day` 内）候选权重总和；若超过熟人候选权重总和的 `stranger_cap`（默认 `0.30`），则对全部生面孔等比缩放至该上限（保留个体间差异）；若当前无任何可抽熟人，则不缩放。
5. **留白选项 (`idle_share`)**：池内加入「什么都不发生」留白候选项，权重 = 其余有效候选项总权重 $\times \frac{\text{idle\_share}}{1 - \text{idle\_share}}$（默认 `idle_share = 0.15`）；`stranger_cap` 与 `idle_share` 均写入 `events.json` 的 `defaults` 允许玩家自定义。
6. **导演备注的三档措辞分流**：`生面孔`（不在 `met_characters` 且不在 `first_met_day`）、`一面之缘`（在 `met_characters`/`first_met_day` 但 `affection == 0` 且无备忘与深度事件）、`熟人`（有实质交集，含负好感如 `-14`）**仅用于决定导演备注的说话分寸**，不再用于切分抽签池。
7. **memory_hooks 约定/待办原则（待本机存档标定）**：数据源明确为 `GameState.memory_hooks`（只读；缺失、非数组或为空时安全按 `0` 兜底；仅用于加权、不靠单条文本强触发；匹配时须防范东方单字角色名误伤）。**具体文本匹配规则、检索窗口与加分上限须在 Phase 2 施工前基于本机真实存档样本标定**，未标定前默认返回 `0`。
8. **防霸屏衰减与连庄惩罚**：硬禁闭冷却按绝对时刻（或近 2 次事件内禁出）+ 随间隔平滑恢复 + 最近 10 次出场每出现 $k$ 次乘 $0.65^k$。
9. 双 JSON 驱动：`user://mods/gensokyo_director_events.json`（统一使用 `cooldown_mins`，含 defaults 继承、显著性裁剪 $\Delta = 10$、CK3 顺序调权与 [0, 1000] 钳位）与 `user://mods/gensokyo_director_characters.json`（只写例外 + 内置原作标签默认倍率表 + 兜底 `×1.0`），坏文件自动回退内置保底卡。

### 3.2 线性留场与自然告辞模型（含除零保护）

- **停留预算**（单位：回合数，由三方共同决定）： $$\text{预算} = \text{clamp}(\text{事件基础回合} \times \text{性格标签倍率} \times \text{关系倍率},\ 2,\ 8)$$
  - 事件基础回合示例：催办 `2`、采访 `3`、串门 `5`、拉去宴会 `1`；
  - 性格倍率示例：爱热闹 `×1.5`、忙碌/正事 `×0.7`、其余默认 `×1.0`；
  - 关系倍率：熟人 `×1.3`、初见 `×0.7`、普通 `×1.0`。
- **告辞概率判定**：
  - 前 `2` 回合（`已待回合 <= 2`）：告辞概率 = `0.0`；
  - **除零保护**：若 `预算 <= 2` 或 `已待回合 >= 预算`，保护期结束后（`已待回合 >= 3`）直接 `告辞概率 = 1.0`；
  - 其余情况：`告辞概率 = clamp((已待回合 - 2.0) / (预算 - 2.0), 0.0, 1.0)`。
- **告辞动作**：命中告辞时，下回合 `PB_TURN` 备注请 AI 写她找理由告辞；结算后将其从 `ScheduleManager.scene_presence_overrides`（仅限导演账本内角色）和 `_director_visitors` 移除。**主角换地图时不算概率，直接清场。**

---

## 4. 三阶段工程实现与两轮实机验收门控

代码仍按 Phase 1 → Phase 2 → Phase 3 严格分阶段切片实现与单测提交；为兼顾工程稳妥与操作省心，**本人全程仅进游戏进行 2 轮实机核验**：

- **Phase 1 离线测试全绿后直接顺延写 Phase 2**：Phase 1 跑通底盘离线单测后不打断进游戏，直接推进 Phase 2 完成真实存档标定与 1000 回合模拟，之后统一切入进行**第 1 轮实机验收**。
- **Phase 3 完成面板与打包盲审后进行第 2 轮成品验收**：补全极简面板并构建最终 `.pck`，独立盲审 PASS 后由本人进行**第 2 轮实机验收**并交付回执。
- **离线测试环境硬要求**：GDScript 语法检查、单测与 1000 回合离线模拟**必须使用与游戏一致的 Godot 4.7.2 官方便携 `*_console.exe --headless --script` 真跑**（严禁用 Python 镜像脚本冒充 `.gd` 单测；若云端无 Godot 4.7.2 环境，离线真测必须交由本机 Agent 执行）。
- **隐藏测试开关**：在导演本地配置中提供 `debug_force_next`（默认 `false`，不放入 UI），开启后下一个合法时段必触发（可指定事件卡），用于实机快速验证。

### 4.1 Phase 1 & Phase 2：底盘、算法引擎与第 1 轮实机验收

- **Phase 1 施工内容**：总线 v2 模式 A 挂载、F12 禁用零注入（`is_mod_disabled`）、双结算令牌幂等、绝对时刻冷却与按 `(total_mins, hist_len)` 读档裁剪、独立状态文件与坏文件自愈、红线全拦截、`try_sync_npc_arrival` 拉人、换地图精准清理与反惯性提示、排查日志、内置 2 张测试卡、预置紧急清空临时在场按钮。
- **Phase 2 施工内容**：读取本机真实存档标定熟悉度与 `memory_hooks` 匹配加分参数；实现纯函数模块 `director_engine.gd`（三通道分流、三档分界、全开放与分流、反向衰减连庄惩罚、存档原生种子、线性告辞含除零保护）；双 JSON 加载与回退保底卡；Godot 4.7.2 无头单测与 1000 回合离线模拟测试全绿。
- **第 1 轮实机验收清单（7 项）**：
  1. `godot.log` 可见导演已接入总线，无导演相关 `Parse Error` 或 `SCRIPT ERROR`；
  2. 强制触发一次「找上门」：角色出场、有立绘（由名单锁对齐）且先开口；
  3. 换地图之后，她从 `scene_presence_overrides` 中消失，其他角色不受影响（紧急清场按钮也可立即清掉）；
  4. 读回更早的存档后，晚于当前 `(total_mins, hist_len)` 的冷却记录全部作废；
  5. F12 关掉导演后，提示词里零导演备注注入；
  6. 修改本地 `events.json` 的一张卡，下次触发时按新内容生效；
  7. 本地排查日志清晰记录每回合打分与跳过原因。

### 4.2 Phase 3：面板收纳、成品打包与第 2 轮成品实机验收

- **Phase 3 施工内容**：补全右侧收纳 `RightPanel` 极简 4 控件（总开关、低/中/高频率档位、今日次数与下次时刻只读显示、立即清空临时在场紧急按钮）；使用仓库打包脚本打出最终 `gensokyo_director.pck`（PCK v4 flags=2）；包体隐私与敏感词扫描；跨模型去叙事独立盲审（v12.1 模板 C，强绑定 `commit:<sha7>` 与 `.pck` 校验值）。
- **第 2 轮成品实机验收**：本人实机核验成品 `.pck` 挂载表现（右侧栏清爽无闪烁、4 控件响应、无痕演出与日志记录）；确认无误后在 `LOG.md` 写入完整模板 B 交付回执并更新 `README.md`。
