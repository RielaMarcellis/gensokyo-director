证据已复核完毕（任务书、字符串表、名单锁、正史守护、护盾派发均逐行对上），以下为最终报告。

---

# 技术探针结论报告

> 路径简称：`mods-src/小帮手/`=`mods-src/多用途车万小帮手_v1.3.0_纯净脱钩版/mods/`；`mods-src/思慕/`=`mods-src/东方沙盒_伴侣思慕与逆推MOD_v1.1/mods/`；`mods-src/异变录/`=`mods-src/创作接口更新_幻想乡动态异变录MOD_v0.4测试版/mods/`；`mods-src/畅行/`=`mods-src/东方沙盒_畅行无阻_交谈自动道别移动_v1.00/mods/`；`名单锁`=`CastSyncFixPatch/mods/autoloads/CastSyncFixPatch.gd`；`守护`=`CanonGuard/mods/autoloads/CanonGuard.gd`；`总线`=`framework/godot_bridge/ModManagerUI.gd`；`specs/00`~`04`为对应序号规范全名。
> 前置如实说明：core-src 仅有编译产物与字符串表，GameState/AIClient 函数体不可见；凡涉函数签名处均标注证据类型。

## 1 原生主动来访机制

- 字段存在两套宿主：GameState 存档键 `proactive_conf_char/proactive_conf_stage/proactive_visitor`（core-src/game_state.strings.txt:3619-3621，紧邻告白冷却 :3541，推断属告白/主动来访状态机）；ScheduleManager 侧瞬时标记 `proactive_visitor_char/road_encounter_char`（mods-src/畅行/free_travel_game_state.gd:39-47 读取）。
- 原版 `try_move_to` 不清瞬时字段，角色会跟玩家跑到新地点（mods-src/小帮手/gm/features/farewell.gd:5-8 注释实证）；小帮手自清双字段（同文件:123-140），在场判定合并计入（mods-src/小帮手/gm/gm_place.gd:390-419）。
- 原生写入/触发时机：仅字符串表键名证据，**无法实证**。
- 结论：**不复用**——conf 系列与告白状态机耦合、visitor 生命周期归 ScheduleManager 且移动不清；导演系统走独立通道，临时在场须自维护集合并按 farewell.gd 方式在移动时清理，防「鬼跟人」。

## 2 拉人接口与名单锁/正史守护兼容

- 引擎接口：`ScheduleManager.try_sync_npc_arrival(arrivals: Array[String])`，唯一可见调用点 名单锁:396-404（GS_TURN 内，priority 900 于 :34-36）。AI 侧另有 JSON 指令 `sync_npc_arrival`（core-src/game_state.strings.txt:2584-2589，含 move_with_chars/until_total_mins/reason）。
- 名单锁只认两类证据拉人：①`cast_sync_cast` 声明+正文提及（名单锁:309-320）；③AI 漏报但正文全名+近 30 字台词（:329-337）。弱证据仅拦截记录（:339-345），并撤「正文说外出」者立绘、清 scene_presence_overrides（:361-372）。
- 守护挂 PB_SYS/PB_TURN/GS_PRE/GS_TURN（守护:103-118），priority 950（:34）；GS_TURN 仅病访/日期兜底（:473-480），不碰名单。
- 结论：GS_TURN 以 priority >900（960~990）直接 `try_sync_npc_arrival` **不会被守护拦截**；但名单锁会按自身集合重写 active_portraits（:348-385），低优先级写立绘可能被当幽灵清掉（:351-359）。故「结算后拉人+双镜像写 `main._last_portraits` 与 `GameState.active_portraits`」（参考 mods-src/小帮手/gm/features/teleport.gd:1188-1209）须 >900；下回合导演备注走 PB_TURN/PB_SYS（参考 守护:149-187），不在结算内写。方案可行。

## 3 三能力与双结算根因

- `add_memory_hooks`：AI 输出 `state_and_memory_updates.add_memory_hooks: Array[String]`（core-src/game_state.strings.txt:2399；remove_memory_hooks :2395；存档键 memory_hooks :3573）；消费例 mods-src/异变录/incident_game_state.gd:1250-1255。
- `set_temp_mood`：键名与默认「平静」相邻（:2635-2637），按角色 id 存字符串 `char_temp_moods`（:3506），消费点 mods-src/小帮手/gm/features/peek.gd:473-478。
- `spawn_rumor`：与 secrecy_action 相邻（:2638-2639），存档键 rumors（:3600）。
- 三者函数体不可见，签名依字符串表+消费点推断，实际 AI JSON 字段名待 `last_ai_raw_debug.txt` 实测。
- 双结算精确来源：守护:27-28 注释实证「两代 GS 护盾都生效，同一回合结算钩子执行两次」。机制：总线:1051-1101 每代生成 `_fw_gs_shield_<gen>.gd`，apply_turn_result 内 pre→super→派发；:1811-1818 遍历 `_gs_turn_hooks`；钩子名 `register_gs_turn_hook`（:535-540）。
- 幂等方案（可验证）：PB_TURN 每回合仅一次→生成回合令牌；GS_TURN 比对已应用令牌，重复即 return；拉人前查 active_portraits 存在性；add_memory_hooks 按完整字符串去重；换档/读档清令牌并 `_world_epoch += 1`（参考 mods-src/小帮手/gm/gm_core.gd:665-677）。

## 4 总线 v2 硬红线与打包

- 模式 A：延迟 2 帧取 `/root/ModManagerUI`，`get_bus_version()=="2.0"`，禁 set_script/.remap（specs/00:23-27 官方钩子全表）；世界指纹+_world_epoch 防串档（specs/00:88-92）；提示词增量建议 200~500 字（specs/00:95），整块预算范例 NOTE_BUDGET=3200（mods-src/小帮手/gm/gm_core.gd:31-33）。
- OPT_META：固定 key/title/desc/default，UI/计数/持久化全自动遍历（specs/03:19-25）；配置 `user://mods/<mod_id>_config.json` 兼容扁平/options 包裹（:26-31）；`root.set_meta("_<mod_id>_cfg")` 实时总线（:35-56）。
- 双模式：右侧收纳 find_child("RightPanel") 或悬浮胶囊 layer 90~110、严禁 >=120（specs/02:19-31）；零闪烁五铁律、_toggle_btn 唯一指针（:42-58）；F12 协作 toggle_ui/can_open_mod_panel/set_external_hide_ui（:81-88）。
- UI 精修：明度差 >=0.45 推荐 >=0.70（specs/04:20-23）；根 Panel+clip_contents、禁 PanelContainer（:49-55）；SHOW_ALWAYS+手机 deadzone 16（:66-80）；弹窗 layer 115（:84-93）。
- 打包：手机专包只含 `mods/autoloads/<ModName>.gd`，禁带 scenes/main.tscn.remap、_plugin_bridge.gd、_plugin_scene_boot.tscn，PCK v4 flags=2（specs/01:16-23）；工具 framework/core/pck_tool.py:191-212（v4，file_base=112）、:455 merge_mods_and_build_boot、:526-531 收集 autoloads、:1037 patch_override_cfg；Headless 自检 specs/00:104-111。

## 5 同类 MOD 拆解

- 思慕（旧式）：extends 原版+独立存档 partner_desire_state.json（mods-src/思慕/desire_game_state.gd:1-3,151-189），load 后重载（:357-361），super 后处理（:369-406）；靠 desire_ui.gd:26-28,94 set_script 包装+_plugin_bridge.gd:1-26。借鉴：状态隔离；避坑：set_script 多 MOD 互踩、手机不可用。
- 异变录（旧式）：同款 extends+独立存档（mods-src/异变录/incident_game_state.gd:1-7），super 后结案（:1213-1277），依赖 AI 写「异变平息：」前缀（incident_prompt_builder.gd:102）。借鉴：内容包目录；避坑：AI 前缀脆弱。
- 小帮手 v1.3（总线样板）：单 PromptBuilder 包装+功能注册表（mods-src/小帮手/gm/gm_core.gd:1-13），注册按优先级（:355-367），begin/end turn 合并注入+预算整块丢弃（:594-644），before/after_settle（:843-861），配置读写（:989-1017）。新 MOD 照此结构，但**勿再包 PromptBuilder**（它已占唯一包装层，双包装互踩基类）。

---

报告完毕：5 项探针均给出「复用 vs 独立」与兼容性结论；标「推断/待实测」处均为 core-src 无函数体所致，未做任何文件改动。
