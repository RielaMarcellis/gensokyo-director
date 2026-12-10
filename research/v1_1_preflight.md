# v1.1 前置实证探针报告

- 日期：2026-12-10
- 范围：`spawn_rumor` / `set_temp_mood`、异变 MOD 状态接口、`memory_hooks` 日期格式、逐卡校验与多文件卡包。
- 隐私：存档相关只输出计数、类型与模式分类，未摘录任何 hook 原文、存档名、对话正文或本机绝对路径。
- 基线：仓库 `efa8be5` 的运行时脚本；未修改任何 `.gd`、`.pck` 或 `SPEC.md`。

## 0. 结论摘要

| 探针 | 结论 | v1.1 准入 |
| :--- | :--- | :--- |
| 1. `spawn_rumor` / `set_temp_mood` | 原生结算层实测生效；不整表清空日程、不清记忆钩子；坏类型与未知角色 ID 静默忽略 | 可进 v1.1，按窄口径接入；上线前补一次完整绘卷链路实机 |
| 2. 异变 MOD 状态接口 | 三个接口签名与返回类型已实测；阶段 0/1/2/3 可区分；`get_incident_data()` 返回内部字典引用 | 可进 v1.1，只读并复制标量 |
| 3. `memory_hooks` 日期 | 28 条「明日(第N天)」、0 条裸「第N天」、22 条「第N日」（全部过去式）、241 条无日期 | 可进 v1.1；只匹配「明日(第N天)」，不要用裸 `第(\d+)天` |
| 4. 逐卡校验与卡包 | 当前任一张坏卡或重名 ID 会整份拒收；可在不改引擎的前提下做逐卡拒收与多文件合并 | 可进 v1.1，按第 4 节最小改动 |

## 1. 探针 1：`spawn_rumor` 与 `set_temp_mood`

### 1.1 协议结构（引擎自带 schema）

游戏自带输出 schema `data/global/system_output_schema_th06.json` 的 `mode_2_turn_referee_schema` 已把两个字段列在 `state_and_memory_updates` 内，默认值均为 `null`：

```json
"spawn_rumor": null,
"set_temp_mood": null
```

字段规则在同文件的 `non_empty_field_schemas`：

- `spawn_rumor_rule`：日常普通对话必须填 `null`；只有玩家爆料具体流言或干出轰动事件时，才填 **15~30 字的事件摘要字符串**。
- `relation_and_bond_tag_rule`：`set_temp_mood` 填 `{"char_id": "...", "mood": "..."}`；哄好恢复填 `"平静"`，常规保持 `null`。

存档键与默认值也能对上：`game_state.strings.txt:2635`（`set_temp_mood`）、`:2638`（`spawn_rumor`）、`:3506`（`char_temp_moods`）、`:3600`（`rumors`）。`spawn_rumor` 不是对象，也不是数组；`set_temp_mood` 是双键对象。

### 1.2 隔离实测方法

- 从游戏可执行文件抽出内嵌 PCK，用官方 Godot 4.7.2 控制台版 `--headless --main-pack` 启动。
- 用临时用户数据目录隔离 `user://`，不读取真实存档、不启动真实 AI 服务。
- 直接调用游戏自己的 `GameState.apply_turn_result(ai_data)`，`ai_data` 使用游戏自带的 `schema_template`，只改 `spawn_rumor` / `set_temp_mood` 两个字段。
- 每轮预置一个 `ScheduleManager.scene_presence_overrides` 哨兵、一个 `memory_hooks` 哨兵、一条旧 `char_temp_moods` 记录，结算后逐项检查是否保留。
- 这是原生结算层测试，不包含绘卷总线、PromptBuilder 与 AI 代理的完整链路。

### 1.3 实测结果

| 模式 | `ScheduleManager.active_rumors` | `GameState.char_temp_moods` | `memory_hooks` 哨兵 | 日程覆盖表哨兵 |
| :--- | :--- | :--- | :--- | :--- |
| 对照（两字段均 `null`） | 不变 | 不变 | 保留 | 保留 |
| `spawn_rumor` | 追加 1 条对象，含 `topic` / `source` / `holders` / `day` | 不变 | 保留 | 保留 |
| `set_temp_mood` | 不变 | 追加 `char_reimu_th06: "开心"`（旧键观察见下） | 保留 | 保留 |
| 两者同回合 | 追加 1 条 | 追加 `char_reimu_th06: "开心"` | 保留 | 保留 |
| 坏类型 / 未知 `char_id` | 不变 | 不变 | 保留 | 保留 |

补充观察：

- `spawn_rumor` 写入的是 `ScheduleManager.active_rumors`，不是 `GameState.rumors`；`GameState` 没有 `rumors` 属性。写入对象形如：
  ```json
  {"topic": "probe_new_rumor", "source": "那名外来生面孔", "holders": {"char_reimu_th06": 1}, "day": 3}
  ```
  `holders` 由引擎按当前局面生成，实测出现过 1~2 名角色；这是额外副作用，但它没有清空日程表或记忆钩子。
- `set_temp_mood` 写入 `GameState.char_temp_moods`，未知 `char_id` 会被静默忽略，不会凭空创建键。早期一次带旧 `char_marisa_th06` 情绪的哨兵测试中，旧键在结算后仍在；最终对照没有预置旧键，所以“旧键保留”只列为早期观察，硬结论是“目标键写入、其他键未见变化”。
- `spawn_rumor` 传整数、`set_temp_mood` 传字符串时，引擎静默忽略，不报错、不写脏数据。
- 没有出现“取消日程导致整包清空”：`ScheduleManager.scene_presence_overrides` 的哨兵在对照、单发、双发三种模式下都保留。`GameState` 本身没有 `scene_presence_overrides` 属性，相关表在 `ScheduleManager`。
- `GameState.memory_hooks` 不能用 `set()` 直接赋值（会被忽略），但 `get("memory_hooks")` 返回内部数组引用，向该数组 `append` 可以注入哨兵；哨兵在三种模式下都保留。这说明两个指令不会清空记忆钩子。
- 参考 MOD 的消费点：`peek.gd:476` 读取 `char_temp_moods`；`incident_game_state.gd:1254-1256` 读取 `add_memory_hooks`。没有参考 MOD 直接消费 `spawn_rumor`。
- 两份 `last_ai_raw_debug.txt` 样本都在 `narrative` 中途截断（46 字符和 18 字符），没有 `state_and_memory_updates` 字段，不能作为 JSON 结构证据；结构结论以引擎自带 schema + 原生结算实测为准。

### 1.4 判定

**可进 v1.1，但按窄口径接入。**

- `spawn_rumor` 只接受字符串或 `null`，长度按 schema 限制在 15~30 字；不要传对象或数组。
- `set_temp_mood` 只接受 `{"char_id": 已存在的 ASCII 角色 ID, "mood": 非空短字符串}` 或 `null`；写前用 `CardDB.characters.has(cid)` 校验。
- 两个指令可以同回合使用，互不覆盖；但 v1.1 仍应在导演侧做类型、长度、角色 ID 三项校验，避免把模型输出直接透传。
- 原生结算层没有整表清空日程的副作用；完整绘卷链路（总线、PromptBuilder、AI 代理）尚未跑，正式发布前补一次实机回合即可。

## 2. 探针 2：异变 MOD 只读状态接口

### 2.1 真实签名与返回

以已装异变 MOD v0.4 的 `incident_game_state.gd` 为准：

- `func get_incident_data() -> Dictionary`（`:581-582`）：直接返回内部 `incident_data`，**不是副本**。
- `func is_incident_active() -> bool`（`:584-585`）：`active == true` 且 `current` 是非空 `Dictionary`。
- `func get_incident_stage() -> int`（`:658-666`）：未激活返回 `0`；否则按进度 `p >= 85` 返回 `3`，`p >= 40` 返回 `2`，其余返回 `1`。
- 进度 `get_incident_progress()`（`:645-656`）：`clamp(round(found / max(1, clues.size()) * 85) + extra_progress, 0, 100)`。阶段只看进度，不看 `culprit_node`。

### 2.2 三种状态的实测返回

以下阶段、类型与空值形态是**合成状态实测**：用真实 `incident_gs_wrapped.gd` 在隔离环境构造 `incident_data` 后调用三个接口。`current` 的完整键集另有源码构造证据，见表后说明。

| 状态 | `is_incident_active()` | `get_incident_stage()` | `get_incident_data()["current"]` | `culprit_node` |
| :--- | :--- | :--- | :--- | :--- |
| 无异变 | `false` (bool) | `0` (int) | `{}`（空 Dictionary） | 键不存在（`get` 返回 `null`） |
| 阶段 1（0/3 线索） | `true` (bool) | `1` (int) | Dictionary，含完整字段 | String，非空（内置剧本如 `"hakurei_shrine"`） |
| 阶段 2（2/3 线索） | `true` (bool) | `2` (int) | 同上 | String，非空 |
| 阶段 3（3/3 线索） | `true` (bool) | `3` (int) | 同上 | String，非空 |

阶段 1–3 的 `current` 键集合稳定；这是源码构造证据（`incident_game_state.gd:730-757` 的 `start_preset_incident()` 逐键赋值），不是靠实测样本逐键枚举。至少包含：`id`、`is_custom`、`title`、`difficulty`、`weather`、`stance`、`faction_name`、`faction_chars`、`raider_ids`、`omen_rumor`、`summary`、`insider_brief`、`defender_brief`、`clues`、`culprit_id`、`culprit_node`、`culprit_sub`、`culprit_brief`、`partners`、`severity`、`extra_progress`、`start_day`、`reward_money`、`reward_exp`、`reward_title`、`reward_item`。阶段 3 不会新增键，也不会把 `culprit_node` 置空。

`get_incident_data()` 与内部 `incident_data` 是同一引用：实测向返回值写入一个标记，内部字典同步出现该标记。v1.1 必须只读，若要缓存请 `duplicate(true)`。

### 2.3 安全读取写法

```gdscript
var gs := get_node_or_null("/root/GameState")
if gs != null and gs.has_method("is_incident_active") \
		and gs.has_method("get_incident_stage") and gs.has_method("get_incident_data"):
	if bool(gs.call("is_incident_active")):
		var stage: int = int(gs.call("get_incident_stage"))
		var data: Dictionary = gs.call("get_incident_data")
		var current: Dictionary = data.get("current", {})
		# 终局红线先看 stage >= 3，再按需读可选地点。
		if stage >= 3:
			var culprit_node: String = str(current.get("culprit_node", ""))
			var culprit_id: String = str(current.get("culprit_id", ""))
```

边界：

- 无异变时 `current == {}`，`culprit_node` 键不存在；用 `get(..., "")` 兜底。
- 阶段 1–2 与阶段 3 的 `culprit_node` 都是 String；内置剧本非空，自定义异变默认 `"eientei"`。
- `is_incident_active()` 为 `false` 时不要读 `current` 的必填字段。
- 异变 MOD 自己的 `get_npc_current_node()`（`:1100-1111`）也用 `get_incident_stage() >= 3` 做终局判断，和上面的写法一致。

## 3. 探针 3：`memory_hooks` 日期格式

### 3.1 样本与统计

样本分三组统计，不把重复快照当独立样本：当前存档 11 份 145 条；历史快照 10 份 129 条；旧档/备份 2 份 17 条。合计 291 条非空 `memory_hooks`。只统计结构与数量，未读取或输出原文。

| 形式 | 当前存档（145） | 历史快照（129） | 旧档/备份（17） | 合计（291） |
| :--- | ---: | ---: | ---: | ---: |
| `明日(第N天)` / `明天(第N天)` | 14 | 13 | 1 | 28 |
| 裸 `第N天`（无“明日/明天”） | 0 | 0 | 0 | 0 |
| `第N日` | 11 | 10 | 1 | 22 |
| 无日期旧钩子 | 120 | 106 | 15 | 241 |

当前存档占比：`明日(第N天)` 9.7%、`第N日` 7.6%、无日期 82.8%。`第N日` 在当前、历史、旧档三组里都只出现在带过去词的记录中（22/22 命中过去词），没有一条带未来语义。

### 3.2 正则误匹配结论

- 裸正则 `第(\d+)天` 会匹配到样本中的 28 条 `明日(第N天)`，也会匹配任何“第N天曾发生过某事”的过去式句子。
- 只加未来关键词（约/见/赴/回/找/还/交）不够：合成的过去式句子同样可能含“去/见”，6 条合成用例里有 2 条会被误收。
- 先判过去词可以做到 6/6 合成用例正确；但在真实样本上会误杀 8 条同时命中过去词的 `明日(第N天)` 候选。这 8 条的模板都是未来式，但本次没有逐条人工确认其语义，所以只记为“同时命中过去词”，不写成“有效约定被误杀”。
- 最稳的规则是**只匹配“明日(第N天)”/“明天(第N天)”模板**；样本中的日期型记录 100% 是这种写法，裸 `第N天` 为 0。`第N日` 一律视为过去记录，不参与过期判断。

### 3.3 v1.1 建议

- 过期匹配使用 `(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]`，不要用裸 `第(\d+)天`。
- 不把 `第N日` 当未来约定；它是异变/结算的过去式记录。
- 若以后出现裸 `第N天` 的未来约定，再单独加“未来从句 + 排除过去词”的规则；当前样本不需要。
- 旧钩子不自动判过期或删除；只把明确模板命中的条目作为候选加权/提示，不写回存档。
- 现有 `director_engine.gd:55-98` 的 `hook_bonuses()` 只做角色名/ID 匹配与 `+4` 加分，不解析日期；v1.1 新增日期加权时应放在这个函数之外，避免改变 v1.0 的加分口径。

## 4. 探针 4：逐卡校验拒收 + 多文件卡包

### 4.1 当前实现边界

- `director_content.gd:50-72` 的 `_valid_card()` 校验合并后的单卡；`:74-106` 的 `events()` 一旦遇到未知键、坏字段或重复 ID，直接返回 `{}`（`:96`、`:101`），整份文件作废。
- `store.gd:68-87` 的 `content()` 只读单个文件；解析失败或校验失败时回退内置样卡，并写 `events_fallback invalid` / `characters_fallback invalid` 日志。
- `store.gd:39-58` 的 `log_line()` 明确只允许原因码、受限 ID 与数值，不写正文、路径、显示名或约定原文。新日志必须遵守这条。
- `store.gd:11` 的目录是 `user://mods`；`director_content.gd:4-5` 的文件名是固定的两个 JSON。

### 4.2 最小改动方案

**A. `director_content.gd`：增加逐卡报告，不改变严格入口。**

- 新增 `static func events_report(doc: Variant) -> Dictionary`：
  - 顶层与 `defaults` 仍按现有逻辑校验；顶层坏掉时返回 `{"error": "document"}`，由 `store` 决定是否回退样卡。
  - 逐卡校验；每张坏卡记 `{"index": i, "id": <可解析的 id 或 "">, "reason": <原因码>}`，好卡继续保留。
  - 原因码固定为 `unknown_key`、`invalid_card`、`duplicate_id` 三种；不要在日志里写卡标题或备注。
  - 返回 `{"pool": ..., "cards": [...], "rejected": [...]}`；空 `cards` 仍是有效配置。
- 保留 `events(doc)` 的严格语义：调用 `events_report()`，只要 `rejected` 非空就返回 `{}`，保证 v1.0 调用方行为不变。
- 把 `_valid_card()` 的检查抽成 `_card_reason(c) -> String`，`_valid_card()` 改为 `return _card_reason(c) == ""`，避免两套校验逻辑漂移。

**B. `store.gd`：主文件 + 卡包目录合并。**

- 新增常量 `PACKS_DIR := "gensokyo_director_packs"`，实际目录 `user://mods/gensokyo_director_packs/`。
- `content(Content.EVENTS)` 的加载顺序：
  1. 主文件 `gensokyo_director_events.json`（保持现有优先级）。
  2. 卡包目录内 `*.json`，按文件名排序后依次加载；每个卡包是一个完整的 events 文档（`defaults` 可选 + `cards` 必填），复用同一个 `events_report()`。
- 去重策略：**先到先得**。主文件先占 ID；卡包之间按文件名排序，后出现的同 ID 卡记 `duplicate_id` 并拒收。不要静默覆盖：账本按卡 ID 记冷却，覆盖会让同一 ID 在旧冷却下换语义。
- 全局池参数只取主文件的 `pool`；卡包里的 `stranger_cap` / `idle_share` / `familiarity_*` 不参与全局合并（可记一次 `pack_pool_ignored`），避免一个卡包改变整个 MOD 的节奏。卡包自己的卡片默认值仍可作用于该包内的卡。
- 热加载：每次 `content()` 调用扫描目录，按文件名读取文本并与缓存比较；文本变化才重新解析。与主文件当前的“改完保存下回合生效”一致。
- 日志格式（只写原因码、序号、受限 ID，不写文件名/标题/备注/路径）：
  ```text
  events_card_reject card=<id|-> reason=<unknown_key|invalid_card|duplicate_id>
  pack_reject pack=<排序序号> card=<id|-> reason=<...>
  pack_empty pack=<排序序号>
  pack_pool_ignored pack=<排序序号>
  ```
  卡包用排序序号而不是用户文件名，避免把用户自取的卡包名写进日志。
- 主文件缺失时保持现有行为：写内置样卡到主文件，再合并卡包。卡包顶层坏掉时只跳过该包，不回退主配置。

### 4.3 边界与代价

- 卡包内单卡坏掉只拒收该卡；整包顶层坏掉只跳过该包；主文件顶层坏掉才回退样卡。
- 删除卡包里的某张卡不会删除账本里的旧冷却记录；记录仍在，但该卡不再进入候选，不会误触发。不要自动清理，因为同名卡可能随卡包重新加回。
- 卡 ID 改名等于新卡，旧冷却不会继承；README 需要写明。
- 改动面估计：`director_content.gd` 约 40~60 行， `store.gd` 约 50~70 行；`director_engine.gd`、`notes.gd` 不需要改。改动仍属 L3，按项目规矩先升 `SPEC.md` 再动代码。
- 不建议在 v1.1 做“卡包覆盖主文件同 ID 卡”的能力；如果以后要做，必须同时设计账本迁移，否则旧冷却会挂在新语义上。

## 5. 残余风险

- 探针 1 只覆盖原生 `GameState.apply_turn_result`，没有覆盖绘卷总线、PromptBuilder 与 AI 代理的完整链路；正式发布前补一次实机回合。
- 探针 2 的实测用的是已装异变 MOD v0.4 的包装脚本；换版本后需重新核对 `get_incident_stage()` 的 85/40 阈值与 `current` 键集。
- 探针 3 的样本来自 23 份近期存档，不能代表所有玩家；日期规则按“明日(第N天)”窄匹配，遇到新写法应先用只读统计验证再放宽。
- 探针 4 是改动面评估，未写代码；实际实现后必须补 Godot 4.7.2 无头用例，覆盖坏卡、重名、空包、热加载与主文件回退。
