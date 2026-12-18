# gensokyo-director v1.5 Stage 1：临时出行接口与当前子房间格式终局只读探针

status: PARTIAL

- 隔离门禁：真实存档 SHA256 前后不一致（外部同步替换，非探针写入）；详见“隔离与隐私自查”。
- 探针日期：2026-12-18
- 唯一正式输出：本文件 `research/v1_5_stage1_trip_and_subspot_probe.md`
- 探针工作目录：`research/_local_refs/pt201_probe_20261218/trip_subspot_20261218/`（git 忽略区，所有临时脚本、隔离 APPDATA、探针输出均在此）
- 输入基线：`research/v1_5_STAGE1_PROBLEM_DOSSIER.md`、`research/v1_5_stage1_pt201_live_probe.md`、`research/v1_5_stage1_gap_closure_probe.md`、`research/v1_5_stage1_runtime_probe.md`

## 输入校验

| 输入 | 结果 |
| :--- | :--- |
| 既有隔离探针环境 `research/_local_refs/pt201_probe_20261218/` | 存在且可用 |
| 隔离主包只读副本（游戏 exe 副本 + 主 `.pck`） | 存在，已用于无头启动；未写入 |
| Godot 4.7.2 官方 console 版 | 存在，`--version` 返回 `4.7.2.stable.official.ed1daf0bf` |
| 真实 `<save_slot>` 隔离副本 | 存在；探针开始时 SHA256 前缀 `8A5C3C71`、后缀 `3567DF`，与当时的真实存档逐字节一致；所有本次新建用例副本均为此值 |
| 已解包 MOD 只读目录 | 存在（静海离宫、任意位置私宅、TH16、风神录、THWikiAtlas 等） |
| 前序三份基线报告 | 全部存在，且与云端镜像 SHA256 一致 |
| 结论 | 未触发 BLOCKED |

## 隔离与隐私自查（交付前置）

### 1. 隔离完整性

- 全部无头运行使用独立 `APPDATA`（每次用例一个全新隔离目录），只调用 `GameState.load_from_slot(0)` 读取真实存档副本；**全程未调用 `save_to_slot`**。
- **真实存档 SHA256 门禁：未通过（外部同步替换，非探针写入）。**
  - 探针开始快照：`8A5C3C71…3567DF`；本次所有新建 `iso_*` 用例副本均为此值，彼此一致。
  - 探针结束实测：`8A5C3C71893ED2443D9A5F5A88A8CBFC2B2D022CBD455E76B34C3476AA3567DF`；当前真实文件大小仍 826,768 字节，mtime 仍 `2026-12-18 01:34:54`。
  - 既有 `pt201_probe_20261218/iso_appdata/...` 副本也变为 `DC5A…`；本次新建的隔离副本全部保持 `8A5C…`。
  - 探针全程只读真实存档，未运行真实游戏进程；该变化与探针无关，疑似外部同步工具覆盖（同目录 `sync.ffs_db` mtime 16:35）。
  - 新旧存档关键状态字段一致：`day=6`、`time_mins=1020`、`current_node=hakurei_shrine`、`current_sub_spot=神社偏院厢房`、`met_n=31`、`roam_plan_n=20`、`future_n=0`、`custom_room_keys=1`。机制结论不受该外部替换影响；但按任务书红线，此门禁**不写成通过**。
- 真实 `mods/` 目录 42 个文件，最大 mtime 仍为 `2026-12-18 11:43:14`（早于本次探针开始），运行后无新增、无改动。
- 真实游戏运行目录与 `mods/` 下均无 `extract/` 残留；本次未运行真实游戏进程。
- 探针目录被 `.gitignore` 的 `research/_local_*` 覆盖，`git status` 不显示。

### 2. 隐私脱敏

- 本文件不含盘符绝对路径、本机账户名、API Key/Token。
- 不含任何存档剧情正文、角色日记、对话原文或玩家隐私描述；只保留方法签名、键名、类型、枚举、`cid`/`node_id`、时间窗与计数。
- 长字符串一律 `<str len=N>`；`apply_story_schedule_change` 返回文案里的玩家名以 `<player>` 替代，仅保留文案长度与时间窗。
- 地点名/房间名（如“博丽神社”“神社偏院厢房”“私宅主卧”“静海离宫内殿”）属于空间标识，不是剧情文本，按探针需要保留。

### 3. 原始事实核验

- 所有结论均对应具体方法签名与实测前后对照；未反编译、未猜测补全。
- 无法在隔离环境证实的事项统一标 `未验证`，不写成“应该”“大概”。

---

## 结论总表

| # | 探项 | 一句话实锤 | 三态 |
| :--- | :--- | :--- | :--- |
| 1 | `add_future_roam_trip` 签名 | `(cid: String, target_day: int, trip: Dictionary, append_mode: bool) -> Nil`；无返回值反馈 | 已验证可用 |
| 2 | `apply_story_schedule_change` 签名 | `(raw_change: Variant) -> String`；接受 Dictionary 或 Array[Dictionary]，返回中文确认/取消文案 | 已验证可用 |
| 3 | `conclude_active_trip_on_departure` 签名 | `(cid: String) -> Nil` | 已验证可用 |
| 4 | 同日放行有效性 | 真实存档第 6 日 17:00、玩家在 `hakurei_shrine`；3 名非漫游池角色经 `add_future_roam_trip(..., 当日, ...)` 后均 `get_npc_node=hakurei_shrine`、`try_sync_npc_arrival` 返回 1 人、`sm_has=true`；`can_npc_visit_player_here` 仍为 false | 已验证可用 |
| 5 | 次日放行有效性 | `future_roam_plans["7"][cid]` 存次日行程；第 7 日 `roll_daily_schedules(7)` 消费后目标行生效、当场放行 | 已验证可用 |
| 6 | 跨天清理 | 第 8 日 `roll_daily_schedules(8)` 后目标行程 sentinel 计数 0、`future_roam_plans` 空、计划结构 0 畸形；对照无注入同样出现 `char_yukari_th07` 第 8 日原生在神社，排除本次残留 | 已验证可用 |
| 7 | 其他角色/绑定/池污染 | 调用瞬间其余角色 `daily_roam_plan` 条目逐键 JSON 对比 0 差异；`CardDB.characters[cid].bind_node` 与 `ROAM_POOLS` 常量均未变 | 已验证可用 |
| 8 | `append_mode=true` 的原生日程保护 | 目标原生日程行保留，新行程行追加；重叠时段原生行优先（`char_remilia_th06` 在 1170–1410 分仍回 `kourindou`） | 已验证可用 |
| 9 | `append_mode=false` 的副作用 | 目标当日整段日程被替换（原生 `kourindou 1170–1410` 行消失），其他角色不受影响；单行目标实测，多行目标未单测 | 已验证可用（副作用事实） |
| 10 | `conclude` 的可逆边界 | 普通行程行被截断为 `end=当前分钟-1` 并标 `concluded=true`；因到达判定有约 ±60 分钟宽限，目标在 `now+59` 分内仍可被 `try` 放行，之后恢复原生行 | 已验证可用（实测边界） |
| 11 | `conclude` 对故事行的边界 | `apply_story_schedule_change` 的故事行有独立故事日程层；`conclude` 只改可见行，**不会终止**故事层（原窗口结束前仍放行）；要终止须用 `action="cancel"` | 已验证可用 |
| 12 | 畸形行程的安全门禁 | `add_future_roam_trip` 对 `trip` 字典零校验：缺 `node/start/end` 会原样写入并在跨天时生成畸形行/空节点；字符串数字也被接受 | 已验证可用（负面事实） |
| 13 | `GameState.roam_plan` 运行期存在性 | `GameState` 属性表无 `roam_plan`，`gs.get("roam_plan")` 返回 Nil；该键只存在于存档 JSON，运行期真源是 `ScheduleManager.daily_roam_plan`/`future_roam_plans` | 确认不存在（运行期属性） |
| 14 | `future_roam_plans` 键类型 | 顶层日键为 **String**（如 `"7"`），不是 int；`get(7)` 取不到 | 已验证可用 |
| 15 | `current_sub_spot` 主区域形态 | 主区域存空串 `""`；UI 标签“主区域”经 `resolve_sub_spot_name` 解析为空串 | 已验证可用 |
| 16 | `current_sub_spot` 本体室内形态 | 真实存档为 `神社偏院厢房`（6 个汉字）；本体私宅在 `house_level=3` 时额外返回 9 个中文房间名（含 `私宅主卧`/`私宅汤池` 等） | 已验证可用 |
| 17 | `current_sub_spot` 第三方形态 | 静海离宫 MOD 写入 `静海离宫内殿`（中文）；任意位置私宅 MOD 源码使用中文房间名（`私宅主卧` 等） | 已验证可用（静海离宫运行期赋值；私宅为源码只读） |
| 18 | 宿主通用中文名反查 | 本体中文子房间可用 `find_owner_node_for_sub_spot`/`resolve_node_id` 回到所属节点；`get_parent_sub_spot` 可回到父房间 | 已验证可用（本体） |
| 19 | 第三方子房间的通用枚举 | 静海离宫即使补 `known_locations`，`get_valid_sub_spots_for_node("junko_palace")` 仍只有 `[主区域]`；`get_current_spots()` 为空 | 已验证可用（负面事实） |
| 20 | 英文键 → 中文显示名 | 对本体与 MOD 的所有测试英文键，`resolve_sub_spot_name`/`resolve_sub_spot_for_node` 均返回 `__NOOP__`；宿主无通用映射 | 确认不存在（通用接口） |
| 21 | 第三方子房间模糊反查 | `find_owner_node_for_sub_spot`/`resolve_node_id` 对 `静海离宫内殿` 可误判到 `eientei`，对 `静海前庭` 误判到 `scarlet_devil_mansion_gate`；结果不稳定，不可作为隐私判定依据 | 确认不存在（可靠性） |
| 22 | 任意位置私宅包装层运行期 | `estate_game_state.gd` 在当前隔离宿主解析失败：`move_family_home(String = "")` 与父类 `move_family_home(String, String = default)` 签名不匹配；其热挂载路径无法加载 | 确认不存在（隔离宿主可加载性）；真实进程未验证 |
| 23 | `get_valid_sub_spots_for_node` 的语义 | 它是 UI 动作/房间混合列表（含“与巫女搭话交谈”“查看拜殿与赛钱箱”“村口委托告示栏”），不是纯房间表；本体私宅房间在 `house_level=3` 才出现 | 已验证可用（负面语义） |

---

## §1 探针方法与口径

### 1.1 运行方式

- 使用 Godot 4.7.2 官方 console 版，`--headless --main-pack <隔离主包> --script <探针.gd>` 启动；每次用例设置全新隔离 `APPDATA`，把真实 `<save_slot>` 只读复制到隔离 `user://`。
- 探针统一在 `SceneTree._process` 第 40 帧后执行，等待 `CardDB`/`GameState`/`ScheduleManager` 三个 autoload 完成初始化。
- 每次用例前 `GameState.load_from_slot(0)` 重新载入真实存档副本，并清空 `ScheduleManager.scene_presence_overrides`、`future_roam_plans`、`tomorrow_roam_plan` 等运行期容器，保证单变量。
- 跨天模拟使用 `gs.set("day", N)` + `sm.roll_daily_schedules(N)`；这是宿主公开方法，未调用 `save_to_slot`，不会写真实存档。
- `char_nitori_th09` 的基础 `CardDB` 没有她的角色卡（基础包 37 名角色）；按前序探针同口径，从已解包 MOD 只读 JSON 注入 `cdb.characters["char_nitori_th09"]`（`bind_node=youkai_mountain`），不挂载 MOD 的其它逻辑。

### 1.2 基线场景

| 项 | 值 |
| :--- | :--- |
| 真实存档 | 第 6 日，`time_mins=1020`（17:00），`current_node=hakurei_shrine`，`current_sub_spot=神社偏院厢房`，`met_characters=31`，`daily_roam_plan` 20 键 |
| 出行测试场景 | 第 6 日 17:00，玩家 `hakurei_shrine`，`current_sub_spot=""`（主区域），目的节点 `hakurei_shrine` |
| 对照时间 | 同日 12:00（720）用于验证默认窗口与宽限边界 |
| 样本 | `char_remilia_th06`（本体卡，`bind=scarlet_devil_mansion_interior`）、`char_nitori_th09`（MOD 卡，`bind=youkai_mountain`）、`char_yukari_th07`（本体卡，`bind=mayohiga`） |
| 池成员检查 | 三人均不在 `ROAM_POOLS`（`ROAM_POOLS` 共 24 键） |
| 基线放行 | 三人 `try_sync_npc_arrival([cid])` 在神社均返回 `ret_n=0`、`sm_has=false`；`can_npc_visit_player_here` 均 false |

### 1.3 口径修正

- `GameState.roam_plan` 不是运行期属性。`GameState` 属性表无该键，`gs.get("roam_plan")` 返回 Nil；存档 JSON 里的 `roam_plan` 是落盘键，不能作为运行期对比对象。运行期等价真源是 `ScheduleManager.daily_roam_plan`（当日内存表）与 `ScheduleManager.future_roam_plans`（未来日表）。
- `future_roam_plans` 的顶层日键是 String（如 `"7"`），不是 int；调用方按 `future_roam_plans[str(day)]` 读取，或直接遍历。
- `add_future_roam_trip` 与 `conclude_active_trip_on_departure` 的返回类型反射为 Nil（无返回值），不能用返回值判断成功/失败；只能读副作用。
- `apply_story_schedule_change` 的参数 `raw_change` 反射为 Nil（无类型 Variant），实际接受 Dictionary 或 Array[Dictionary]；非法结构静默返回空串，不报错。

---

## §2 探项 1：精确签名与运行时结构

### 2.1 `ScheduleManager` 方法签名（`get_method_list()` 实测）

| 方法 | 精确签名 | 返回类型 | flags |
| :--- | :--- | :--- | :--- |
| `add_future_roam_trip` | `(cid: String, target_day: int, trip: Dictionary, append_mode: bool)` | Nil | 1 |
| `apply_story_schedule_change` | `(raw_change: Variant)`（反射 arg type=Nil，无类型） | String | 1 |
| `conclude_active_trip_on_departure` | `(cid: String)` | Nil | 1 |
| `try_sync_npc_arrival` | `(raw_arrival: Variant)` | Array | 1 |
| `get_npc_node` | `(char_id: String)` | String | 1 |
| `can_npc_visit_player_here` | `(cid: String)` | bool | 1 |
| `roll_daily_schedules` | `(cur_day: int)` | Nil | 1 |
| `get_char_scheduled_sub_spot` | `(char_id: String, target_node: String)` | String | 1 |

### 2.2 `GameState` 子地点相关签名（`get_method_list()` 实测）

| 方法 | 精确签名 | 返回类型 |
| :--- | :--- | :--- |
| `get_valid_sub_spots_for_node` | `(node_id: String)` | Array |
| `get_current_spots` | `()` | Array |
| `resolve_sub_spot_name` | `(raw_sub: String)` | String |
| `resolve_sub_spot_for_node` | `(raw_sub: String, target_node: String)` | String |
| `find_owner_node_for_sub_spot` | `(raw_sub: String)` | String |
| `get_parent_sub_spot` | `(cur_spot: String)` | String |
| `get_location_display_name` | `(node_id: String)` | String |
| `resolve_node_id` | `(raw_node: String)` | String |
| `get_sub_spot_action_items` | `()` | Array |
| `get_npc_current_node` | `(char_id: String)` | String |
| `is_char_here` | `(cid: String)` | bool |

### 2.3 属性与容器

| 对象.属性 | 类型 | 基线观测 |
| :--- | :--- | :--- |
| `ScheduleManager.daily_roam_plan` | Dictionary | 20 键；行键可能是 3 键（`start/end/node`）或 8 键（`concluded/end/mvc_day/node/reason/start/sub_spot/suzu_day` 等），两版并存 |
| `ScheduleManager.future_roam_plans` | Dictionary | 基线空 `{}`；add 次日行程后出现 String 日键 `"7"` |
| `ScheduleManager.tomorrow_roam_plan` | Dictionary | 基线空 `{}` |
| `GameState.current_sub_spot` | String | `神社偏院厢房`，长度 6 |
| `GameState.custom_room_bgs` | Dictionary | 1 键 `__estate_visit_marks`（真实存档未放置任意位置私宅） |
| `GameState.roam_plan` | — | **运行期不存在**；属性表无此项，`get` 返回 Nil |

---

## §3 探项 1：同日放行实测

### 3.1 `add_future_roam_trip(..., target_day=当日, ...)`

场景：第 6 日 17:00（1020），玩家 `hakurei_shrine`，`current_sub_spot=""`。行程字典使用完整行：

```gdscript
{"node":"hakurei_shrine", "start":0.0, "end":1439.0, "sub_spot":"", "reason":"__probe__"}
```

| `cid` | 基线 `get_npc_node` | 基线 `try` | 调用后 `get_npc_node` | 调用后 `can` | 调用后 `try` | 其余角色差异 | `bind_node`/`ROAM_POOLS` |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `char_remilia_th06` | `scarlet_devil_mansion_interior` | 0 | `hakurei_shrine` | false | **1（`sm_has=true`）** | 0 | 未变 |
| `char_nitori_th09` | `youkai_mountain` | 0 | `hakurei_shrine` | false | **1（`sm_has=true`）** | 0 | 未变 |
| `char_yukari_th07` | `mayohiga` | 0 | `hakurei_shrine` | false | **1（`sm_has=true`）** | 0 | 未变 |

补充：

- `append_mode=true` 时 `char_remilia_th06` 的计划变为 `[kourindou 1170–1410, trip 0–1439]`；其余两人为单行 `[trip]`。三人的 `other_diff` 均为 0。
- `append_mode=false` 时 `char_remilia_th06` 的原生 `kourindou 1170–1410` 行被替换为单行 `[trip]`；`plan_n` 从 20 变 20（目标原本有行），另两个样本的 `plan_n` 从 20 变 21（目标原本无行）。
- 三人成功放行时 `can_npc_visit_player_here` 仍为 false。**不要把 `can` 当唯一前置门禁**；`try`/`get_npc_node` 才是实际放行判据。
- `add_future_roam_trip` 当日调用**不会**写入 `future_roam_plans`；它直接改写 `daily_roam_plan[cid]`。次日调用才写入 `future_roam_plans["7"][cid]`。

### 3.2 `apply_story_schedule_change` 同日实测（真实时刻 17:00）

输入：

```gdscript
{"char_id": cid, "day_offset": 0, "node_id": "hakurei_shrine", "sub_spot": ""}
```

| `cid` | 返回文案长度 | 时间窗 | 生成行（节选） | `get_npc_node` | `try` | `can` | 其余角色差异 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `char_remilia_th06` | 53 | 17:00–19:30 | `start=1020,end=1170,from_story=true,target_day=6,booked_day=6` | `hakurei_shrine` | **1** | false | 0 |
| `char_nitori_th09` | 48 | 17:00–19:30 | 同上 | `hakurei_shrine` | **1** | false | 0 |
| `char_yukari_th07` | 47 | 17:00–19:30 | 同上 | `hakurei_shrine` | **1** | false | 0 |

- 默认窗口不是固定 12:00：12:00 调用时为 12:00–14:30；17:00 调用时为 17:00–19:30；次日调用为 09:00–11:30；23:00 调用时钳到 23:00–23:59（不跨午夜）。规律是“从当前时刻起 2.5 小时，遇到日界钳制”。
- 默认（无 `action`）/`action=replace`/`action=set`/`action=append` 都按**替换**处理：目标当日原有行被覆盖为故事行。
- `action="add"` 是**追加**：`char_remilia_th06` 保留原生 `kourindou 1170–1410` 行，再追加故事行；17:00 当场 `try=1`。
- `action="cancel"` 会删除目标当日**整段**日程（包括原生行），不是只撤销本次行程；见 §5。
- 输入里的 `start`/`end`/`day` 字段被忽略；`node`（不带 `_id`）被忽略；包一层 `modify_npc_schedule` 也被忽略；非法结构静默返回空串。

### 3.3 同日两种通道的定位差异

| 维度 | `add_future_roam_trip` | `apply_story_schedule_change` |
| :--- | :--- | :--- |
| 返回反馈 | Nil，无反馈 | String，中文确认/取消文案 |
| 窗口控制 | 自定义 `start/end/node/sub_spot` | 固定 2.5 小时，从当前时刻起；`start/end` 被忽略 |
| 追加模式 | `append_mode=true` | `action="add"` |
| 覆盖模式 | `append_mode=false` | 默认 / `replace` / `set` |
| 取消/撤销 | 无原生取消；`conclude` 只截断 | `action="cancel"` 删除整段当日日程 |
| 校验 | 零校验，畸形字典原样写入 | 结构不符合则静默 no-op；合法结构生成完整故事行 |
| 适用 | 导演精确控制的一次性临时到访 | 故事性到访、需要确认文案与故事标记的场景 |

---

## §4 探项 1：跨天、副作用与可逆性

### 4.1 次日行程（day 6 → 7 → 8）

场景：第 6 日 17:00，玩家 `hakurei_shrine`；调用 `add_future_roam_trip(cid, 7, trip, false)`。

| 阶段 | 观测 |
| :--- | :--- |
| 调用瞬间 | `future_roam_plans` 出现 String 键 `"7"`，条目 `{cid:[完整 trip]}`；当日 `daily_roam_plan` 与其余角色 0 差异；当日 `get_npc_node` 不变；当日 `try` 仍 0 |
| 第 7 日 `roll_daily_schedules(7)` | `future_roam_plans` 被消费为空；目标计划为“当日重 roll 行 + trip 行”（如 `char_remilia_th06` 为 `[magic_forest 840–990, trip 0–1439]`）；`get_npc_node=hakurei_shrine`；`try=1`；`can=false`；sentinel 仅命中目标 1 次；计划 0 畸形；`bind_node`/`ROAM_POOLS` 未变 |
| 第 8 日 `roll_daily_schedules(8)` | sentinel 计数 0；`future_roam_plans` 空；计划 0 畸形；目标回到正常状态（两个样本回 `bind_node`；另一个样本回 `mayohiga` 或第 8 日原生覆盖） |

对照组（不注入任何行程，仅第 6→7→8 日重 roll）：

| `cid` | 第 6 日 | 第 7 日 | 第 8 日 |
| :--- | :--- | :--- | :--- |
| `char_remilia_th06` | `scarlet_devil_mansion_interior`，有 `kourindou` 行 | `scarlet_devil_mansion_interior`，无行 | `scarlet_devil_mansion_interior`，无行 |
| `char_nitori_th09` | `youkai_mountain`，无行 | `youkai_mountain`，无行 | `youkai_mountain`，无行 |
| `char_yukari_th07` | `mayohiga`，无行 | `mayohiga`，有 `hakugyokurou` 行 | **`hakurei_shrine`，无行** |

对照证明：`char_yukari_th07` 第 8 日在神社是**本体原生覆盖**，不是本次行程残留。跨天清理的判据应使用“本次 sentinel 是否消失 + `future_roam_plans` 是否为空 + 计划结构是否畸形”，不能把“角色是否仍在目的节点”简单当成残留。

### 4.2 `append_mode` 的存储语义（`future_roam_plans`）

| 操作序列 | `future_roam_plans["7"][cid]` |
| :--- | :--- |
| add A（`append=false`）→ add B（`append=false`） | `[B]`（整条替换） |
| add A（`append=false`）→ add B（`append=true`） | `[A, B]` |
| add A（`append=true`）→ add B（`append=true`） | `[A, B]` |
| `target_day=5`（过去日） | 不写入；`future_roam_plans` 仍空 |

注意：第 7 日 `roll_daily_schedules(7)` 消费未来行程时，无论当初 `append_mode` 是 true/false，都会把 trip 行**追加**到当日重 roll 行之后；`append_mode` 只影响 `future_roam_plans` 里同一天多条 trip 的存取。

### 4.3 副作用与畸形输入（关键门禁）

`add_future_roam_trip` 对 `trip` 字典**没有任何校验**，原样存入、跨天原样写入 `daily_roam_plan`。实测：

| 输入 trip | 第 7 日计划行 | 畸形计数 | `get_npc_node` | `try` |
| :--- | :--- | :--- | :--- | :--- |
| `{"reason": "...only..."}` | `[{reason}]` | 1 | 空串 | 0 |
| `{"node":"hakurei_shrine","reason":"..."}` | `[{node,reason}]` | 1 | 空串 | 0 |
| `{"node":"","start":0,"end":1439,"reason":"..."}` | 重 roll 行 + `{node:"",start:0,end:1439}` | 0（类型检查未捕获空 node） | 空串 | 0 |
| `{"node":"hakurei_shrine","start":"0","end":"1439","reason":"..."}` | `[{node,start:"0",end:"1439"}]` | 1（类型不一致） | `hakurei_shrine` | **1** |

结论：**必须由调用方保证完整、正确类型的行**：`node` 非空 String、`start`/`end` 数值（int/float）、`sub_spot` String。宿主不会拒绝畸形行，字符串数字甚至仍能放行，但计划结构会类型漂移。

### 4.4 `conclude_active_trip_on_departure` 的实测边界

场景：第 6 日 17:00，`append_mode=true` 的完整行程行先 `try` 成功，再 `conclude`。

| 观测 | 结果 |
| :--- | :--- |
| 可见行 | 目标 trip 行变为 `end=1019`（当前 1020 - 1），`concluded=true`；原生 `kourindou 1170–1410` 行保留 |
| `scene_presence_overrides` | 被清空 |
| `is_recently_departed` | false（未设置离场冷却） |
| `get_npc_node` at 1020 | `scarlet_devil_mansion_interior`（原生行 1170 才开始，trip 已截断） |
| `try` at 1020 / 1021 | **仍为 1** |
| `try` at 1079 | **1** |
| `try` at 1080 | 0 |
| `try` at 1200 | 0（原生 `kourindou` 行生效，玩家不在该节点） |
| 重复 `conclude` | 幂等，行保持 `end=1019, concluded=true` |

边界结论：到达判定对行程行有约 **±60 分钟**宽限（实测 `start=720,end=719` 时 720/779 成功、780 失败；`start=1020,end=1019` 时 1019–1079 成功、1080 失败；`start=1020` 的早到 1019 也成功）。因此：

- `conclude` 不是“立刻撤销”。它把行截到 `now-1`，但目标在 `now+59` 分内仍可被 `try` 放行。
- 若需要立刻撤销，不要用 `conclude`；用 `apply_story_schedule_change(action="cancel")` 删除行（但会删除目标当日整段日程），或把行程行的 `end` 直接改成远早于当前时刻再依赖宽限边界。
- 若用 `append_mode=true`，`conclude` 会保留原生行；若用 `append_mode=false`，原生行已被替换，`conclude` 只留下一条 concluded 的 trip 行，原生日程当日不会自动复原。

### 4.5 故事行的 `conclude` 边界（与普通行不同）

`apply_story_schedule_change(action="add")` 生成的故事行（`from_story=true`）有独立故事日程层：

| 场景 | 结果 |
| :--- | :--- |
| 不 `conclude`，故事行 17:00–19:30 | 17:00–20:00 仍放行（`end=1170` + 60 分宽限）；23:59 失败（20:00 成、23:59 败，精确边界未细测） |
| `conclude` 后 | 可见行变为 `end=1019,concluded=true`，但故事层仍按原窗口结束（1170）放行；1200 才失败 |
| 12:00 故事行 `conclude` | 故事层仍到 870 放行，900 失败 |
| `action="cancel"` | 删除整段当日日程，`get_npc_node` 回 `bind_node`，`try=0` |

结论：**`conclude` 不能终止故事性到访**；故事性到访的撤销入口是 `action="cancel"`。这也解释了为什么 `conclude` 之后同一分钟还能再次 `try` 成功——不是简单的残留，而是故事层/宽限层的叠加。

---

## §5 `apply_story_schedule_change` 的输入契约与破坏范围

### 5.1 接受/忽略的输入

| 输入 | 行为 |
| :--- | :--- |
| `{"char_id":..., "day_offset":0, "node_id":"hakurei_shrine", "sub_spot":""}` | 生成今日故事行；默认从当前时刻起 2.5 小时 |
| 同上 + `action:"add"` | 生成今日故事行并**追加**，保留原生行 |
| 同上 + `action:"replace"` / `"set"` / `"append"` / 无 action | 生成今日故事行并**替换**目标当日原有行 |
| 同上 + `action:"cancel"` | 删除目标当日**整段**日程；返回中文取消文案 |
| `day_offset:1` | 写入 `future_roam_plans["7"][cid]`；今日计划不变；窗口 09:00–11:30 |
| `day_offset:1` + `action:"cancel"` | 清空 `future_roam_plans["7"][cid]`，保留空日桶 `{"7":{}}`；今日计划不变 |
| `node`（无 `_id`）/ `start` / `end` / `day` 字段 | 被忽略 |
| `{"modify_npc_schedule": {...}}` 包装 | 静默 no-op，返回空串 |
| `Array[Dictionary]` | 接受；单元素数组可正常生成故事行 |
| 空字典 / `null` / 字符串 | 静默 no-op，返回空串 |

### 5.2 `action="cancel"` 的破坏范围

| 场景 | 取消后的目标计划 |
| :--- | :--- |
| 基线 `char_remilia_th06`（原生 `kourindou` 行） | 行被删除，`get_npc_node=scarlet_devil_mansion_interior`，`try=0` |
| `add_future_roam_trip(append=true)` 后的两行（原生 + trip） | **两行都被删除**，不是只删 trip |
| `apply_story_schedule_change(action="add")` 后的两行（原生 + story） | **两行都被删除** |
| `day_offset:1` 的未来条目 | 只清未来条目，今日计划保留 |

结论：`cancel` 是“清空目标当日整段日程”的粗粒度操作，不是“撤销本次来访”的精细操作。若目标当日有原生日程，cancel 会连同原生行一起删掉；需要保留原生日程时，不要用 cancel，改用 `conclude`（普通 trip）或接受故事层的自然结束。

---

## §6 探项 2：`current_sub_spot` 的实时值形态与中文名解析

### 6.1 真实存档与三种状态

| 状态 | 实测值 | 证据 |
| :--- | :--- | :--- |
| 大地图主区域 | 空串 `""` | 真实存档在 `hakurei_shrine` 主区域时为 `len=0`；`resolve_sub_spot_name("主区域")` 返回空串 |
| 本体室内子房间 | `神社偏院厢房`（6 个汉字） | 真实存档 `current_node=hakurei_shrine`、`current_sub_spot=神社偏院厢房`；`get_valid_sub_spots_for_node("hakurei_shrine")` 含该项 |
| 本体私宅房间 | 9 个中文房间名（含 `私宅主卧`/`私宅厨房`/`私宅客用厢房`/`私宅偏房`/`私宅汤池` 等） | `sm.house_level=3` 后 `get_valid_sub_spots_for_node("human_village")` 从 14 项增至 23 项；`get_parent_sub_spot("私宅主卧")` 返回私宅院落名 |
| 第三方静海离宫 | `静海离宫内殿`（中文） | MOD 源码常量 `ROOM_SPOT="静海离宫内殿"`；MOD 的 `_toggle_room` 直接 `gs.set("current_sub_spot", ROOM_SPOT)`；`CardDB.locations["junko_palace"].sub_areas_and_routing["main_hall"]` 的值以 `【静海离宫内殿】` 开头 |
| 第三方任意位置私宅 | 中文房间名（`私宅主卧` 等） | `estate_game_state.gd` 的 `ESTATE_COURT`/`ESTATE_ROOMS`/`_estate_sub()` 直接按中文比较；`get_valid_sub_spots_for_node` 返回 `Array[String]` 中文名（源码只读） |

**结论：本次所有样本的 `current_sub_spot` 都是中文显示名或空串，未观测到英文键名。**

### 6.2 本体子地点枚举与解析

| 节点 | 地点卡是否有 `sub_areas_and_routing` | `get_valid_sub_spots_for_node`（节选） |
| :--- | :--- | :--- |
| `hakurei_shrine` | 无 | 3 项：主区域、巫女后堂起居室、神社偏院厢房 |
| `human_village` | 无 | `house_level=0`：14 项（主区域 + 客栈/商店/集市/汤屋等，均为中文名）；`house_level=3` 追加 9 个私宅房间，共 23 项 |
| `scarlet_devil_mansion_interior` | 有；4 个英文键 + 长描述 | 9 个中文房间名（含馆主私室/侍从室/客房/禁忌地下室等） |
| `hakugyokurou` | 有；6 个英文键 + 长描述 | 7 个中文房间名（含庭院/本殿回廊/侍从居室/私室/客卿居室等） |
| `eientei` | 有；5 个英文键 + 长描述 | 6 个中文房间名（含诊疗室/侍从居室/私人书斋/深闺奥座敷/客卿居室等） |
| `kourindou` | 无 | `[主区域, 香霖堂店内]` |
| `misty_lake` | 无 | `[主区域, 冰精的小冰屋, 废弃洋馆]` |

要点：

- 本体并非所有地点都有 `sub_areas_and_routing`；`hakurei_shrine`/`human_village`/`kourindou`/`misty_lake` 的地点卡没有该字段，但宿主仍能返回子地点。这说明本体子地点来自**宿主内部注册表**，不是单一卡字段。
- `get_valid_sub_spots_for_node` 是 **UI 动作/房间混合列表**：`hakurei_shrine` 会返回“与巫女搭话交谈”“查看拜殿与赛钱箱”；`human_village` 会返回“村口委托告示栏”。它不是纯房间表，不能直接用做隐私分类的全集。
- 本体中文子房间可用 `find_owner_node_for_sub_spot`/`resolve_node_id` 回到节点（如 `神社偏院厢房`→`hakurei_shrine`、`私宅主卧`→`human_village`）；`get_parent_sub_spot` 可回到父房间（如 `私宅主卧`→私宅院落、`馆主私室`→`二楼红毯长廊`）。

### 6.3 第三方静海离宫

| 检查项 | 结果 |
| :--- | :--- |
| 地点卡 `sub_areas_and_routing` | `front_gate`→`【静海前庭】…`、`main_hall`→`【静海离宫内殿】…`、`moon_terrace`→`【观月台】…`；键为英文，值为长描述 |
| 注入卡 + `known_locations` 后 `get_location_display_name` | `静海离宫`（未加 `known_locations` 时为 `？？？ (未知区域)`） |
| `get_valid_sub_spots_for_node("junko_palace")` | **`[主区域]`**，不含三个 MOD 房间 |
| `get_current_spots()` | **空** |
| `resolve_sub_spot_name("静海离宫内殿")` | `__NOOP__` |
| `resolve_sub_spot_for_node("main_hall", "junko_palace")` | 空 |
| `find_owner_node_for_sub_spot("静海离宫内殿")` | **`eientei`（误判）** |
| `find_owner_node_for_sub_spot("静海前庭")` | **`scarlet_devil_mansion_gate`（误判）** |
| `resolve_node_id("静海离宫内殿")` | 一次为 `junko_palace`，另一次为 `eientei`；上下文相关，不稳定 |
| `resolve_node_id("main_hall")` | 空 |

结论：静海离宫的房间**不能**通过宿主通用枚举/解析接口发现；MOD 自己直接设置 `current_sub_spot`，宿主只把它当普通字符串。导演侧应读 `GameState.current_node`（`junko_palace`）+ `GameState.current_sub_spot`（`静海离宫内殿`），而不是 `get_valid_sub_spots_for_node` 或模糊反查。

### 6.4 任意位置私宅 MOD（`estate_game_state.gd`）

源码只读事实：

- `ESTATE_COURT` 是中文私宅院落名；`ESTATE_ROOMS` 含 6 个中文房间（主卧/厨房/客用厢房/偏房/茶室书阁/汤池）。
- `_estate_sub()` 直接 `str(get("current_sub_spot"))`，与上述中文名比较。
- `get_valid_sub_spots_for_node(node_id)` 返回 `Array[String]`；在 `estate_node` 上会把人间之里私宅房间搬到当前节点，并按 `estate_level` 追加房间。
- `get_current_spots()` 在当前节点为 `estate_node` 时插入 `ESTATE_COURT`（中文院落名）。
- `get_family_home_spot()` 返回 `{node: estate_node, sub: "私宅主卧" 或 ESTATE_COURT}`。

运行期事实（隔离宿主）：

```
SCRIPT ERROR: Parse Error: The function signature doesn't match the parent.
Parent signature is "move_family_home(String, String = <default>) -> Dictionary".
at: GDScript::reload (res://mods/estate/estate_game_state.gd:237)
```

- 该 MOD 的 `move_family_home(new_mode: String = "")` 与当前宿主父类 `move_family_home(String, String = default)` 不匹配，GDScript 解析失败。
- `EstateModUI.gd` 的 `WRAPPER_SRC`/`target.set_script(new_script)` 热挂载路径会走到同一失败；在隔离环境中 `set_script` 后 `GameState.get_script()` 变为 null（探针进程内已隔离，不影响真实存档）。
- 该 MOD 不新增 `CardDB.locations` 节点；其房间完全靠包装层运行期注入。
- 因此：**该 MOD 的运行时子地点注入在当前宿主版本确认不可加载**；其源码使用中文房间名这一事实成立，但“运行期注入后的 `current_sub_spot` 实测”为 `未验证`。真实游戏进程未运行（红线），不能排除真实环境有其它兼容垫片；但基础包与 MOD 均为真实文件，签名不匹配是确定的。

### 6.5 解析接口对照

| 输入 | `resolve_sub_spot_name` | `resolve_sub_spot_for_node` | `find_owner_node_for_sub_spot` | `get_parent_sub_spot` |
| :--- | :--- | :--- | :--- | :--- |
| `""` | `__NOOP__` | `__NOOP__` | 空 | 空 |
| `主区域` | 空 | 空 | 空 | 空 |
| 本体中文（`神社偏院厢房`/`私宅主卧`） | 原样返回 | 原样返回 | 正确节点 | 父房间或空 |
| 本体英文键（`hall_dining_and_kitchen` 等） | `__NOOP__` | `__NOOP__` | 空 | 空 |
| 静海离宫中文（`静海离宫内殿`/`静海前庭`） | `__NOOP__` | `__NOOP__` | `eientei`/`scarlet_devil_mansion_gate`（误判） | 空 |
| 静海离宫英文键（`main_hall`/`front_gate`） | `__NOOP__` | `__NOOP__` | 空 | 空 |
| `不存在的房间` | `__NOOP__` | `__NOOP__` | 空 | 空 |

要点：

- `resolve_sub_spot_name` 是**当前节点上下文相关**的；在 `human_village` 上解析 `神社偏院厢房` 曾返回 `旅笼客房`（错误），而 `find_owner_node_for_sub_spot` 仍返回 `hakurei_shrine`。不要单独依赖 `resolve_sub_spot_name`。
- 英文键没有任何宿主通用映射；`__NOOP__` 是“未命中”哨兵，不是空串。
- 第三方中文子房间的模糊反查会产生**误判**；`current_node` 才是可靠 owner。
- `get_parent_sub_spot` 只对本体嵌套房间有效；第三方房间返回空。

### 6.6 对“英文键 → 中文名”的结论

- **本次未观测到 `current_sub_spot` 存英文键**：真实存档、本体、静海离宫、私宅源码全部是中文名或空串。
- 若某个 MOD 把英文键写入 `current_sub_spot`，宿主通用接口**不能**反查出中文显示名：`resolve_sub_spot_name`/`resolve_sub_spot_for_node` 对所有测试英文键返回 `__NOOP__`。
- 唯一无硬编码的通用回退是读 `CardDB.locations[node].sub_areas_and_routing[key]`，若其值以 `【...】` 开头，取方括号内文本作为中文显示名（静海离宫的 `main_hall`→`静海离宫内殿` 即此形态）。该回退：
  - 对带 `【】` 前缀的卡值可用；
  - 对无前缀的值（如红魔馆 `hall_dining_and_kitchen` 的长描述）**不可用**，因为宿主没有暴露短名；
  - 不是宿主 API，不保证所有 MOD 遵守。
- 因此，v1.5 的隐私判定不应依赖“把英文键翻译成中文名”；应直接以 `current_sub_spot` 的原始字符串做极简私密词匹配，并用 `current_node` 作为 owner。若需要展示中文名，优先使用 MOD 自己的房间常量或卡值的 `【】` 前缀，并保留外置配置覆写口子。

---

## §7 三态结论（按任务书口径）

### 7.1 探项 1：临时出行接口

| 结论项 | 三态 | 说明 |
| :--- | :--- | :--- |
| `add_future_roam_trip` 存在且可调用 | 已验证可用 | 精确签名见 §2.1；返回 Nil |
| 同日放行非漫游池角色 | 已验证可用 | 3/3 样本在真实 17:00 放行；`try` 返回 1 人 |
| 次日放行 | 已验证可用 | day 7 roll 后生效；day 8 无 sentinel 残留 |
| 不污染其他角色/绑定/池 | 已验证可用 | 其余条目 0 差异；`bind_node`/`ROAM_POOLS` 未变 |
| `append_mode=true` 保留原生日程 | 已验证可用 | 原生行保留；重叠时段原生行优先 |
| `append_mode=false` 覆写目标当日日程 | 已验证可用（副作用） | 原生行被替换；仅目标受影响 |
| `conclude` 可逆性 | 已验证可用（有边界） | 截断+`concluded=true`；约 ±60 分钟宽限；原生行在 append=true 时保留 |
| 故事行 `conclude` 可终止 | 确认不存在 | 故事层仍按原窗口放行；终止须 `action="cancel"` |
| 畸形 trip 自动防御 | 确认不存在 | 零校验；畸形行会进入计划表 |
| `GameState.roam_plan` 运行期可读 | 确认不存在 | 仅存档 JSON 键；运行期用 `daily_roam_plan`/`future_roam_plans` |
| 真实合并 MOD 全花名册下的行为 | 未验证 | 本次为隔离基础包 + 选择性 MOD 注入；未加载全部 42 个 MOD |

**三态定性**：

- `add_future_roam_trip`：**安全可用**（限定安全模式：完整行程行 + 同日 `append_mode=true`；次日任意模式均只影响目标；不要传畸形字典）。
- `add_future_roam_trip(append_mode=false)`：**有副作用不可用**（若验收标准是“不得覆写目标原生日程”）；它会把目标当日整段日程替换为本次行程（对单行目标实测；多行目标未单测）。
- `apply_story_schedule_change`：**安全可用**（限定 `action="add"`；默认/replace 会覆写目标当日日程；`cancel` 会删除目标当日整段日程）。
- `apply_story_schedule_change` 默认/replace：**有副作用不可用**（同上，覆写原生日程）。
- `apply_story_schedule_change(action="cancel")`：**有副作用不可用**（删除整段当日日程，不是精细撤销）。
- 两者都**不是“无法在当前时段放行”**：真实 17:00 场景下均能当场放行 3/3 样本。

### 7.2 探项 2：当前子房间

| 结论项 | 三态 | 说明 |
| :--- | :--- | :--- |
| 主区域 `current_sub_spot` | 已验证可用 | 空串 `""` |
| 本体室内 `current_sub_spot` | 已验证可用 | 中文显示名；真实存档 `神社偏院厢房` |
| 本体私宅房间 | 已验证可用 | `house_level=3` 时 9 个中文房间；`get_parent_sub_spot` 可回父房间 |
| 静海离宫 `current_sub_spot` | 已验证可用 | MOD 写入中文 `静海离宫内殿` |
| 静海离宫房间通用枚举 | 确认不存在 | `get_valid_sub_spots_for_node` 仅 `[主区域]`；`get_current_spots` 空 |
| 任意位置私宅运行期注入 | 确认不存在（隔离宿主可加载性） | `estate_game_state.gd` 签名不匹配解析失败；真实进程未验证 |
| 任意位置私宅房间名形态 | 已验证可用（源码） | 中文房间名（`私宅主卧` 等） |
| 英文键 → 中文名（宿主通用） | 确认不存在 | 所有测试键均 `__NOOP__` |
| `【...】` 前缀回退 | 已验证可用（限定） | 静海离宫卡值可用；无前缀值不可用 |
| 第三方中文名模糊反查 | 确认不存在（可靠性） | 可误判到 `eientei`/`scarlet_devil_mansion_gate`；结果不稳定 |
| `get_valid_sub_spots_for_node` 纯房间表 | 确认不存在 | UI 动作/房间混合列表；本体私宅受 `house_level` 门控 |
| 真实合并 MOD 全量下的子地点行为 | 未验证 | 未加载全部 MOD；静海离宫/私宅为抽样 |

**三态定性**：

- 隐私判定应以 `GameState.current_node` + `GameState.current_sub_spot` 的**原始字符串**为准；`current_sub_spot` 在本次所有样本中均为中文显示名或空串。
- 不要用 `get_valid_sub_spots_for_node` 做第三方房间全集：它只给本体 UI 动作/房间，静海离宫只给 `[主区域]`，私宅 MOD 无新节点。
- 不要用 `find_owner_node_for_sub_spot`/`resolve_node_id` 做第三方房间 owner 判定：有误判。
- 英文键回退只在“卡值带 `【】` 前缀”时可用；无通用宿主 API。

---

## §8 未验证与限制

1. **任意位置私宅包装层**：隔离宿主确认 `estate_game_state.gd` 解析失败（`move_family_home` 签名不匹配），因此其运行期 `current_sub_spot` 注入未实测；真实游戏进程未运行（红线），不能排除真实环境有兼容垫片。源码中文房间名事实成立。
2. **真实合并 MOD 全量**：本次使用隔离基础包（37 角色/17 地点）+ 按需只读挂载静海离宫/私宅 MOD，未加载全部 42 个 MOD；完整合并顺序可能影响个别角色卡/地点卡，但不影响本报告的方法签名、同日/跨天放行、`append`/`conclude`/`cancel` 边界与 `current_sub_spot` 形态结论。
3. **`apply_story_schedule_change` 的文案**：返回中文确认/取消文案含玩家名，本报告只保留长度与时间窗；未记录原文。
4. **±60 分钟宽限**：为实测边界（719/779/780、1019/1079/1080 等），未反编译确认常量名；报告按“约 ±60 分钟”表述，不声称是官方文档承诺。
5. **`conclude` 故事层**：观察到故事行 `conclude` 后仍按原窗口放行；未定位其内部实现（故事缓存/故事层），只记录外部行为与推荐入口（`action="cancel"`）。
6. **`current_sub_spot` 英文键**：本次所有样本均未出现英文键；英文键解析结论基于对本体/MOD 英文键的主动调用测试，不代表真实存档曾出现该形态。
7. **`get_parent_sub_spot` 第三方**：静海离宫/私宅返回空；只验证了本体嵌套房间。
8. **`get_valid_sub_spots_for_node` 的动作项**：列表中含对话/查看类动作，未逐项枚举全 17 节点；结论基于 7 个代表节点 + 私宅 `house_level` 对照。

---

## §9 可复跑资产（均在隔离目录）

- 探针脚本：`probe_p0.gd`（签名/结构）、`probe_p1.gd`（schema 发现）、`probe_p2_same_day.gd`（同日/append）、`probe_p2b_conclude.gd`（conclude 边界）、`probe_p3_next_day.gd`（跨天）、`probe_p3c_control.gd`（无注入对照）、`probe_p4_append_malformed.gd`（append/畸形）、`probe_p5_story_change.gd`（故事变更 schema）、`probe_p6_realtime_cancel.gd`（真实 17:00/cancel/重叠）、`probe_p7_ghost_night.gd`（宽限/夜间）、`probe_p8_ghost2.gd`（宽限边界）、`probe_p9_subspot.gd`（本体/静海离宫/私宅挂载）、`probe_p10_subspot2.gd`（本体私宅/known_locations/反查）、`probe_p11_realtime_all.gd`（三样本真实时刻）。
- 输出：各用例隔离 `user://p*.txt`，仅在 `research/_local_refs/pt201_probe_20261218/trip_subspot_20261218/iso_*/Godot/app_userdata/幻想乡沙盒/` 下。
- 启动方式：官方 Godot 4.7.2 console 版，`--headless --main-pack <隔离主包> --script <脚本>`；`APPDATA` 指向本次用例的隔离目录；`--quit-after` 仅作超时兜底。
- 隔离主包、Godot 可执行文件、已解包 MOD 目录复用 `research/_local_refs/pt201_probe_20261218/`；未写入真实游戏目录、真实 `mods/` 或真实存档。
