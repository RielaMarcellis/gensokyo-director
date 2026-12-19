<div align="center">

<!-- 🖼️ 如把封面图放进 assets/ 目录，把下面 src 路径同步改成 assets/gensokyo_heartbeat_工坊封面_16x9.png 即可 -->
<img src="gensokyo_heartbeat_工坊封面_16x9.png" width="88%" alt="更真实的幻想乡：主动社交生态 封面" />

<h1>🌸 更真实的幻想乡：主动社交生态</h1>
<h3>Gensokyo Heartbeat</h3>

<p><b>以前是你在逛幻想乡；装上它，幻想乡开始主动来找你。</b></p>

<p>
  <img src="https://img.shields.io/badge/Version-v1.4.1-b03a2e?style=for-the-badge" alt="Version v1.4.1" />
  <img src="https://img.shields.io/badge/Game-幻想乡沙盒_V1.2.4+-3f51b5?style=for-the-badge" alt="幻想乡沙盒 V1.2.4+" />
  <img src="https://img.shields.io/badge/Framework-东方幻想绘卷_v2.0+-8e44ad?style=for-the-badge" alt="东方幻想绘卷框架 v2.0+" />
  <img src="https://img.shields.io/badge/Godot-4.7.2-478cbf?style=for-the-badge&logo=godotengine&logoColor=white" alt="Godot 4.7.2" />
</p>

<p>
  <img src="https://img.shields.io/badge/Save_Safety-不改原版存档_·_随时可卸-2e7d32?style=for-the-badge" alt="存档安全" />
  <img src="https://img.shields.io/badge/License-永久免费开源-d48806?style=for-the-badge" alt="永久免费开源" />
  <a href="https://mod.thsandboxworkshop.top/">
    <img src="https://img.shields.io/badge/Workshop-东方幻想绘卷_·_幻想工坊-c0392b?style=for-the-badge" alt="东方幻想绘卷 · 幻想工坊" />
  </a>
</p>

<p>
  <a href="#-这个-mod-解决什么问题">✨ 核心简介</a> &nbsp;·&nbsp;
  <a href="#-安装与上手">🚀 安装上手</a> &nbsp;·&nbsp;
  <a href="#-不是无脑随机借鉴经典大作的-ai-导演机制">🎬 导演机制</a> &nbsp;·&nbsp;
  <a href="#-v13-新特性空间一致性与在场通道重构">🌍 v1.3 新特性</a> &nbsp;·&nbsp;
  <a href="#-v14-新特性三层事件漏斗单池空签与-15-个内置卡包">🌌 v1.4 新特性</a> &nbsp;·&nbsp;
  <a href="#-核心体验">💫 核心体验</a> &nbsp;·&nbsp;
  <a href="#-跨-mod-联动可选不装也能正常玩">🔗 跨 MOD 联动</a> &nbsp;·&nbsp;
  <a href="#-diy-扩展接入第三方角色-mod--自写事件卡">🛠️ DIY 扩展</a> &nbsp;·&nbsp;
  <a href="#-后续计划v13-规划中">🗺️ 后续计划</a>
</p>

</div>

> *给NPC装上一颗真正会跳动的心脏——让她们告别原地待机，熟人顺路登门、生面孔擦肩破冰、街角自有风声。*

> [!IMPORTANT]
> - **适用游戏**：《幻想乡沙盒》V1.2.4+（PC 端）
> - **前置必需**：**东方幻想绘卷框架 v2.0+**（通过框架标准接口挂载，不覆盖原版脚本；未安装时启动会弹窗提示并自动停用）
> - **配套工坊**：[东方幻想绘卷 · 幻想工坊](https://mod.thsandboxworkshop.top/)
> - **存档安全**：**不修改原版存档，随时可卸载**

---

## ✨ 这个 MOD 解决什么问题？

在原版沙盒里，只要你不主动去敲门，哪怕和你关系再铁的角色，大多数时候也只能在后台原地待机。而单靠提示词让 AI 自由发挥“偶遇”，又很容易演成满屏路人强行尬聊、角色赖着不走、立绘乱跳，破坏游戏的体验。

本 MOD 在后台负责安排偶遇与社交节奏，**正文里没有任何系统弹窗或播报**。你可能只是在人里喝茶，或在神社檐下发呆，下一秒熟悉的声音就顺着风搭了话——聊完几句，她又自然地找借口告辞，**把一个真正自己运转的幻想乡还给你**。

```mermaid
flowchart LR
    A["⏳ 空闲回合计数"] --> B["🛡️ 安全门禁与情境打分"]
    B --> C["🎲 熟人 / 生面孔抽签"]
    C --> D["🍵 无弹窗自然入场互动"]
    D --> E["👋 聊罢告辞 · 进入冷却"]
```

<!-- 🎬 录好实机演示视频或截图后，可以直接拖进 GitHub Issue 输入框生成链接，贴在这里展示：
## 🎬 实机效果预览
（把 GitHub 生成的 .mp4 链接单独粘在一行，就会自动变成原生播放器）
-->

---

## 🚀 安装与上手

### 1. 完整一键版（推荐，工坊一键安装即满血）
1. 直接在 [东方幻想绘卷 · 幻想工坊](https://mod.thsandboxworkshop.top/) 一键安装，或从 GitHub Releases 下载 **`gensokyo_director.pck`**（无需解压）放进游戏目录的 `mods/` 文件夹（如装过旧版测试包请先删除）。
2. 启动游戏，按 `F12` 确认 `GensokyoDirector` 已开启，右侧栏会自动出现可折叠的控制卡片。
3. **开箱即含原版 37 角色社交网 + v1.4 的 14 个内置卡包（168 张事件卡）+ 4 张保底基础卡**：首次启动会自动释放可编辑的角色表与内置卡包到存档目录的 `user://mods/`（Windows 一般在 `%APPDATA%\Godot\app_userdata\<游戏名>\mods\`）；**如果你之前已有自定义配置，绝不会被覆盖**。

### 2. 纯净轻量版与独立模板（DIY 玩家可选）

> [!TIP]
> 如果你打算完全从零自建卡池、不想自动释放原版 37 角色配置，Releases 另提供仅内置 4 张保底日常卡的 **`gensokyo_director_lite.pck`**（与完整版二选一安装，勿同时放进 `mods/`）。

- 如需随时重置或单独查阅原版 37 角色 + 22 张基础事件卡，可从 Releases 下载独立模板 **`public_vanilla_pack.zip`**（v1.4 的 14 个卡包已内置完整版，此模板用于重置/查阅基础表），将解压出的 `gensokyo_director_characters.json` 和 `gensokyo_director_events.json` 放进 `user://mods/`，**不用重启、不用重新打包**，下一回合自动生效。

### 3. 右侧面板与频率档位

- **总开关**：一键切换「启用 / 暂停」（暂停后卡片留在侧栏，随时能重开）。
- **状态速览**：显示今日已触发次数、剩余冷却或就绪状态、当前访客以及最近一次跳过原因。
- **清空临时在场**：一键请走本 MOD 叫来的临时访客，**不会误伤**同行伙伴、原版剧情角色或其他 MOD 叫来的人。

| 频率档位 | 空闲触发间隔（按无访客回合计数） | 每日触发上限 | 推荐场景 |
| :---: | :--- | :---: | :--- |
| **`低`** | 每 **8** 个空闲回合后开始刷新 | 最多 **1 次 / 日** | 偏爱安静独处、偶尔串门的慢节奏长篇档 |
| **`中`（默认）** | 每 **5** 个空闲回合后开始刷新 | 最多 **2 次 / 日** | 日常与社交最均衡的推荐档位 |
| **`高`** | 每 **3** 个空闲回合后开始刷新 | 最多 **3 次 / 日** | 喜欢热闹、希望熟人常来走动的存档 |

---

## 🌍 v1.3 新特性：空间一致性与在场通道重构

> 解决“普通人类半夜被瞬移进永远亭”“博丽巫女顺路路过避世妖怪”等空间一致性破防问题；既有底层权重公式与节奏参数保持不变。

- **先定人，再配卡**：每位候选角色先经过一次 `presence_of` 在场通道分流，按“物理铁律 → 本地身份 → 熟人邀请 → 外地访客”单行道依次判定，互斥归入 `local` / `invited` / `traveler` 三态；生病、战斗、别处行程中或正在客房/私室歇息的角色会被物理铁律直接排除，任何事件卡与关系都无法穿透。
- **地点档案单一真源**：48 个已验证地点节点的开放/闭塞属性、实力门槛、同城生活圈与私宅屋主统一收口到 `nodes` 配置；未登记的第三方地图节点默认按 `open`、`max_tier: 5` 处理，避免误杀。
- **闭塞地点分流与原著白名单**：偏僻秘境只允许本地人自然偶遇；`purposeful` 专程来访在闭塞节点受本地加权与熟人/外地访客分桶占比封顶约束；华扇宫、地灵殿、红魔馆内部启用原著访客白名单，仅放行本地、熟人与白名单访客。
- **私室与熟人圈收口**：`owner_circle` 仅认房主本人双向 `close_to`，不再把同 `bind_node` 居民或单向熟人算作私室主人圈；同行者与路人立绘不会授予 `invited`。
- **`exempt_nodes` 定点豁免**：角色档案可为特定角色声明常去地点（如 `char_yukari_th07` 的 `hakugyokurou`），在这些地点视同 `local` 豁免“宅居”等惩罚标签。
- **事件卡三态 `encounter` 与异地隐藏 `{agenda}`**：事件卡支持 `casual` / `purposeful` / `special` 三态与 `when.outdoor_only` 室内外门控；非本地在场时按配置隐藏角色手头事 `{agenda}`，避免 AI 硬编“顺路路过”的老家日常；旧 `appointment` 字段仍可读取以兼容旧自定义卡包。
- **浸入感总开关**：`immersion.enabled` 可关闭整套在场分流、夜间门禁与偶遇门控（只保留物理铁律）；`pending_power_tier`、`curfew_min_tier`、`nocturnal_tag`、闭塞倍率/封顶、`hide_nonlocal_agenda`、歇息关键词等均可在配置中调整。

---

---

## 🌌 v1.4 新特性：三层事件漏斗、单池空签与 14 个内置卡包

> v1.4 在 v1.3 的空间一致性之上重做了事件抽取的底层：先判层、再抽签、最后结算；专属事件不再被日常卡稀释，空签也不会无限连。

- **三层优先级漏斗**：`reactive`（瞬时钩子）→ `signature`（角色专属）→ `ambient`（日常填充），每层独立配额与冷却；反应/专属卡优先，日常卡只在余量里补位。
- **CK3 单池空签槽与永久账本**：以 `nothing_weight` / `rest_mult` / `pity_div` 单一真源替代旧两段式门禁；连续空签递减 `pity_div`，把专属事件保底抬回来；`card_triggers` / `consumed_hooks` 永久账本与回放裁剪隔离，终身限次与读档回退不再冲突。
- **事件/状态解耦与全局时间坐标**：`reactive` 层只消费瞬时钩子（原生 `memory_hooks` + 外部信箱）；记忆与钩子按全局 `total_mins = day×1440 + mins` 记账，跨房 `hist_len` 不再误杀。
- **14 个内置内容卡包（168 张卡）**：按地点/场景拆分的 14 个事件包直接内置在完整版 pck；安装即含 37 角色社交网 + 168 张 v1.4 事件卡 + 4 张保底基础卡。外部卡包仍可热加载。
- **可观测性与单一真源**：`debug.log` 补齐 `track` / `location` / `hook_id` / `nothing_w` / `miss_streak` / `reactive_cap`；调参与叙事模板外置，Option B 去硬编码。
- **v1.3 全部保留**：空间一致性、闭塞地点分流、原著白名单、私室熟人圈、`encounter` 三态、异地隐藏 `{agenda}`、浸入感总开关继续生效。

> 已知问题（已转 v1.5）：PT-005、PT-201、PT-103~105、PT-202；不影响安装与主要玩法，详见 `PLAYTEST_ISSUES.md` / `v1.5_BACKLOG.md`。

---

## ⬆️ 从 v1.2.x 升级与兼容说明

- **存档兼容**：本 MOD 不修改《幻想乡沙盒》原版存档；独立账本 `user://mods/gensokyo_director_state.json` 仍沿用 `version: 1` 结构，v1.2.x 的冷却、来访与流言/口味记录可直接沿用，读档回退仍会自动回滚。
- **旧配置兼容**：`gensokyo_director_config.json` 中若仍保留旧版 `remote.regions`，读取时会按低优先级并入对应地点的 `cluster`（若 `nodes` 中已显式配置 `cluster` 则以显式值为准），不会报错；缺失的新 `nodes` / `immersion` 键会逐键回退默认值。
- **旧双表如何处理**：完整一键版只在 `user://mods/` 下**尚无对应文件**时自动释放内置默认双表，**不会覆盖**你已有的 `gensokyo_director_events.json` / `gensokyo_director_characters.json`。旧版 v1.2.x 双表仍可正常加载：缺少 `encounter` 的旧卡按默认 `purposeful` 处理、缺少 `when.outdoor_only` 按 `false` 处理、旧 `appointment` 字段继续兼容；角色缺少 `power_tier` 时回退读取游戏本体角色卡的原生实力档位（再缺省按 `pending_power_tier: 5`），缺少 `exempt_nodes` 视为空数组。若想获得 v1.3 的完整卡面标注（`casual` / `special`、`outdoor_only`、场外卡地点限制、文案微调）与 `char_yukari_th07` 的 `exempt_nodes`，请先备份旧双表，再删除旧文件让完整版重新释放，或用新版 `public_vanilla_pack.zip` 覆盖；`gensokyo_director_packs/` 里的自定义卡包可继续保留。
- **旧双表自动迁移/提示机制**：待确认（当前代码仅保留旧文件、不自动改写；是否在后续版本提供自动迁移或游戏内提示待定）。

---

## 🎬 不是无脑随机：借鉴经典大作的 AI 导演机制

很多随机事件插件玩久了会腻，因为本质上只是在掷硬币。为了让长篇存档越玩越自然，本 MOD 的抽签与节奏设计参考了几款经典策略与模拟游戏的导演思路：

| 灵感来源 | 本 MOD 中的落地机制 |
| :--- | :--- |
| **《王国风云 3 (Crusader Kings 3)》**<br>留白机制 | 熟人都在冷却时**宁可空着这一回合**，也不会硬塞不合时宜的生面孔凑数。 |
| **《环世界 (RimWorld)》**<br>呼吸感节奏 | 参考卡桑德拉叙事者的冷却设计，**等上一位访客离开后**才重新开始数空闲回合，不会刚送走一个、下回合立刻又来堵门。 |
| **《模拟人生 (The Sims)》**<br>情境打分 | 结合关系、性格与当前场景氛围综合打分，并按规则拦截不合理情况（如洗浴场景严格按性别与在场状态过滤），公共街市、私人起居室和私汤各有分寸。 |
| **《求生之路 2 / DOTA 2》**<br>动态规则与话题库 | 同一张事件卡会按时间、室内外、是否已有往来切换写法；重要事件优先于日常寒暄；角色自带手头小事队列，**长篇玩上百天也不容易复读**。 |
| **《矮人要塞 (Dwarf Fortress)》**<br>流言淡化 | 街巷流言会随时间和提及次数自然降温，**单次拜访最多带一条风声**，不刷屏。 |

---

## 💫 核心体验

### 🤝 关系越熟越常来，也给新面孔留机会
- **熟人优先，陌生人有度**：共同经历越多，越容易顺路来找你；刚打过一次照面的，重逢不会突然自来熟；素未谋面的角色依然有破冰偶遇，但控制了陌生人比例，不会把老熟人挤没。
- **单人冷却防堵门**：刚串过门的角色会进入单人冷却，不会天天堵门。

### 🍃 跟着幻想乡的季节、异变与流言起伏
- **世界状态联动**：自动读取当前季节、异变状态与街巷流言，相关事件和风声会随局势自然起伏。
- **远道访客与口味贴合**：支持低频的远道访客，也会在饮食相关事件里贴合角色的口味偏好。
- **不抢原版日程戏份**：角色正处于正式日程赴约窗口时，导演会自动退让不抢戏。

### 🎭 懂分寸、不替你做决定
- **拒绝 OOC 与强行甜宠**：初见只从招呼开始，不虚构旧事；好感为负或有芥蒂的角色会保持克制，不硬写甜宠。
- **选择权完全归你**：留不留茶、去不去赴约，都由你自己回复决定，拦住 AI 替主角点头的毛病。
- **来去自然不赖场**：聊到合适火候自然告辞；切图或离场后会撤回临时来访标记，不赖场也不误伤其他角色。

### 🛡️ 该退让时安静隐身，主力长篇档放心用
- **智能安全门禁**：遇到弹幕战、重要剧情/结局、亲密回合、AI 拒答/空回复或屋里人已经很多（总立绘上限 6）时，**自动跳过且不扣当天次数**。
- **顺手不浪费额度**：默认支持到达新地点当回合直接开始刷新；因赶路或屋里人多跳过的回合仍会推进空闲计数；如果角色还没来得及露面你就切地图或读档了，这次不算数、不浪费当天额度。
- **外观与开关无缝适配**：右侧卡片自动适配绘卷的**日间宣纸 / 暗夜深墨**皮肤；按 `F12` 关闭后卡片隐藏、立刻停止生效。
- **独立存档、读档同步回退**：所有状态独立保存在 `user://mods/gensokyo_director_state.json`，不碰原版存档；读档回退时，冷却和来访记录也会自动跟着回退。

---

## 🔗 跨 MOD 联动（可选，不装也能正常玩）

本 MOD 可完全独立运行。如果你同时装了以下 MOD，会自动开启只读联动；没装时不会报错：

| 联动 MOD | 联动效果 | 未安装时 |
| :--- | :--- | :--- |
| **《幻想乡动态异变录》**<br>（含原创异变扩展包） | 自动识别异变是否爆发与当前阶段；异变期间放宽远道访客、提高相关风声与事件权重，并避免异变黑幕违和串门 | 自动跳过，无影响 |
| **《幻想美食纪行》** | 自动读取角色的料理与饮品偏好，分吃食、拎酒小酌的对话更贴合人设 | 自动改用内置口味库 |

---

## 🛠️ DIY 扩展：接入第三方角色 MOD & 自写事件卡

> [!NOTE]
> **零代码、免重打包、热加载**：所有角色配置和事件卡都在 `user://mods/` 下用 JSON 热加载，保存后下一回合立即生效。写错格式时，单条异常配置会被自动跳过（严重损坏时回退默认配置），并在 `user://mods/gensokyo_director_debug.log` 里记录原因，**不会让游戏崩溃**。

### 1. 接入第三方角色 MOD
装了新角色 MOD 后，哪怕不改任何配置，导演也能自动识别她们并用通用事件卡抽中。如果想给她们加上专属性格标签、挚友圈和日常手头事，编辑 `user://mods/gensokyo_director_characters.json` 即可。

<details>
<summary><b>📄 点此展开：角色配置 JSON 示例与字段说明</b></summary>

先查清角色的 `char_id`（看该角色 MOD 的说明文件或游戏存档，例如 `char_marisa_th06`、`char_reimu_th06`），然后往 `"characters"` 对象里加一条：

```json
"char_your_mod_id": {
  "enabled": true,
  "gender": "female",
  "tags": ["文艺雅趣", "猎奇", "乐于助人"],
  "trait_stay_mult": 1.0,
  "close_to": ["char_reimu_th06", "char_marisa_th06"],
  "agenda": [
    "整理刚收进店里的几卷来历不明的古书",
    "去人里街头打听最近新流传的怪谈",
    "给店门前的旧灯笼换一层新宣纸"
  ]
}
```

支持以下字段（最后两项为 v1.3 可选新增）：
- `enabled`（bool）：是否允许被抽中，设为 `false` 可彻底屏蔽该角色来访。
- `gender`：`"female"` 或 `"male"`。
- `tags`（字符串数组）：性格标签，用于匹配事件卡条件和权重。常用标签：`爱热闹`、`爱搞事`、`嗜酒`、`吃货`、`猎奇`、`乐于助人`、`文艺雅趣`、`手工匠人`、`音乐演艺`、`爱试药`、`正事`、`宅居`、`地底`、`孩童心智`、`禁足`（带 `禁足` 标签的角色默认不触发通用外出卡）。
- `trait_stay_mult`（数值）：停留回合倍率（如爱凑热闹 `1.4`，忙着办正事 `0.7`，常规 `1.0`）。
- `close_to`（角色 ID 数组）：挚友/熟人圈。
- `agenda`（字符串数组，每条 ≤ 30 字）：角色平时手头在忙的 2–4 件具体小事，模板里带 `{agenda}` 时会随机挑一条给 AI 当开场引子；当角色在非本地地点在场且开启 `immersion.hide_nonlocal_agenda` 时，`{agenda}` 会被自动隐藏。
- `power_tier`（可选，整数 `0..5` 或 `"T0".."T5"` 字符串）：覆盖游戏本体角色卡的原生实力档位；不填时读取原生 `power_tier`，仍缺失则按 `immersion.pending_power_tier`（默认 `5`）保守兜底。
- `exempt_nodes`（可选，节点 ID 字符串数组）：该角色在这些地点视同本地人，豁免“宅居”等惩罚标签（例如 `["hakugyokurou"]`）。

</details>

### 2. 自己写新事件卡
推荐在 `user://mods/` 下新建 **`gensokyo_director_packs/`** 文件夹，把自己写或别人分享的 `.json` 卡包直接丢进去自动合并加载（不用改主文件，更新不互相覆盖）；也可以直接往 `user://mods/gensokyo_director_events.json` 的 `"cards"` 数组里追加。

<details>
<summary><b>🃏 点此展开：事件卡完整 JSON 示例与字段说明</b></summary>

```json
{
  "id": "eirin_medicine_trial_demo",
  "title": "永远亭的试药委托",
  "type": "visitor_arrival",
  "enabled": true,
  "base_weight": 20,
  "salience": 10,
  "cooldown_mins": 360,
  "base_turns": 3,
  "appointment": false,
  "season_affinity": ["深秋", "寒冬"],
  "when": {
    "ids": ["char_eirin_th08"],
    "need_met": false,
    "time_slots": ["morning", "afternoon", "evening"]
  },
  "director_note": "{char_name}带着一支标签手写的试制小瓶顺路找来，态度克制地询问主角是否愿意协助试药。是否答应完全交给玩家决定。{agenda}",
  "variants": [
    {
      "when": { "has_memo": true },
      "director_note": "{char_name}想起上次往来，带着改良后的试制小瓶来问玩家愿不愿意再搭把手。{last_memo}"
    }
  ]
}
```

- **必填字段**：
  - `id`：唯一英文/数字/下划线标识（≤ 64 字符）。
  - `title`：卡片标题（仅日志内部识别，不会在正文弹窗）。
  - `director_note`：给 AI 的导演提示，支持占位符 `{char_name}`、`{agenda}`、`{last_memo}`、`{pending_promise}`、`{arrival_reason}`。
- **常用可选字段**（不填则继承 `defaults`）：
  - `type`：`"visitor_arrival"`（角色来访）或 `"offstage"`（场外风声/动静，不拉角色入场）。
  - `enabled`、`base_weight`（基础权重）、`salience`（重要度）、`cooldown_mins`（单卡冷却游戏分钟数，整数 ≥ 0）、`base_turns`（基础停留回合数）、`appointment`（旧字段，仍可读取兼容；v1.3 起推荐用 `encounter`）。
  - `encounter`（v1.3，默认 `"purposeful"`）：`"casual"` 偶遇/顺路（仅室外，且仅开放节点或本地在场）、`"purposeful"` 专程来访、`"special"` 破格设定（可跳过 `inaccessible`，但不可跳过物理铁律 `unavailable` / `scheduled_elsewhere`）。
  - `time_slots` / `season_affinity` / `allow_culprit`（卡面时段、季节倾向、是否允许异变黑手触发）。
- **`when` 触发条件（仅支持以下 8 个键）**：
  - `need_met`（bool：`true` 仅限已认识角色；`false` 表示不限，不是“仅限陌生人”）。
  - `ids`（限定角色 ID 数组）、`any_tags`（命中任一标签）、`exclude_tags`（排除标签）、`locations`（限定地点 ID 数组）。
  - `time_slots`（可选值：`morning` / `noon` / `afternoon` / `evening` / `night`）。
  - `seasons`（可选值：`盛夏` / `深秋` / `寒冬` / `早春`）。
  - `outdoor_only`（v1.3，bool，默认 `false`）：设为 `true` 时仅室外可触发，室内/私室/未知一律拦截。
- **`weight_modifiers`**：权重修正数组，每项格式为 `{"if_tag": "标签名", "op": "add" | "factor", "val": 数值}`。
- **`variants`**：情境变体数组，每项包含 `when`（支持 `time_slots` / `has_agenda` / `has_memo` / `indoor`）和需要覆盖的 `director_note` 等字段。

</details>

### 3. 写完卡怎么测试
- **游戏内单次指定触发**：打开 `user://mods/gensokyo_director_config.json`，在 `"options"` 里临时加上 `"debug_force_next": true` 和 `"debug_card_id": "你的卡片id"`。下一个满足条件的回合会优先抽中这张卡，触发后自动重置为 `false`。
- **批量检查脚本**：源码仓库的 `tools/gensokyo_director_card_tester.py` 可以直接对你的 `events.json` 和 `characters.json` 做格式检查和模拟测试，帮你提前排查拼写错误或触发率失衡。

---

## ⚙️ 进阶配置与运行期文件

以下两个低频选项没有放进右侧面板，可在 `user://mods/gensokyo_director_config.json` 的 `"options"` 里手动修改，保存后下一回合生效：

- **`arrival_draw`（默认 `true`）**：换地图落脚当回合是否允许直接开始刷新；设为 `false` 则换图当回合必跳过。
- **`allow_intimacy_visitor`（默认 `false`）**：关闭时亲密回合完全不介入；开启后仅允许本体认证的恋人/配偶（`lover_id` / `lover_ids` / `spouse_id` / `spouse_ids`）在门外产生敲门、轻唤等可忽略动静，不会推门闯入，也不对其他角色生效。
- **`immersion`（v1.3 浸入感配置）**：`gensokyo_director_config.json` 的 `"options.immersion"` 可调整 `enabled`（总开关，默认 `true`）、`pending_power_tier`、`curfew_min_tier`、`nocturnal_tag`、`secluded_local_mult`、`secluded_invited_cap`、`secluded_traveler_cap`、`hide_nonlocal_agenda`、`rest_spot_keywords`、`rest_reason_keywords`、`local_exempt_penalty_tags`；`"options.nodes"` 可按节点 ID 覆盖 `access` / `max_tier` / `cluster` / `home_group` / `residents` / `visitor_mode` / `allowed_visitors` / `local_mult` / `invited_cap` / `traveler_cap`。

<details>
<summary><b>📂 点此展开：user://mods/ 目录下的运行期文件清单</b></summary>

| 文件名 / 目录 | 用途说明 |
| :--- | :--- |
| `gensokyo_director_events.json` | 主事件卡库与抽签参数 |
| `gensokyo_director_packs/*.json` | 多文件独立扩展卡包目录 |
| `gensokyo_director_characters.json` | 角色标签、挚友圈与日常手头事 |
| `gensokyo_director_config.json` | 面板开关、频率与进阶选项 |
| `gensokyo_director_state.json` | 独立冷却与来访记录（不修改原版存档） |
| `gensokyo_director_debug.log` | 本地排查日志（自动限体积轮转，不记录对话正文） |

</details>

---

## 🗺️ 后续计划

- [x] **按角色实力与常驻地限制可到达地点**（已在 v1.3.0 实现）：直接读取角色卡自带实力档位与老家设置，避免普通人类等低战力角色无故随机出现在永远亭、地灵殿、后户之国等高危或封闭秘境（保留老家与专属事件豁免）。
- [x] **普通人深夜出行限制**（已在 v1.3.0 实现）：避免非战斗型普通人在凌晨深夜随机满地图乱跑。
- [ ] **游戏内设置弹窗**：在右侧栏增加一个小设置入口，把进阶选项、门禁开关、单卡启停和当前角色 `char_id` 查询收进去，不用再手改配置文件。
- [ ] **一键导卡与可视化配置工具**：帮普通玩家一键装卡包，也方便创作者填空生成事件卡和角色配置并实时检查格式。

---

## 📜 文件校验与开源说明

| 发布包 | 说明 | SHA256 |
| :--- | :--- | :--- |
| **`gensokyo_director.pck`** | 完整一键版（Godot 4.7.2，内置 37 角色 + 14 个 v1.4 卡包（168 卡）+ 4 张保底基础卡，共 172 张） | `8bbec3a62894463ec26e7c00a044510ed54d5cdd79aafbb131a69286bd460979` |
| **`gensokyo_director_lite.pck`** | 纯净轻量版（Godot 4.7.2，仅内置 4 张保底日常卡，不自动释放） | `75f90a833ecf4cdf75fa345ad379386e43af3cf7a67c244f04daa97b2984fbe2` |
| **`public_vanilla_pack.zip`** | 基础模板（37 角色 + 22 张基础事件卡；v1.4 的 14 个卡包已内置完整版） | `1ab14b052122d7a2bc6d26e2e80fc19765803d78f1d83b1cc0df5b263d4cfd21` |

> [!CAUTION]
> - **免费开源声明**：本 MOD **永久免费开源**，唯一官方发布源为本 GitHub 仓库的 Releases 页面，严禁任何形式的付费倒卖或二次打包收费。
> - **第三方归属声明**：本 MOD 为第三方独立开源扩展，不包含任何游戏本体或框架文件；《幻想乡沙盒》与《东方幻想绘卷框架》相关名称及权利归其各自原作者所有。

<div align="center">

如果这个 MOD 让你的幻想乡更有意思，欢迎点个 ⭐ **Star**，遇到 bug 或有新点子直接提 **Issue**。

</div>
