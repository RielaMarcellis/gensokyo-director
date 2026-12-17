# SPEC_v1_4_CONTENT_PACK.md（gensokyo-director v1.4 191 卡内容包规格 · 已批准定稿）

- **版本**：`v1.4-content`（已批准锁定）
- **定位**：定义 67 角色 191 张专属事件卡内容包（含负好感恶作剧级小报复卡，放置于 `user://mods/gensokyo_director_packs/`）的数据 Schema、档位规范、原著防 OOC 文案规范与自动化校验门禁。
- **与引擎边界**：本文件**不定义引擎算法或数值常量**；所有数值映射（权重、冷却分钟数、单地点上限、门禁概率）均由 `SPEC_v1_4_ENGINE.md` 中的唯一配置表管理。

---

## 1. 内容包目录与文件拆分

- 存放路径：`user://mods/gensokyo_director_packs/`
- 文件组织：按势力/区域拆分为多个独立 JSON 文件（如 `pack_hakurei_shrine.json`、`pack_scarlet_devil.json`、`pack_mischief_negative.json` 等，单包便于独立校验与维护），统一遵循下方单卡 Schema。
- 试点基准迁移：原有 `reimu_track_b_benchmark_v1_4.json`（12 张灵梦试点卡）须按本规格剥离硬编码 `base_weight` / `cooldown_mins`、补齐同框卡的 `required_co_present` / `optional_co_present` 后，作为首批基准内容包入库。

---

## 2. 单卡 JSON Schema 规范（严格禁止裸魔法数字）

每张 Track B 专属卡必须包含以下字段：

| 字段 | 类型 / 枚举 | 必填 | 规则说明 |
| :--- | :--- | :---: | :--- |
| `id` | `String`（合法标识符） | 是 | 全局唯一，建议格式 `<char_id>_c<3位编号>_<短slug>` |
| `track` | `"signature"` | 是 | 固定填 `"signature"` |
| `title` | `String`（≤24 字） | 是 | 简洁中文事件名，不向玩家系统播报 |
| `rarity_tier` | `"common" \| "uncommon" \| "rare" \| "landmark"` | 是 | 语义稀有度档位，由引擎配置表映射权重；**禁止手写 `base_weight`** |
| `cadence_tier` | `"short" \| "medium" \| "long" \| "once"` | 是 | 语义冷却档位，由引擎配置表映射冷却分钟数；**禁止手写 `cooldown_mins`** |
| `max_triggers` | `int`（`0` 或正整数） | 否 | `1` / `2` 表示全周目终身限次；省略或 `0` 表示不限次 |
| `when.ids` | `Array[String]`（长度 **必须为 1**） | 是 | **单主体锁定**：每张专属卡只锁 1 名主触发角色，杜绝 `{char_name}` 串台与多行权重膨胀 |
| `when.locations` / `time_slots` / `seasons` | 合法节点/时段/季节枚举 | 按需 | 时段仅限 `morning/noon/afternoon/evening/night`；季节仅限 `盛夏/深秋/寒冬/早春` |
| `when.max_affection` | `float \| int` | 否 | 负好感门控（如 `-1` 表示仅好感 `< 0` 时触发）；用于负好感恶作剧级小报复卡 |
| `required_co_present` | `Array[String]` | 否 | 必选在场配角（不得含 `when.ids[0]`）；缺人由引擎硬拦截 |
| `optional_co_present` | `Array[String]` | 否 | 可选在场配角（不得含 `when.ids[0]`）；缺人自动走单人表现变体 |
| `director_note` | `String`（≤260 字） | 是 | 遵循下方“防 OOC 与防报菜名规范”，预留预算给 `{agenda}{last_memo}{pending_promise}` 与 `world_hook`（总长严格 ≤ 650 字） |
| `variants` | `Array[Dictionary]` | 否 | **仅允许表现层覆盖**（`title` / `director_note` / `soft_move`），严禁出现任何规则/门槛/限次字段 |

---

## 3. 原著防 OOC、负好感恶作剧红线与叙事文案规范

1. **原著锚点**：每张卡必须对照 `全67角色191张去重事件卡排列清单_v2_含原著防OOC对话.md` 核验角色口癖、人际立场与一设事实，禁止二创刻板印象覆写一设。
2. **禁止“报菜名”**：`director_note` 必须明确指示 AI“只挑 1–2 条最贴合当下场景的传闻或记忆自然带出，严禁把所有背景/备忘一次性全盘托出”。
3. **留活口、不抢玩家回合**：开场姿态保持柔和留白，结尾明确把接话、应门或决定的控制权交还给玩家，禁止替玩家点头、表态或强推剧情。
4. **同框描写与字段严格一致**：凡 `director_note` 明确点名某第二角色在场互动的卡，必须在 `required_co_present` 或 `optional_co_present` 中显式声明，严禁文案写两人对话却不填同框字段。
5. **负好感恶作剧小报复卡铁律**：凡配置 `when.max_affection < 0` 的卡片，必须固定 `cadence_tier: "long"`，且 `director_note` 严禁写入任何扣钱、扣体力、扣属性或强行冲突的指令，**严格限定在恶作剧/使绊子级别**（如隙间掉错路标、帝挖浅坑、影狼冷脸不配合等）。
6. **预算安全线**：单卡 `director_note` 正文 ≤ 260 字，确保经 `notes.gd` 拼装系统头、`{agenda}`、`{last_memo}`、`{pending_promise}` 与 `world_hook` 后总字符数始终 ≤ 650。

---

## 4. 内容包自动化校验与验收标准

每批内容包提交前必须通过自动化校验脚本（0 Error, 0 Warning）：
- **Schema 零违规**：0 张卡含裸 `base_weight` 或 `cooldown_mins`；0 张卡 `when.ids.size() != 1`；0 张卡在 `variants` 中夹带非表现层字段。
- **同框与恶作剧红线**：静态扫描文案提及的其他角色名，核对是否已配 `required_co_present` / `optional_co_present` 且无自引用；负好感卡全部核验 `cadence_tier == "long"` 且零数值修改指令。
- **字数与模板安全**：所有卡拼装后 ≤ 650 字符，无非法占位符。
- **抽样盲测**：按势力抽样跑独立盲测角色扮演检验（查 OOC、查报菜名、查抢回合），发现问题写入 `PLAYTEST_ISSUES.md` 分诊处理。
