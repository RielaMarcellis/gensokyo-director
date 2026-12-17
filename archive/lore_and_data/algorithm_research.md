# gensokyo-director 游戏导演与社交选人算法深度调研参考

- **整理日期**：2026-12-09
- **适用项目**：`gensokyo-director`（东方幻想乡沙盒 MOD，Godot 4 + 绘卷总线 v2 模式 A，纯 GDScript，不考虑手机端单文件适配）
- **用途**：供施工阶段直接复用成熟算法公式、防踩坑参数与数据驱动 JSON 结构，避免从零拍脑袋造轮子。

**口径覆盖声明（必读）**：本调研文档仅作开源算法与架构参考；**所有实际字段名、计算公式与参数口径一律以锁定版 `SPEC.md (v1.0)` 为唯一准绳**。本文原稿中出现的 `cooldown_turns`、Weibull / 社交电量告辞曲线与 IAUS 补偿公式均已废弃，严禁在施工中使用。

## 1. 可直接复用的成熟开源成品（GDScript / 轻量可直译）

| 开源项目 | 版本 / 语言 | 协议 | 可直接复用内容 | 适配注意点 |
| :---- | :---- | :---- | :---- | :---- |
| [Pennycook/godot-utility-ai](https://github.com/Pennycook/godot-utility-ai) | 100% GDScript | MIT | 完整 Dave Mark IAUS（考量轴、响应曲线、多维补偿打分、单元测试） | 剥离编辑器 Node/Inspector 外壳，保留纯算分与响应曲线函数。 |
| [rehhouari/WeightedChoice](https://github.com/rehhouari/WeightedChoice) | Godot 4 GDScript | MIT | AssetLib #2290 现成字典加权随机抽签 | 将内部全局 `randf()` 替换为传入 `RandomNumberGenerator` 实例（改 3 行）即可支持确定性种子防 SL。 |
| [wildwinter/storylet-framework](https://github.com/wildwinter/storylet-framework) | Python/JS/C#/C++ | MIT | `defaults` 继承、`redraw` 冷却、`useSpecificity` 特异性优先（约 200 行） | 无官方 GDScript 版，可按 Python/JS 核心 1:1 直译，零外部依赖。 |
| [YarnSpinner-Godot-GDScript](https://github.com/YarnSpinnerTool/YarnSpinner-Godot-GDScript) | GDScript | MIT | 官方 Saliency（显著性选优）与 Storylets 策略 | 勿引入整套 Yarn 语法运行时，仅参考显著性排序与平局抽签策略。 |
| [godot-cooldown-gds](https://github.com/JeanMariePrevost/godot-cooldown-gds) | Godot 4 GDScript | MIT | `ManualCooldown` 手动按回合推进思路 | 本项目直接用「下一可触发回合号」字典持久化，天然支持跨档清零。 |

## 2. 六大成熟游戏核心算法公式与一手出处

### 2.1 双通道分流 + 空事件池兜底（防「生面孔淹没熟人」与「稀有事件必出」）

- **出处**：[CK3 Wiki: Event modding](https://ck3.paradoxwikis.com/Event_modding)、[CK3 Wiki: Weight modifier](https://ck3.paradoxwikis.com/Weight_modifier)、[The Sims 4 首席 AI 架构说明](https://forums.ea.com/discussions/the-sims-4-general-discussion-en/qa-with-alleged-lead-ai-programmer-for-sims-4/292168)。
- **原理**：不要把熟人（如 8 人）与生面孔（如 80 人）混在同一个平坦轮盘里，否则生面孔靠人数优势必淹没熟人。先做顶层三通道抽签：
  - **熟人上门通道** $W_{\text{acq}}$：基础权重 `65`（仅当熟人池非空时启用；池内有待办/约定 Hook 时每条 `+15`，封顶 `+30`）。
  - **生面孔偶遇通道** $W_{\text{str}}$：基础权重 `20`（仅当生面孔池非空时启用；抽中后自动注入 `first_meet = true` 初见标记）。
  - **留白空池** $W_{\text{null}}$：基础权重 `15`（借鉴 CK3 `100 = 0`，防止其他事件冷却时稀有事件概率飙升至 100%）。

### 2.2 熟人池打分 + 反向近期衰减（防「头号熟人霸屏」）

- **出处**：[Stanford Generative Agents (arXiv:2304.03442)](https://arxiv.org/abs/2304.03442)、[a16z-infra/ai-town `constants.ts`](https://github.com/a16z-infra/ai-town/blob/main/convex/constants.ts)、[RimWorld HugsLib `InteractionWorker` 签名](https://gist.github.com/36cad6cf86ac7eaae3923c68475ae6d3)、[Stardew Valley Event_data](https://stardewvalleywiki.com/Modding:Event_data)。
- **熟悉度饱和曲线**（防老熟人线性膨胀）： $$F_i = 1 - e^{-0.25 \cdot n_i} \in [0, 1]$$ （$n_i$ 为累计互动次数，或直接由 `GameState.affection` 归一化兜底。）
- **按事件类型分流好感**（$O_i \in [0, 100]$ 归一化至 $[0, 1]$）：
  - 串门 / 赴宴类：$\phi_{\text{visit}}(O_i) = \text{clamp}(O_i / 100,\ 0,\ 1)$；
  - 催办 / 传话类：$\phi_{\text{errand}}(O_i) = 0.3 + 0.7 \cdot \text{clamp}(O_i / 100,\ 0,\ 1)$。
- **反向近期衰减 + 连庄惩罚**： $$D_{\text{rec}}(i) = \begin{cases} 0 & \Delta t_i < T_{\text{hard}} \\ (1 - \gamma^{,\Delta t_i - T_{\text{hard}}}) \cdot \rho^{k_i} & \Delta t_i \ge T_{\text{hard}} \end{cases}$$ 推荐初值：$T_{\text{hard}} = 2$ 回合（硬冷却禁闭），$\gamma = 0.75$（按回合平滑回血），$\rho = 0.65$（最近 10 次事件中每出现 $k_i$ 次打 65 折）。
- **熟人池单人权重**（CK3 顺序修正风格）： $$w_{\text{acq}}(i, e) = \max\Big(0,\ (B_e + 30 \cdot \phi_e(O_i) + 20 \cdot F_i + 45 \cdot H_{i,e} + 15 \cdot T_{i,e}) \cdot M_{\text{rel}}(i, e) \cdot D_{\text{rec}}(i)\Big)$$

### 2.3 事件卡显著性裁剪 + 多维打分防塌缩（IAUS Compensation Factor）

- **出处**：[Emily Short: Beyond Branching (2016)](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/)、[*Procedural Storytelling in Game Design* (*Voyageur*)](https://dokumen.pub/procedural-storytelling-in-game-design-1138595314-9781138595316.html)、[Dave Mark: Behavioral Mathematics for Game AI](http://www.matt-versaggi.com/mit_open_courseware/GameAI/BehavioralMathematicalforGameAI.pdf)、[L4D AI Systems (Valve, 2009)](https://steamcdn-a.akamaihd.net/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf)。
- **显著性裁剪**：仅保留 $S(e) \ge S_{\max} - \Delta$（推荐 $\Delta = 10$，独占事件 $\Delta = 0$）的候选卡，防止万金油日常卡淹没带地点/时段/人物条件的专属事件卡。
- **CK3 顺序修正栈**：按 JSON 书写顺序依次执行 `add` / `factor`（`factor = 0` 硬否决），最后 `clampf(w, 0.0, 1000.0)` 防权重溢出。
- **IAUS 补偿因子**（多维度连乘 $S_{\text{raw}} = \prod_{i=1}^n s_i$ 防塌缩，保留 $0$ 值一票否决）： $$\text{modFactor} = 1 - \frac{1}{n}, \quad S_{\text{final}} = S_{\text{raw}} + (1 - S_{\text{raw}}) \cdot \text{modFactor} \cdot S_{\text{raw}}$$

### 2.4 来访者「待多久 / 自然告辞」模型

- **出处**：[Cyjon: Sims 2 Visitors Leave](http://cyjon.net/node/262)、[Sims 4 奖励特征衰减机制](https://simscommunity.info/2026/07/07/the-sims-4-reward-traits-guide/)、离散 Weibull 递增风险曲线。
- **有效停留回合预算**： $$T_{\text{eff}} = \text{clamp}\big(T_{\text{base}} \cdot M_{\text{trait}} \cdot (1 + 0.6 \cdot \text{clamp}(O_i / 100,\ -0.5,\ 1.0)),\ T_{\min},\ T_{\max}\big)$$
- **社交电量与告辞概率**：
  - 保护期：$t \le t_{\text{grace}}$（默认 `2` 回合）时 $P_{\text{leave}} = 0$。
  - 每回合衰减：$B_t = \text{clamp}(B_{t-1} - d_{\text{turn}} / T_{\text{eff}},\ 0,\ 1)$。
  - 告辞概率： $$P_{\text{battery}} = \begin{cases} 0 & B_t > 0.45 \\ (1 - B_t / 0.45)^2 & B_t \le 0.45 \end{cases}, \quad P_{\text{weibull}} = 1 - \exp\!\left(-\left(\frac{t - t_{\text{grace}}}{T_{\text{eff}}}\right)^{2.2}\right)$$ $$P_{\text{leave}} = \text{clamp}(\max(P_{\text{battery}},\ P_{\text{weibull}}),\ 0,\ 1)$$
  - $t \ge T_{\max}$ 或 $B_t \le 0$ 时强制 $P_{\text{leave}} = 1$；触发告辞后下回合由导演备注提示 AI 顺势道别并移出临时在场集合。
  - **绝对硬底线**：只要主角切换地图，立刻无条件清空所有临时在场角色，绝不鬼跟人。

## 3. 玩家可手改双 JSON 结构参考

### `user://mods/gensokyo_director_characters.json`

```json
{
  "defaults": {
    "base_turns": 5,
    "min_turns": 2,
    "max_turns": 10,
    "grace_turns": 2,
    "trait_stay_mult": 1.0,
    "sociability": 0.5
  },
  "characters": {
    "aya": {
      "tags": ["reporter", "nosy", "fast_mover", "outdoor"],
      "trait_stay_mult": 0.75,
      "sociability": 0.9
    },
    "reimu": {
      "tags": ["shrine_maiden", "lazy", "tea_lover"],
      "trait_stay_mult": 1.1,
      "sociability": 0.5
    }
  }
}
```

### `user://mods/gensokyo_director_events.json`

```json
{
  "defaults": {
    "salience": 10,
    "base_weight": 20.0,
    "cooldown_turns": 6,
    "channel": "acquaintance"
  },
  "cards": [
    {
      "id": "evt_aya_interview",
      "title": "文文新闻突击采访",
      "type": "visitor_arrival",
      "channel": "stranger_or_acquaintance",
      "salience": 15,
      "when": {
        "any_tags": ["reporter", "nosy"],
        "exclude_tags": ["shut_in"],
        "min_affection": 0
      },
      "weight_modifiers": [
        { "if_tag": "reporter", "op": "factor", "val": 2.0 }
      ],
      "cooldown_turns": 8,
      "stay_profile_override": { "base_turns": 3 },
      "director_note": "{char_name}拿着相机和笔记本突然凑了过来，想打听主角最近在幻想乡的动向。{first_meet_hint}"
    }
  ]
}
```

## 4. 资料边界说明

- RimWorld 原版 `Assembly-CSharp.dll` 分段常量与已下线的 StoryNexus Wiki 原始频率倍率表未做编造；所有推荐起步参数均须通过 **1000 回合离线蒙特卡洛模拟测试**校准后再定型。
