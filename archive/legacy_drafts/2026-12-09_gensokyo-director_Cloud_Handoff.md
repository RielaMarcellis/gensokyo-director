# gensokyo-director 云端交接单（Step 1 → Step 2/3）

## 1. 项目元信息与当前进度

- **项目名称**：`gensokyo-director`（东方幻想乡沙盒 MOD：「幻想乡动势 / 随机事件导演」）
- **遵循规范**：`VibeCoding_Projects/00_VibeCoding_Workflow_Guide_v12.1.md`
- **风险档位**：**L3 高危改动**（涉及跨回合存档隔离、引擎到场/结算钩子与最终 `.pck` 成品打包）
- **当前进度**：
  - 已完成：Step 1 建库、`AGENTS.md`（v12.1 模板 A）与 `pre-commit` 安检门落盘、本机引擎/框架/现有 MOD 只读技术探针（完整结论见同目录 `research/spike_report.md`）。
  - **尚未进行**：联网调研同类成熟开源项目、`grill-me` 裁剪 MVP、定稿 `SPEC.md`、编写任何业务代码。

## 2. 核心痛点与初步构想（供 Step 2 裁剪，非最终规格）

- **核心痛点**：当前游戏 AI 缺乏主观能动性——只在主角眼前响应、名单锁挡住未到场角色出现、原生主动机制几乎闲置、异变缺乏场外演化、主角行为缺少后果。
- **初步方向**：
  - **规则定「发生什么」，AI 演「怎么演」**：事件卡（JSON）+ 角色性格标签 + 确定性种子（防回档刷事件、防双结算）+ 不打扰规则（弹幕战/终局/亲密/私室不触发）+ 冷却/每日上限/低中高频率档位。
  - **MOD 形态**：多功能整合 + 绘卷总线 v2 模式 A + 右侧收纳/悬浮胶囊双模式面板 UI。
  - **候选题材方向**：宴会、永琳试药、约定催办、文采访、好奇心、小报复、代传口信、场外传闻/现场发现、夜访等。

## 3. 本机技术探针硬结论（必须遵守，切勿推翻重写）

以下结论已由本机源码/字符串表/现有补丁实证（详见 `research/spike_report.md`）：

1. **原生 `proactive_visitor` / `proactive_conf_*` 不复用**：`proactive_conf_*` 与告白状态机耦合，`ScheduleManager` 的 `proactive_visitor_char` 在移动时不清理会导致「鬼跟人」。导演系统走独立通道，自维护临时在场集合并在移动时清理。
2. **拉人到场与补丁兼容**：`GS_TURN` 以 priority `>900`（如 `960~990`）调用 `ScheduleManager.try_sync_npc_arrival()` + 双镜像写 `active_portraits`，不会被正史守护（`950`）或名单锁（`900`）清掉；下回合导演备注走 `PB_TURN` / `PB_SYS`。
3. **双结算根因与幂等防重**：绘卷总线两代 GS 护盾同活导致 `register_gs_turn_hook` 跑两次。须由 `PB_TURN` 生成回合令牌、`GS_TURN` 验重并提前返回，切档/读档时 `_world_epoch += 1` 防串档。
4. **绘卷总线 v2 硬红线**：
   - 走模式 A（延迟 2 帧取 `/root/ModManagerUI`，`get_bus_version() == "2.0"`），禁 `set_script` / `.remap`；
   - `OPT_META` 统一生成实时开关；提示词增量控制在 200~500 字；
   - UI 根用 `Panel + clip_contents`（禁 `PanelContainer`），悬浮层 `90~110`（禁 `>=120`）；
   - **严禁再包 `PromptBuilder`**（小帮手已占唯一包装层，双包装会互踩基类）。
5. **待本机实测项**：`spawn_rumor` / `set_temp_mood` / `add_memory_hooks` 的精确 AI JSON 字段格式仍需在正式施工前做 1 轮本机实测确认。

## 4. 云端接棒明确待办（按 v12.1 顺序推进）

1. **① 补全 Step 1：联网调研同类成熟项目（先看轮子）**
   - 调研 2~4 个成熟参考（如 RimWorld AI Storyteller / 事件导演权重冷却机制、Godot 4 数据驱动事件卡/状态机开源方案、东方幻想乡沙盒社区工坊类似 MOD）。
   - 按 v12.1 仅记录：**方案版本、开源协议、与 Godot 4 + 绘卷总线 v2 的匹配度、采用思路或排除原因**（学架构不抄代码）。
2. **② 执行 Step 2：狠砍 MVP + `grill-me` 精准拷问**
   - 定清一句话核心问题 + 明确 v1.0 非目标列表；
   - 只问会改变架构或安全边界的关键问题，每题先给推荐方案、逐题等用户拍板（重点收敛：v1.0 MVP 先做哪几类事件、面板极简范围、外置 JSON 扩展是否放 v1.0、与原版试药/好感/传闻的交互边界、L3 失败恢复与验收清单）。
3. **③ 执行 Step 3：大白话讲透 + 锁死 `SPEC.md`（v1.0）**
   - 零术语讲清「何时动作 / 何时绝不动作」和「怎么测算过关」，用户确认后产出正式 `SPEC.md`（移去「待定稿」、标注 `v1.0`）并存至云端 `VibeCoding_Projects/gensokyo-director/SPEC.md`，随后同步回本地 Git 仓进入 Step 4 施工。

## 5. 交接边界说明

- 云端不臆造本机源码；所有本机源码实证以同目录 `research/spike_report.md` 为准。
- 严禁在任何文档、日志或代码中使用本机绝对路径或敏感配置。
