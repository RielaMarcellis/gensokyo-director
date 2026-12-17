# 四个社区参考 MOD 解包实证分析（对 gensokyo-director 的直接帮助）

- **分析日期**：2026-12-09
- **分析对象**：4 个真实 `.pck`（均验证为 PCK v4, Godot 4.7.2, flags=2, file_base=112）
  1. `zz_导演模式_fw_v32.3.pck`
  2. `东方沙盒_AI优化代理MOD_V0.3.9测试版.pck`
  3. `东方沙盒_幻想乡随机安科与好感骰MOD_v1.21.pck`
  4. `如果电话亭_v1.0.pck`

## 1. 定位核对：是否与本项目撞车？

- **`zz_导演模式_fw_v32.3` 不撞车**：它做的是「玩家意志裁判（居民/妖怪的贤者/不纯纯狐三档）+ 战力反制剥离 + 文风/字数节奏 + 玩家手输指令拉人」，**并非**随机 NPC 主动来访与场外动势导演，可与 `gensokyo-director` 共存。
- **共存注意事项**：`DirectorModeUI.gd` 在绘卷总线三个钩子上占用了 `priority = 9999`；本项目 `GS_TURN` 拉人按探针硬结论使用 `960~990`（高于名单锁 `900` 与正史守护 `950`），且仅操作本项目自维护的临时来访集合，与 `DirectorModeFW` 互不冲突。

## 2. 直接填平探针空白的实证发现

### 2.1 从 `东方沙盒_AI优化代理MOD_V0.3.9测试版` 获取官方回合 JSON 完整字段表

来源：`mods/th_ai_proxy/response_repair.gd`（`TURN_DEFAULTS`）与 `mods/th_ai_proxy/compat_registry.json`。 以下字段可在 `GS_TURN(ai_data: Dictionary)` 中**零猜测直接用于「绝不打扰」红线判定与移动/退场检测**：

| 用途 | 精确字段路径（`ai_data` 内） | 判定语义 |
| :---- | :---- | :---- |
| **弹幕战红线** | `trigger_danmaku` | 非 `null` 即触发弹幕战 → 本回合强制跳过 |
| **终局/特殊剧情红线** | `ending_and_special_triggers.is_game_over` / `trigger_ending` / `trigger_special_scene` | 任一为真或非 `null` → 本回合强制跳过 |
| **亲密互动红线** | `family_updates.reproductive_intimacy` | 为 `true` → 本回合强制跳过 |
| **移动换地图检测** | `force_move_to` / `voluntary_move_to` | 任一非 `null` / 非空字符串 → 本回合刚移动：立刻清空临时在场集合并跳过触发 |
| **自然退场同步** | `chat_flow_control.departed_chars` | 数组内角色已离开 → 同步从临时在场集合移除 |
| **未来 v1.1 预留官方键** | `state_and_memory_updates` 下的 `add_memory_hooks`、`spawn_rumor`、`set_temp_mood`、`sync_npc_arrival` | 字段名已 100% 实证确认（v1.0 仍不写入，留作 v1.1 扩展） |

### 2.2 从 `东方沙盒_幻想乡随机安科与好感骰MOD_v1.21` 提取 `GameState` 实证字段与世界指纹算法

来源：`mods/autoloads/AnkaModUI.gd`（**严禁抄其旧式 `_plugin_bridge.gd` / `main.tscn.remap` / `PromptBuilder.set_script` 挂载方式**，仅复用其 `GameState` 只读字段与切档检测逻辑）：

- **关键 `GameState` 只读字段**：
  - `GameState.character_created`（bool，未建档时导演静默休眠）
  - `GameState.played_canon_id`（String，**必须排除在候选来访者之外**，防止抽中玩家自己扮演的原著角色上门找自己）
  - `GameState.affection`（Dictionary，**0~100 满分制**）
  - `GameState.companion_ids`（Array，**同行角色必须排除**，避免已在身边的同行者重复触发来访）
  - `GameState.active_portraits`（Dictionary，当前在场立绘，用于统计在场人数 ≥3 红线与防重复拉人）
  - `GameState.day`、`GameState.time_mins`、`GameState.recent_history`（Array）
  - 辅助方法：`GameState.resolve_char_id(raw_k)`（如存在可用于规范化角色 ID）
- **久经验证的切档/读档跳变检测**：
  - 采集世界指纹：`day`、`time_mins`、`recent_history.size()` 与末条前 64 字、`character_created`。
  - 触发 `_world_epoch += 1` 与清槽的条件：档案键变更，或时间倒退（`cur_day < last_day` / 同日 `cur_mins < last_mins`），或天数跳变 ≥2，或 `recent_history` 长度/尾部不连续。

### 2.3 从 `zz_导演模式_fw_v32.3` 提取的工程防呆与立绘技巧

来源：`mods/autoloads/DirectorModeUI.gd`：

- **AI 拒答 / 空正文保护**：在 `_on_gs_turn_hook` 中若 `ai_data.get("narrative", "")` 为空或命中拒答特征，直接跳过导演结算（绝不拉人、绝不扣冷却/每日次数）。
- **合法立绘获取**：调用 `PromptBuilder.get_available_portraits_for(ids)` 获取合法立绘值，写入 `ai_data["portraits"]` 并同步 `GameState.active_portraits` / `main._last_portraits`。
- **总线卸载清理**：在 `_exit_tree()` 中调用 `mm.call("unregister_mod_hooks", MOD_ID)` 防止热重载残留双钩子。

### 2.4 从 `如果电话亭_v1.0` 提取的最干净模式 A 与退场反惯性技巧

来源：`mods/autoloads/IfPhoneBooth.gd`（1183 行，结构极清爽）：

- **最简模式 A 接入**：延迟 2 帧获取 `/root/ModManagerUI`，校验 `str(mm.call("get_bus_version")) == "2.0"`，仅通过总线注册钩子（绝不走模式 B `set_script`）。
- **右侧收纳栏挂载**：`main_sc.find_child("RightPanel", true, false)` 插入按钮，契合本项目「只做右侧收纳、不做悬浮胶囊」的要求。
- **退场反惯性播报（极佳借鉴）**：当临时来访角色自然告辞或被玩家「一键清空临时在场」后，在下 1 回合的 `PB_TURN` 备注中附带一句简短自动过期的「该角色刚刚已告辞离开当前地点」，对抗历史对话惯性，防止 AI 幻觉以为角色还在原地，且绝不写入原版持久记忆字段。
