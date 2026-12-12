# SPEC.md — gensokyo-director（幻想乡动势 / 随机事件导演 MOD）

- **当前规格版本**：`v1.1-r1`（MOD 发布版本仍为 **v1.1**；双路联合盲审收口修订）
- **定稿日期**：2026-12-12
- **前置门控状态**：`SceneCastSync v3.0` 已完成实机两回合验收并正式收口（2026-12-11），Batch A 可立即启动。
- **遵循流程**：`VibeCoding_Projects/00_VibeCoding_Workflow_Guide_v12.2.md`（风险档位：**L3 高危改动**）
- **技术基线与实证引用**：
  - `AGENTS.md`（v12.2 家法）
  - `research/spike_report.md`（本机引擎/总线/现有 MOD 技术探针）
  - `research/v1_1_preflight.md`（异变接口、约定正则、记忆写入前置验证）
  - `research/v1_1_location_and_roster_probe.md`（46 场地节点/子地点全表、69 角色对账、`ScheduleManager.daily_roam_plan` / `SEASONS` / `active_rumors` 实测）
  - `research/v1_1_formula_benchmark_and_targets.md`（业界公式基准、30 回合/天测试环境与曲线拟合量化验收标准）

---

## 1. 一句话目标与明确非目标

### 核心目标

为《东方幻想乡沙盒》（Godot 4 + 绘卷总线 v2）开发「幻想乡动势 / 随机事件导演」MOD：在不污染原版存档、不触发双结算、不与名单锁/正史守护冲突、不限制高智商模型性格发挥的前提下，通过可拓展卡包、确定性社交加权抽签与三态室内感知，让熟人按人设与社交圈主动上门、生面孔适度破冰、场外动势自然切入，由规则定「谁在什么条件下以何动机出现」，由 AI 自由演绎「怎么演」。

### 明确非目标（MOD v1.1 仍不实现）

1. **不适配手机端**（不做手机单文件限制，严格遵守绘卷总线 v2 规范）。
2. **不做悬浮胶囊**，仅做右侧收纳栏（`RightPanel`）极简面板。
3. **严禁使用 `set_script` / `.remap` 包装 `PromptBuilder` 或任何原版脚本**（绘卷总线 v2 模式 A：有总线只注册钩子）。
4. **不在 v1.1 启用**：异变感知（`is_incident_active` 等）、季节卡片、流言读取（`ScheduleManager.active_rumors`）、亲密行为回合（`reproductive_intimacy`）关系放行开关——以上已通过只读探针核实接口，统一延后至 **MOD v1.2**（原因：控制 v1.1 体积与单回合提示词预算）。
5. **不做**：永琳试药状态机、正文系统弹窗/播报条、事件历史回看列表、游戏内手动刷事件按钮。

---

## 2. 工程与 L3 安全硬红线

### 2.1 绘卷总线 v2 模式 A 接入与 F12 禁用遵从

- 延迟 2 帧获取 `/root/ModManagerUI`，校验 `str(mm.call("get_bus_version")) == "2.0"`；无总线则静默休眠，绝不降级 `set_script`。
- 仅通过总线注册 `register_pb_turn_hook`、`register_pb_sys_hook`（按需）、`register_gs_turn_hook`；`_exit_tree()` 中调用 `unregister_mod_hooks(MOD_ID)` 防热重载残留。
- `PB_TURN` 优先级 **`975`**；`GS_TURN` 拉人优先级 **`1010`**，名单锁 `900` 与正史守护 `950` 先结算。
- **F12 禁用零注入**：每次钩子入口必须检查框架 `is_mod_disabled`（及自身总开关）；禁用态下必须零提示词注入、零拉人、零状态改写。

### 2.2 常规回合不改立绘 + 精准账本清理

- **常规回合不改立绘**：导演在 `GS_TURN` 中**只调用 `ScheduleManager.try_sync_npc_arrival([cid])`** 拉人，并将 `cid` 记入临时来访账本 `_director_visitors`。`PB_TURN` 和 `GS_TURN` 均不修改 `GameState.active_portraits` 或 `main._last_portraits`。下回合由导演备注提示 AI 描写该角色开口并在 `cast_sync_cast` 中列出她，立绘由名单锁 `900` 统一对齐。
- **候选人硬排除**：排除 `GameState.played_canon_id`、`GameState.companion_ids`、当前已在 `GameState.active_portraits` 中的角色，以及 `CardDB.characters` 当前未收录/动态收起的角色（如未进剧情的 `char_th16_*`）。
- **精准退场清理**：换地图、自然告辞结算后、读档/切档或紧急清场时，只逐项删除 `ScheduleManager` / `GameState` 的 `scene_presence_overrides` 中仍属导演账本的条目，**不整表清空，不动他方条目（包括同 `cid` 的接管条目）**。退场后在下 1 次可注入的 `PB_TURN` 附带一句自动过期的反惯性提示，不写入持久记忆。
- **唯一立绘例外**：玩家主动执行 `emergency_clear_visitors()` 时，先释放导演账本及其在场覆盖，再从存在且类型正确的 `GameState.active_portraits` 和 `main._last_portraits` 中逐项删除本次真正清离的导演 `cid`；主场景舞台就绪时调用 `_update_vn_stage()` 立即刷新。
- GS 确认到场不等于已经在剧情中出场。待开场来访在 PB 注入前因换图、读档、红线、拥挤或无法注入而被丢弃时，静默撤回导演覆盖与停留，不补告辞。已出场的分支仍按原规则提示离场；回到开场之前则静默清理。

### 2.3 双结算幂等、退场后空闲回合冷却与读档时间裁剪

- **双结算幂等防重**：`PB_TURN` 每回合生成唯一回合令牌；`GS_TURN` 校验令牌，同令牌二次进入立刻 `return`。
- **全局空闲回合冷却（退场后起算）**：
  - 仍定义绝对时刻 `total_mins = day * 1440 + time_mins`，用于单卡/单角色分钟级冷却、跨天判断与读档裁剪；每日触发上限按游戏内 `day` 计数。
  - **全局冷却按「无导演访客时的空闲回合数」计数**（适配 30 回合/天新节奏）：
    - **低**：`8` 个空闲回合，每日上限 `1` 次；
    - **中（默认）**：`5` 个空闲回合，每日上限 `2` 次；
    - **高**：`3` 个空闲回合，每日上限 `3` 次。
  - **不扣减全局空闲冷却的回合**：① 当前已有导演来访角色在场；② 导演来访角色正在告辞结算的当回合；③ 踩中 §2.4 任一红线被跳过的回合。（即上一位访客退场后才开始数空闲回合；场外动静无访客则下回合起算。）
  - **普通新日**从 `NEW_DAY_IDLE=5` 起算：中/高频醒来即解封，低频先走完 3 个清晨空闲回合。跨午夜访客若今天才退场，今天从退场后的 `0` 起数；主动换图只清理来访，不重置冷却。
  - **单角色/单事件卡冷却**：卡从触发起算，角色从确认到场起算 `180` 游戏分钟。停留计数遇红线冻结；到期后的告辞单占一回合。
- **独立状态持久化与读档裁剪**：
  - 所有导演运行时状态存于 `user://mods/gensokyo_director_state.json`，**绝不向原版 `GameState` 存档写入任何自定义键**。
  - 换世界（`world_fingerprint` 变更）全清；同世界读档或分支回溯时，作废所有 `record.total_mins > cur_total_mins` 或 `record.hist_len > cur_hist_len` 的未来记录。
  - **坏文件自愈**：状态文件或自定义 JSON 缺失/损坏时静默重建或逐卡跳过/回退，绝不报错卡死。
- **存档原生确定性种子**：`hash(world_fingerprint + "|" + str(day) + "|" + str(time_mins) + "|" + str(recent_history.size()))`。
- `day`、`time_mins` 接受整数或有限、值为整数的 JSON 浮点数；校验天数、分钟范围后按整数采样，供种子、日程、账本和面板共用。分数、NaN、无穷或越界时刻不进入结算。

### 2.4 「绝不打扰」保守退让红线（v1.1 瘦身：移除房间硬拦截）

踩中任一条立刻跳过，不拉人、不扣冷却：
1. `GameState.character_created == false`；
2. `ai_data.get("narrative", "")` 为空或命中拒答特征；
3. `ai_data.get("trigger_danmaku") != null`（弹幕战）；
4. `ai_data.get("ending_and_special_triggers")` 中 `is_game_over` / `trigger_ending` / `trigger_special_scene` 任一激活；
5. `ai_data.get("family_updates", {}).get("reproductive_intimacy", false) == true`（**v1.1 仅保留此亲密红线，彻底取消原 `private_scene()` 房间硬拦截**，改为 §3 场景×关系加权与同性洗浴过滤）；
6. 当前在场人数 `GameState.active_portraits.size() >= 3`；
7. 本回合刚发生移动（`force_move_to` / `voluntary_move_to` 非空或地点变更，先执行精准清理再跳过）或刚切档/读档；
8. 读取 `GameState` 关键字段异常。

### 2.5 提示词预算（650 字符）、UI 与排查日志

- **提示词预算放宽至 `650` 字符**：`notes.gd` 单条合并导演备注上限由 v1.0 的 `500` 放宽至 **`650` 字符**，避免叠加入场提示、占位符与 `appointment` 后静默截断 `director_note`。
- **注入顺序**：在 `PB_TURN` 将当前室内态传入 `notes.gd:compose()`；拼接顺序为：`【幻想乡动势·仅本回合】+ 谁先开口与 cast_sync_cast 要求` → `关系措辞` → `室内入场物理事实提示（仅 visitor_arrival 且命中室内时）` → `预约提示（仅 appointment=true）` → `卡面 director_note`（含独立可选占位符）。
- **右侧收纳极简面板**：`RightPanel`（`Panel + clip_contents`）含 4 项控件：① 总开关；② 频率档位（低/中/高）；③ 今日次数与全局剩余空闲回合只读显示；④「立即清空临时在场角色」按钮。
- 下次状态按优先级显示：未建档 `--`、`访客在场`、`已暂停`、`今日已满`、`余 N 回合`、`就绪`。只有真实退场者才追加离场衔接文字。短卡与待告辞提示沿用 200 字下限，不足时补当前场景的叙事提示，不虚构有人已经离开。
- **本地排查日志**：写入 `user://mods/gensokyo_director_debug.log`（含大小轮转），记录触发/跳过原因、红线命中、场景判定、Top-3 候选打分与衰减明细。

---

## 3. 核心算法规格（`director_engine.gd`）

> **定稿口径**：本节系数已冻结。公开版和本地隔离版分别读取 JSON 原值，带 `--engine` 核验；不得通过命令行覆写留白率达标。

### 3.1 两段式抽签架构（CK3 外门门控 + 固定底噪空签 × Utility AI 同量纲对齐）

1. **硬排除（权重置 0）**：
   - `played_canon_id`、`companion_ids`、`active_portraits` 已在场者；
   - `not CardDB.characters.has(cid)` 或 `characters.json` 中 `enabled: false`（默认关闭重复占位 `char_8ais86`、`char_u4xul0`）；
   - 尚在游戏分钟冷却中的角色/事件、`when` 条件（`locations` / `ids` / `need_met` / `any_tags` / `exclude_tags` / `time_slots`）不满足者；
   - **洗浴场景 NPC 同性过滤**：当 `current_sub_spot` 命中洗浴地点（`村中汤屋·大众浴池`、`村中汤屋·贷切私汤`、`私宅汤池`、`山麓秘汤野温泉`）且**场上已有在场 NPC**（`active_portraits` 排除 `played_canon_id`）时，仅保留与在场 NPC 同 `gender` 的候选（`characters.json` 缺省默认 `"female"`，仅 `char_rinnosuke_th06` 设为 `"male"`）。**场上只有主角时，不对主角性别设限。**
2. **基础社交权重（沿用 v1.0 已验证内核）**：
   - 连续熟悉度 $F = \text{memos} / (\text{memos} + \text{half})$；好感乘子 $1 + 0.5 \cdot \text{clamp}(a / 100, -1, 1)$；
   - `memory_hooks` 加分、`weight_modifiers`、`salience` 显著度窗口（$\Delta = 10$）、平滑冷却恢复与最近 10 次连庄衰减（$0.65^k$）。在场景乘子之前，生面孔总权至多为 `(stranger_cap + early_bonus) × max(熟人总权, W_floor)`；`stranger_cap` 默认 `0.30`。
   - **开局破冰仅限公共区**：`scene == "public"` 时 `early_bonus = 1.2 × clamp(1 − n/12, 0, 1)`，`n` 是在册、启用且已相识的人数。熟人达到 12 人或场景为私室、主卧、大众浴池、私汤时，加成为 `0`。
3. **v1.1 新增动态加权项**：
   - **`roam_plan` 顺路加权**：读取运行时 **`ScheduleManager.daily_roam_plan`**（禁止读 `GameState.roam_plan`），仅解析每条记录的 `node`、`start`、`end`（兼容读档 `float` 转 `int`），忽略其余可选键；当 `node == cur_node && start <= time_mins < end` 时，候选权重乘 **`×2.0`**。
   - **场景 × 关系乘子（替代原私室硬拦截）**与**场外同量纲对齐**：
     - 公共区 / 普通室内：`scene_quiet = 1.0`，各关系乘 `×1.0`；
     - **他人私室**：`scene_quiet = 0.5`；房主本人 `×3.0`、主角恋人/配偶 `×1.5`、房主 `close_to` 好友与同 `bind_node` 居民 `×1.0`、无交集外地熟人或生面孔 `×0.05`；`offstage` 乘 `0.5`；
     - **自家主卧（`私宅主卧`）**：`scene_quiet = 0.5`；主角恋人/配偶 `×1.5`、普通熟人 `×0.4`、生面孔 `×0.05`；`offstage` 乘 `0.5`；
     - **大众浴池 / 野温泉**：`scene_quiet = 0.6`；恋人 `×1.0`、熟人 `×0.8`、生面孔 `×0.3`；`offstage` 乘 `0.6`；
     - **贷切私汤 / 私宅汤池**：`scene_quiet = 0.3`；恋人 `×1.5`、熟人 `×0.4`、生面孔 `×0.02`；`offstage` 乘 `0.3`。
4. **外门门控与固定底噪空签 `W_floor`**：
   - 外门先按 $P_{\text{roll}} = (1 - \text{idle\_share}) \times \text{scene\_quiet}$ 决定是否进池（默认 `idle_share = 0.67`）。
   - 进池后加入固定空签 `W_floor=40.0`（`defaults.w_floor` 可配为非负数）。宿主拒绝到场时，重试不再过外门，但保留空签；仅玩家显式开启强制调试时跳过两道门。

### 3.2 三态室内入场判定与精确地点表

仅对 `visitor_arrival` 生效，`offstage` 不注入。判定结果三态：**`indoor`（注入轻提示词） / `outdoor` / `unknown`（后两态均不注入）**。

1. **节点级整体室内兜底（仅 2 个）**：`kourindou`、`scarlet_devil_mansion_interior`（即使 `current_sub_spot` 为 `""` 或 `"主区域"` 仍判 `indoor`）。
2. **精确室内子地点（`current_sub_spot` 命中以下任一项即判 `indoor`）**：
   - **私室类**：`私宅主卧`、`八云紫的方格天顶寝殿`、`蓬莱山辉夜的深闺奥座敷`、`幽幽子的本殿私室`、`蕾米莉亚的馆主私室`、`禁忌地下室`、`巫女后堂起居室`、`铃仙的侍从居室`、`妖梦的侍从居室`、`八云蓝的式神居室`、`咲夜的侍从室`、`美铃的休息室`、`八意永琳的私人书斋与秘药库`、`映姬的彼岸静室`、`地灵殿·觉的书斋`、`地灵殿·恋的房间`（+ 关键词兜底：`私室`/`卧室`/`主卧`/`寝室`/`闺房`/`寝殿`）。
   - **洗浴类**：`村中汤屋·大众浴池`、`村中汤屋·贷切私汤`、`私宅汤池`、`山麓秘汤野温泉`、`村中汤屋`。
   - **借宿/私宅室内**：`永远亭客卿居室`、`白玉楼客卿居室`、`八云古宅客卿房`、`神社偏院厢房`、`红魔馆二楼客房`、`旅笼客房`、`私宅客用厢房`、`私宅偏房`、`私宅厨房`、`私宅茶室与书阁`、`私宅长子房`、`私宅次子房`。
   - **公共室内/店面/居所**：`香霖堂店内`、`寺子屋`、`寺子屋后堂书斋`、`竹叶旅笼(客栈)`、`万屋杂货农具铺`、`鹤屋吴服店(裁缝)`、`雀桥团子茶屋与食堂`、`村口豆腐坊`、`村长宅邸`、`蓬莱药局诊疗室与药膳房`、`白玉楼本殿回廊与厨房`、`艮之境·古宅客堂与膳房`、`橙的遮风旧屋与冬日被炉`、`一楼大厅与厨房`、`地下大图书馆`、`二楼红毯长廊`、`雾雨魔法店`、`玛格特洛依德邸`、`林间空地的奇怪木屋`、`竹林隐居小屋`、`琪露诺的小冰屋`、`废弃洋馆`、`花田深处的洋馆`、`小町的渡口木屋`、`文文的山腰取材室`、`是非曲直厅大殿`、`华扇宫正殿`、`铃奈庵·店内`、`铃奈庵·里间`、`鬼之酒馆`、`地灵殿·大厅`。
3. **室外/未知**：`current_sub_spot` 为 `""` 或 `"主区域"`（且非上述 2 个整体室内节点）、`我的私宅院落`、各类庭院/花海/集市/河原及未收录 MOD 地图 → 不注入。
4. **轻提示词正文**（不限制性格发挥）：
   `此刻在室内，按她的性格与能力自然进场，不要无交代直接站在屋里。`

### 3.3 双 JSON 扩展结构与卡包加载

- **逐卡校验与隔离（`events_report`）**：解析 `events.json` 及卡包时改为逐卡校验，单张卡含未知键或字段非法只跳过该卡并记入排查日志，**绝不因单张卡格式错误导致整份配置作废回退 4 张样卡**。
- **多卡包叠加**：扫描 `user://mods/gensokyo_director_packs/*.json`（按文件名排序加载，同 `id` 覆盖），方便后续主题卡包热插拔。
- **`events.json` 新字段**：
  - `time_slots`（可选字符串数组）：`["morning", "noon", "afternoon", "evening", "night"]` 之一或多个；与 `when.time_slots` 同时存在时取交集，无交集则拒收该卡。晨/午/下午/晚/夜的起点分别为 `06:00 / 11:00 / 14:00 / 17:00 / 21:00`。
  - `variants`（可选数组）：按条件（`time_slots`、`has_agenda`、`has_memo`、`indoor` 等）覆写同卡的 `director_note` 或局部字段；
  - **独立可选占位符**（禁止硬嵌导致空值残句；空值时整句省略）：
    - `{agenda}`：角色近期事务（≤ 30 字，独立防复读队列）；
    - `{last_memo}`：截取最近一条情节备忘前 30 字；
    - `{pending_promise}`：仅匹配 `memory_hooks` 中符合 `(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]` 窄规则的未完成约定。
- **`characters.json` 新字段**：
  - `enabled`（bool，默认 `true`）
  - `gender`（`"female"` / `"male"`，默认 `"female"`）
  - `close_to`（可选 `char_id` 数组）：房主列出对方或对方列出房主，任一方向即算私交；房主社交圈再并入与房主同非空 `bind_node` 的居民，不含房主本人。
  - `agenda`（可选字符串数组，单条 ≤ 30 字）
- 配置中单个角色条目非法只剔除该条覆盖；单角色存档社交数据损坏只排除该人。文档或宿主整表结构损坏仍按文档级错误处理。恋人按本体的单值及名单认定（含配偶），不能用高好感或关系标签代替。

---

## 4. MOD v1.1 分批施工与验收门控

### Batch A：底盘、卡包与曲线拟合（先做、独立验收）

1. **施工内容**：
   - `director_content.gd`：实现 `events_report()` 逐卡校验隔离、多卡包加载、`variants`/`time_slots` 宽松白名单、角色级 `enabled`/`gender`/`close_to`/`agenda` 字段解析；
   - `director_engine.gd` / `director_state.gd`：全局冷却改为**退场后空闲回合计数**（`low=8 / medium=5 / high=3`），面板同步只读显示；
   - `gensokyo_director_card_tester.py`：升级至 v1.1（30 回合/天、15% 红线、`early/mid/late` 预设、5 场景评估、`roam_plan`、CK3 `W_floor` 极端空池测试、650 字预算校验、空占位符残句检查、反白噪音缺具体物件/目的预警），**并按 `research/v1_1_formula_benchmark_and_targets.md` 完成曲线拟合标定**。
2. **Batch A 验收标准**：
   - Godot 4.7.2 无头单测全绿；
   - `card_tester.py` 双版原值各过六组 70 项。中期公共区落点：中频首/次签第 `3~6 / 15~20` 回合，低频首签第 `6~10` 回合；高频公共区间隔 `6~8` 回合按「退场（场外卡为触发）→下一次到场/触发」算。另以中期混合作息评判 high 日均 `2.3~2.6` 次，不缩短停留；两种路线不能互换。
   - 故意塞入 1 张带未知键的坏卡进 `events.json`，其余好卡仍正常加载、`events_report()` 精准报出坏卡 ID。

### Batch B：内容引擎、室内三态与 69 人配置完善（Batch A 通过后施工）

1. **施工内容**：
   - `director_engine.gd` / `director_world.gd`：落地 CK3 两段式 + `W_floor`、场景×关系乘子、洗浴同性过滤、`ScheduleManager.daily_roam_plan` 顺路加权、`close_to` 好友圈、三态室内判定、R5 瘦身（移除 `private_scene()` 硬拦截）、`CardDB.characters` 动态在册校验；
   - `notes.gd`：备注上限放宽至 `650` 字符，按序拼装室内入场轻提示词（仅 `visitor_arrival`）与独立可选占位符；
   - 完善 `characters.json`（禁用 `char_8ais86`/`char_u4xul0`、标出 `char_rinnosuke_th06` 为 `male`、为原版 37 人与核心 MOD 角色补充 `close_to` 与 ≤ 30 字 `agenda`）及 `events.json`（按反白噪音写卡规范重构空洞旧卡，补充 `variants` 与 `time_slots`）。
2. **Batch B 验收标准**：
   - Godot 4.7.2 无头单测覆盖：他人私室（房主/`close_to`/同节点 vs 外地）、自家主卧、大众浴池与贷切私汤（有女 NPC 过滤男性 / 仅主角不过滤）、`daily_roam_plan` 浮点分钟兼容、空占位符不产生残句、650 字截断边界；
   - 打包构建 `gensokyo_director.pck` + 隐私扫描 + L3 跨模型盲审 PASS；
   - 本人进游戏实机核验（1 轮综合验收：室内进场提示、他人私室不乱入外人、洗浴同性过滤、退场后 5 回合呼吸感）。

---

## 5. MOD v1.2 规划备忘（接口已探明）

1. 异变感知（`is_incident_active`、`get_incident_stage`、`get_incident_data`）；
2. 季节公式：`GameState.SEASONS[int((day - 1) / 30) % 4]`（`["盛夏", "深秋", "寒冬", "早春"]`）；
3. 流言只读：`ScheduleManager.active_rumors`（非 `GameState.rumors`）；
4. 可选开关：`allow_intimacy_visitor`（默认 `false`，允许玩家自选是否在亲密回合放行伴侣）。
