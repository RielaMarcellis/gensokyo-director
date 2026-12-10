# gensokyo-director（幻想乡动势）

《东方幻想乡沙盒》（Godot 4.7.2 + 东方幻想绘卷框架 v2 模式 A）的随机事件导演 MOD。  
以**规则决定「发生什么」，AI 决定「怎么演」**：在不破坏原版存档、不篡改名单锁立绘管线的前提下，为角色注入主动来访、约定催办、试药、传闻与场外动势。

---

## 1. 安装与启用

1. 将发布产物 `dist/gensokyo_director.pck` 放入游戏目录的 `mods/` 文件夹下（若之前装过测试包 `gensokyo_director_phase12_test.pck`，请先删除旧包）。
2. 启动游戏与绘卷框架，确认 `GensokyoDirector` 处于启用状态（按 `F12` 可在 MOD 管理器中随时总控开关）。
3. 进入游戏后，右侧栏 `RightPanel` 会自动挂载可折叠的 **「事件导演」** 卡片。

---

## 2. 游戏内面板操作（4 项核心控件）

- **总开关（启用 / 暂停）**：暂停后停止所有回合触发与人员拉入，但卡片保留在右侧栏（可随时再点开）；若通过 `F12` 禁用本 MOD，则卡片完全隐藏且零写入。
- **来访频率（低 / 中 / 高）**：
  - `低`：冷却 `360` 分钟（6 游戏小时），每日上限 `1` 次
  - `中`（默认）：冷却 `180` 分钟（3 游戏小时），每日上限 `2` 次
  - `高`：冷却 `90` 分钟（1.5 游戏小时），每日上限 `3` 次
- **只读状态区**：实时显示今日已触发次数、下次可触发时刻，以及当前临时在场的导演来访者。
- **「清空临时在场」紧急按钮**：一键请走导演拉来的临时访客并同步刷新舞台立绘（保留同行角色、玩家原著角色与其他 MOD/AI 拉入的角色），同时附带一句防对话惯性的退场提示。

---

## 3. 外置自定义口子（免重打包，改完保存即热加载）

首次运行后，MOD 会在游戏存档目录 `user://mods/` 下生成以下文件：

| 文件名 | 用途 |
| :--- | :--- |
| `gensokyo_director_config.json` | 总开关与频率档位配置（也可直接在右侧栏面板切换） |
| `gensokyo_director_events.json` | **自定义事件卡库**（改完保存，下回合自动热加载） |
| `gensokyo_director_characters.json` | **角色性格标签与展示名映射表**（改完保存，下回合自动热加载） |
| `gensokyo_director_state.json` | 按世界指纹分槽的独立冷却与来访账本（不污染原版存档） |
| `gensokyo_director_debug.log` | 本地排查日志（记录每回合跳过原因、Top-3 候选打分与衰减明细） |

### 自定义事件卡字段速览（`gensokyo_director_events.json`）

文件顶层包含 `defaults`（全局池参数与卡片默认值）与 `cards`（事件卡数组）。**MOD 启用严格白名单校验，请勿写入未定义字段，否则整份配置会被安全拒收并回退默认。**

- **`defaults` 全局池参数与默认值**：
  - `stranger_cap`（默认 `0.3`）：陌生人出现概率上限
  - `idle_share`（默认 `0.15`）：轮空/静默份额
  - `familiarity_half`（默认 `5.0`）、`familiarity_floor`（默认 `0.3`）：熟悉度权重衰减参数
  - 卡片默认继承项：`type`（`"visitor_arrival"`）、`enabled`（`true`）、`base_weight`（`24.0`）、`salience`（`10`）、`cooldown_mins`（`90`）、`base_turns`（`5.0`，停留基础回合数）、`when`（`{}`）、`weight_modifiers`（`[]`）、`appointment`（`false`）
- **单卡 `cards[]` 支持字段**：
  - `id`：唯一 ASCII 标识符（必填，≤64 字符）
  - `title`：卡片标题（字符串）
  - `type`：`"visitor_arrival"`（角色来访）或 `"offstage"`（场外动静/传闻，纯导演备注，不调 `spawn_rumor`）
  - `enabled` / `base_weight` / `salience` / `cooldown_mins` / `base_turns` / `appointment`：可覆盖 `defaults`
  - `when`：触发条件对象，**仅支持 5 个键**：`need_met`（bool，仅限见过面的人）、`ids`（角色 ID 数组）、`any_tags`（命中任一性格标签）、`exclude_tags`（排除性格标签）、`locations`（地点 ID 数组）
  - `weight_modifiers`：权重修正数组，项格式为 `{"if_tag": "标签名", "op": "add" | "factor", "val": 数值}`
  - `director_note`：交给 AI 的导演备注模板（必填；**当前占位符仅支持 `{char_name}`**，不支持 `variants` 随机池）

### 与现有 MOD 配合提示

- **依赖名单锁补丁（`CastSyncFix`）**：导演会先写 `scene_presence_overrides`，并在备注中要求 AI 在 `cast_sync_cast` 中列出角色 ID，由名单锁统一对齐立绘与在场态；卸载或升级名单锁后建议重测一回合。
- **异变终局配合**：红线锁默认拦截弹幕战、终局/特殊场景标记、私室/亲密场景与在场 ≥3 人，但不会自动感知外部异变扩展包 MOD 的自定义终局阶段；进入终局剧情前建议在右侧栏临时切至「低」频率或点击「暂停」。

---

## 4. v1.0 交付基线

- **锁定提交**：`commit:68b5148`（`SPEC.md v1.1`）
- **成品包**：`dist/gensokyo_director.pck`（`100,756` 字节，PCK v4 / Godot 4.7.2 / `flags=2`）
- **SHA256**：`0425f12faded11259dbf11b2e2cc89787c97a47ab9465292fe1be789d6678990`
- **离线验证**：Godot 4.7.2 无头 6 套测试共 `24,692` 项断言 `0` 失败，隐私扫描 `privacy_hits=0`。

---

## 5. v1.1 后续规划（待立项，不在 v1.0 范围）

- **事件卡便捷导入**：支持更方便地批量导入 / 校验外部事件卡包（如一键导入单包、冲突检测与合并），降低内容包制作门槛。
- **外接 MOD 联动接口**：预留标准化的跨 MOD 联动口子（事件钩子 / 外部条件注入 / 联动回调），方便其他社区 MOD 接入导演调度。
