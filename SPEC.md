# SPEC.md — gensokyo-director（幻想乡动势 / 随机事件导演 MOD）

- **规格版本**：`v1.0`（已定稿）
- **定稿日期**：2026-12-09
- **遵循流程**：`VibeCoding_Projects/00_VibeCoding_Workflow_Guide_v12.1.md`（风险档位：**L3 高危改动**）
- **技术基线与实证引用**：
  - `AGENTS.md`（v12.1 开机 6 条家法）
  - `research/spike_report.md`（本机引擎/总线/现有 MOD 技术探针硬结论）
  - `research/algorithm_research.md`（成熟游戏导演与社交选人算法调研）
  - `research/four_mods_reference_audit.md`（4 个社区参考 MOD 解包实证）

---

## 1. 一句话目标与明确非目标

### 核心目标

为《东方幻想乡沙盒》（Godot 4 + 绘卷总线 v2）开发「幻想乡动势 / 随机事件导演」MOD：在不污染原版存档、不触发双结算、不与名单锁/正史守护冲突、不破坏正文沉浸感的前提下，通过本地可自定义双 JSON 与确定性加权算法，让熟人按人设与关系主动上门、生面孔偶尔破冰偶遇、场外动势自然切入，由规则定「发生什么」、AI 演「怎么演」。

### 明确非目标（v1.0 严禁擅自实现）

1. **不适配手机端**（不做手机单文件限制，但仍严格遵守绘卷总线 v2 规范）。
2. **不做悬浮胶囊**，仅做右侧收纳栏（`RightPanel`）极简面板。
3. **不复用原版 `proactive_visitor` / `proactive_conf_*`**，**严禁使用 `set_script` / `.remap` 包装 `PromptBuilder` 或任何原版脚本**（绘卷总线 v2 模式 A 规定：有总线只注册钩子）。
4. **不写入未实测的引擎底层扩展接口**：`spawn_rumor`、`set_temp_mood` 推迟至 v1.1（注：通过导演备注引导 AI 原生填写 `add_memory_hooks` 纳入 v1.0）。
5. **不做**：永琳试药状态机、夜访私室、小报复好感硬改、聊天正文系统弹窗/播报条、事件历史回看列表、游戏内手动刷事件按钮、IAUS 多维补偿公式（当前维度 < 4 无需引入）。

---

## 2. 工程与 L3 安全硬红线

### 2.1 绘卷总线 v2 模式 A 接入与 F12 禁用遵从

- 延迟 2 帧获取 `/root/ModManagerUI`，校验 `str(mm.call("get_bus_version")) == "2.0"`；无总线则静默休眠，绝不降级 `set_script`。
- 仅通过总线注册 `register_pb_turn_hook`、`register_pb_sys_hook`（按需）、`register_gs_turn_hook`；`_exit_tree()` 中调用 `unregister_mod_hooks(MOD_ID)` 防热重载残留。
- `GS_TURN` 拉人优先级设为 **`960~990`**（高于名单锁 `900` 与正史守护 `950`，避开 `DirectorModeFW` 的 `9999`）。
- **F12 禁用零注入**：每次钩子入口必须检查框架 `is_mod_disabled`（及自身总开关）；禁用态下必须零提示词注入、零拉人、零状态改写。

### 2.2 导演不碰立绘 + 精准账本清理（防「鬼跟人」与防误删）

- **拉人到场（不碰 `active_portraits`）**：导演在 `GS_TURN` 中**只调用 `ScheduleManager.try_sync_npc_arrival([cid])`**，并将 `cid` 记入导演自维护的临时来访账本 `_director_visitors`；**严禁直接手写 `GameState.active_portraits` 或 `main._last_portraits`**（避免双结算下与名单锁 `900` 轮流改立绘）。下回合由 `PB_TURN` 导演备注提示 AI 描写该角色开口并在 `cast_sync_cast` 中列出她，立绘由名单锁统一对齐。
- **候选人硬排除**：排除 `GameState.played_canon_id`（玩家自身扮演的原著角色）、`GameState.companion_ids`（已在同行角色）、当前已在 `GameState.active_portraits` 中的角色。
- **精准退场清理**：换地图、自然告辞结算后、读档/切档、或玩家点击「一键清空临时在场」时，必须把 `_director_visitors` 账本里的角色从 `ScheduleManager.scene_presence_overrides` 中逐个删除（先检查属性存在性再 `erase(cid)`），**绝不整表 `.clear()`，绝不动别的 MOD 或 AI 自己拉进来的角色**；清理后在下 1 回合 `PB_TURN` 附带一句自动过期的退场反惯性提示（如「{char_name} 刚刚已告辞离开当前地点」），对抗 AI 对话惯性且绝不写入持久记忆。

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
- **本地排查日志**：写入 `user://mods/gensokyo_director_debug.log`（含大小上限轮转），记录每回合触发/跳过原因、红线命中项、通道抽签、Top-3 候选打分与衰减明细。

---

## 3. 核心算法规格（纯函数独立模块 `director_engine.gd`，零引擎依赖）

### 3.1 事件与选人管线

1. **顶层三通道分流**：熟人上门（默认权 `65`，池内有待办/约定 Hook 每条 `+15` 封顶 `+30`）/ 生面孔偶遇（默认权 `20`，抽中自动注入 `first_meet = true`）/ 留白空池（默认权 `15`）。
2. **熟人打分与防霸屏衰减**：
   - 熟悉度饱和：$F_i = 1 - e^{-0.25 n_i}$；好感取 `GameState.affection`（`0~100`）按事件类型分流。
   - 反向近期衰减 + 连庄惩罚：硬禁闭冷却按绝对时刻（或近 2 次事件内禁出）+ 随间隔平滑恢复 + 最近 10 次出场每出现 $k$ 次乘 $0.65^k$。
3. **事件卡筛选与双 JSON**：
   - 支持 `user://mods/gensokyo_director_events.json`（含 `defaults` 继承、显著性裁剪 $\Delta = 10$、CK3 顺序 `add`/`factor` 修正与 `[0, 1000]` 钳位；默认提供 4~6 张覆盖主动来访与场外动静的卡，坏文件自动回退内置保底卡）。
   - 角色人设采用「内置原作标签默认倍率表 + `user://mods/gensokyo_director_characters.json` 只写少数例外 + 兜底 `×1.0`」，无需手填 60+ 角色。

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

## 4. 三阶段硬门控施工计划（上一阶段未过关，严禁进入下一阶段）

### Phase 1：最小安全底盘（验证钩子、隔离、拉人与清理）

- **本阶段做**：
  1. 总线 v2 模式 A 挂载、`F12` 禁用零注入（`is_mod_disabled`）、双结算令牌幂等、游戏绝对时刻冷却与按 `(total_mins, hist_len)` 读档裁剪、独立状态文件与坏文件自愈。
  2. 全部「绝不打扰」红线拦截、`try_sync_npc_arrival` 拉人（不碰立绘）、换地图按账本清理 `scene_presence_overrides` 与退场反惯性提示、本地排查日志。
  3. 仅用 **2 张内置测试卡**（1 张固定拉人 + 1 张场外动静含 `add_memory_hooks` 引导）跑通闭环。
  4. **提前提供最简「一键清空临时在场」紧急按钮**（放右侧栏或 F12 抽屉），方便实机排错。
- **本阶段砍掉**：不做三通道加权选人算法、不做外置双 JSON 读取、不做线性告辞概率、不做完整 4 控件 UI。
- **过关标准**：
  - 机器单测全绿（双结算幂等、同世界读档裁剪、跨世界清零、红线 6 场景全拦、坏状态自愈、禁用零注入）；
  - 实机核验通过：确认仅靠 `try_sync_npc_arrival` + 下回合备注可由名单锁稳定对齐立绘、换地图人立刻退场不鬼跟人、紧急清场按钮生效、F12 禁用后零注入。

### Phase 2：核心算法引擎 + 双 JSON 自定义 + 1000 回合模拟与实机核验

- **本阶段做**：
  1. 实现零引擎依赖纯函数模块 `director_engine.gd`（三通道分流、反向近期衰减与连庄惩罚、显著性裁剪与 CK3 顺序调权、存档原生种子、线性告辞模型含除零保护）。
  2. 实现外置双 JSON 加载（`events.json` 含 4~6 张正式默认卡 + `characters.json` 例外配置 + 内置标签倍率表），删/写坏自动回退内置保底卡。
- **本阶段砍掉**：不做完整 UI 精修与正式 `.pck` 外发打包。
- **过关标准**：
  - 纯函数单测全绿（含 `预算 <= 2` 除零边界、0 分钟回合种子防撞车、同分钟读档裁剪、坏 JSON 回退）；
  - **1000 回合离线模拟测试全绿**（8 熟人 + 30 生面孔、混合每回合 5~30 分钟耗时）：断言无 `NaN`/负权重/越界、无硬冷却内连庄，并输出**每游戏日平均触发次数**与熟人/生面孔占比供校准；
  - **实机核验通过**：手改 `events.json` 进游戏真生效、本地排查日志清晰记录每回合打分与衰减、自然告辞后人从 `scene_presence_overrides` 干净移除。

### Phase 3：右侧极简 4 控件面板 + L3 成品 `.pck` 打包与独立盲审

- **本阶段做**：
  1. 补全右侧收纳 `RightPanel` 4 控件（总开关、低/中/高频率档位、今日次数与下次可触发时刻只读显示、一键清空临时在场按钮）。
  2. 使用仓库打包工具构建最终 `.pck`（PCK v4 flags=2），执行最终包体隐私扫描、跨模型去叙事独立盲审（v12.1 模板 C）与实机 4 项肉眼验收。
- **过关标准**：
  - 成品 `.pck` 实机 4 项肉眼核验全过（右侧栏清爽无闪烁、无痕演出 + 日志可查、换地图与紧急清场零鬼跟人、手改 `events.json` 真生效）；
  - 独立盲审 PASS（强绑定精确 `commit:<sha7>` 与 `.pck` 校验值，审后改一行即作废）；
  - `LOG.md` 随 Diff 写入完整「模板 B 交付回执」并获本人批准后更新 `README.md`。
