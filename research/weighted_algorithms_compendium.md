# 游戏加权抽签、防淹没与社交熟悉度算法参考大全

- **整理日期**：2026-12-09
- **用途**：汇集工业界、学术界与开源游戏的成熟加权算法、公式对照表与 Godot 4 GDScript 参考代码，供 `gensokyo-director` Phase 2 离线 1000 回合模拟与实测调参对比选用。
- **口径说明**：本文件为算法工具箱与参数参考，**一切工程硬约束、字段名与最终落地规格以 `SPEC.md (v1.0)` 为准**。

---

## 一、多类别防淹没与概率整形算法

| 策略 | 数学公式 | 核心优势 | 适用建议 |
| :---- | :---- | :---- | :---- |
| **类别总权重等比封顶 (`Category Cap`)** | 设熟人总权重 $W_M$、生面孔总权重 $W_S$、上限比 $\alpha$（如 `0.3`）。当 $W_M > 0$ 且 $W_S > 0$ 时，缩放系数 $s = \min(1, \frac{\alpha \cdot W_M}{W_S})$，生面孔逐项乘 $s$；若 $W_M = 0$ 则 $s = 1$。 | 100% 按加权抽签；生面孔再多也不会靠人海淹没熟人，且生面孔内部个体差距原样保留，0 熟人时不归零。 | **本项目 `SPEC v1.0` 首选主干方案**。 |
| **亚线性人数归一化 ($1/N^\gamma$)** | $w'_{c,i} = w_{c,i} / N_c^\gamma$（$\gamma=0.5$ 即 $1/\sqrt{N_c}$；$\gamma=1$ 即完全按人数均分）。 | 组人数增至 4 倍时总权重仅增 2 倍；$\gamma=0.5$ 兼顾“人多池子略占优”与防人海。 | 可作为对比实验组，若出现某类人数暴增但不想写死 $\alpha$ 比例时选用。 |
| **幂律缩放 + 上下界钳位** | $P(i) = \dfrac{(w_i + \epsilon)^\tau}{\sum_j (w_j + \epsilon)^\tau}$，归一化前 `clampf(w, w_min, w_max)`。 | 整体乘常数不变（调参直观）；$\tau < 1$ 压平贫富差距拉高冷门卡，$\tau > 1$ 赢家通吃。 | 推荐在 1000 回合模拟发现“某张卡太霸榜/冷门卡永不出”时用于调节 $\tau \in [0.7, 1.3]$。 |
| **Softmax 温度抽样 + Top-P 核截断** | $P(i) = \dfrac{\exp((z_i - z_{\max})/T)}{\sum_j \exp((z_j - z_{\max})/T)}$；Top-P 仅保留累积概率前 $p$ 的高分核。 | 温度 $T$ 连续控制探索 vs 贪心，Top-P 动态砍掉极低概率长尾噪声。 | 适用于效用分取对数后调温；需注意 Softmax 对乘法缩放敏感。 |

### Godot 4 GDScript 参考实现（调用原生 `rng.rand_weighted`）

```
## 按比例封顶次要池总权重（W_major == 0 时不缩放）
static func apply_category_cap(major_weights: PackedFloat32Array, minor_weights: PackedFloat32Array, alpha: float) -> PackedFloat32Array:
	var w_major := 0.0
	for w in major_weights:
		w_major += maxf(w, 0.0)
	var w_minor := 0.0
	for w in minor_weights:
		w_minor += maxf(w, 0.0)
	var capped := minor_weights.duplicate()
	if w_major <= 0.0 or w_minor <= 0.0:
		return capped
	var scale := minf(1.0, (alpha * w_major) / w_minor)
	for i in capped.size():
		capped[i] = maxf(capped[i], 0.0) * scale
	return capped
```

---

## 二、防连庄 / 防刷屏 / 保底与伪随机算法

| 算法 | 核心公式 / 机制 | 固定种子防 SL 表现 | 跨回合体验特点 | 适用场景 |
| :---- | :---- | :---- | :---- | :---- |
| **指数冷却恢复 (`Exponential Recovery`)** | $w_i^{\text{eff}}(\Delta t) = w_i \cdot (1 - \alpha \cdot e^{-\Delta t / \tau})$（$\alpha \in (0, 1]$ 为初始压低，$\tau$ 为恢复时间常数，单位可取游戏分钟）。 | **极佳**（只依赖时间戳差值 $\Delta t$ 与档案原生种子，零额外 RNG 漂移）。 | 刚触发后权重压低（$\alpha=1$ 等价硬冷却），随游戏时间丝滑回血，不可被玩家算牌预测。 | **角色防霸屏 & 事件平滑冷却首选**。 |
| **加权洗牌袋 (`Weighted Shuffle Bag / A-Res`)** | 为每项抽 $u_i \sim \mathcal{U}(0,1)$，算键值 $\tilde{k}_i = \frac{\ln u_i}{w_i}$ 降序排列，抽空再重洗（可加跨袋首尾去重）。 | **强**（须序列化袋状态），但允许“垫抽”消耗袋首。 | 长期频率 100% 精准，无长尾断档；但袋尾元素可被算牌。 | 适合**固定几张稀有事件卡轮流发牌**，避免某张卡连着出现。 |
| **滑动窗口重随 (`TGM History & Reroll`)** | 维护最近 $L$ 次触发窗口 $H$，抽中 $H$ 内元素时最多重随 $R$ 次，命中率压低为 $(|H|/|S|)^{R+1}$。 | **中**（需小心重随消耗 RNG 次数导致流错位，须用独立子种子）。 | 既强力压制短期连庄，又保留不可完全算牌的惊喜感。 | 可与指数恢复配合，压制同一角色在近 $N$ 次事件中反复出场。 |
| **PRD 渐增概率 (`War3 / Dota 2`)** | 第 $N$ 次判定触发概率 $\min(1, C \cdot N)$，命中后重置 $N=0$（例：名义 20% 对应 $C \approx 0.0557$，必中上限 18 次）。 | **中**（须存档 $N$，且存在“垫刀”漏洞）。 | 标准差仅为真随机的 50%~55%，显著压缩连续黑脸/连爆区间。 | 适合全局“是否触发事件”的留白门控替代纯随机。 |
| **Pity Timer（分段保底）** | 连续未触发 $n$ 次达到软保底线后每回合/每次线性加概率（如 $+6%$）直至硬保底 $100%$。 | 须将未触发计数写入独立状态文件并随读档裁剪。 | 消除极端脸黑“连着几天毫无动静”的挫败感。 | 可用于防“中/低档长时间不触发任何事件”的保底兜底。 |

### Godot 4 GDScript 参考实现（A-Res 加权洗牌袋 & 指数冷却恢复）

```
## A-Res 加权排列（返回按无放回加权抽样排列的索引/条目）
static func a_res_shuffle(rng: RandomNumberGenerator, items: Array, weights: Array[float], last_drawn: Variant = null) -> Array:
	var keyed: Array = []
	for i in items.size():
		var w := weights[i]
		if w <= 0.0:
			continue
		var u := maxf(rng.randf(), 1e-7)
		keyed.append({"item": items[i], "key": log(u) / w})
	keyed.sort_custom(func(a, b): return a["key"] > b["key"])
	var bag: Array = keyed.map(func(e): return e["item"])
	if bag.size() > 1 and bag[0] == last_drawn:
		var swap_idx := rng.randi_range(1, bag.size() - 1)
		var tmp = bag[0]
		bag[0] = bag[swap_idx]
		bag[swap_idx] = tmp
	return bag

## 指数冷却恢复权重因子（返回 [0, 1] 乘数）
static func exp_recovery_factor(delta_mins: float, hard_cd_mins: float, alpha: float = 1.0, tau_mins: float = 360.0) -> float:
	if delta_mins < hard_cd_mins:
		return 0.0
	var dt := delta_mins - hard_cd_mins
	return clampf(1.0 - alpha * exp(-dt / maxf(tau_mins, 1.0)), 0.0, 1.0)
```

---

## 三、熟悉度饱和曲线精确数值对照表（供 Phase 2 存档实测选型）

针对存档中的有效互动量 $x$（由 `char_episodic_memos[cid].size()` 与 `char_deep_events[cid]` 组合，具体组合权重待 Phase 2 本机实测标定），三类主流饱和曲线在 $x \in {1, 5, 20}$ 下的精确表现如下：

| 曲线类型 | 数学公式 $F(x)$ | 参数 | $x=1$ | $x=5$ | $x=20$ | 半饱和 $x_{0.5}$ | 特点与选型建议 |
| :---- | :---- | :---- | :---: | :---: | :---: | :---: | :---- |
| **指数饱和** | $1 - e^{-kx}$ | $k=0.10$ | `0.0952` | `0.3935` | `0.8647` | `6.93` | 慢热型，20 条仍留成长空间 |
| **指数饱和** | $1 - e^{-kx}$ | $k=0.15$ | `0.1393` | `0.5276` | `0.9502` | `4.62` | **均衡默认档**（5 条过半，20 条近满） |
| **指数饱和** | $1 - e^{-kx}$ | $k=0.25$ | `0.2212` | `0.7135` | `0.9933` | `2.77` | 快速熟络，1 条即可拉出明显差距 |
| **Michaelis-Menten** | $\dfrac{x}{x + K}$ | $K=3.0$ | `0.2500` | `0.6250` | `0.8696` | `3.00` | 前期拉升快，20 条不封死 |
| **Michaelis-Menten** | $\dfrac{x}{x + K}$ | $K=5.0$ | `0.1667` | `0.5000` | `0.8000` | `5.00` | **调参最直观**（$K$ 即 50% 熟悉度条数） |
| **Michaelis-Menten** | $\dfrac{x}{x + K}$ | $K=8.0$ | `0.1111` | `0.3846` | `0.7143` | `8.00` | 长尾区分度最强（适合高上限存档） |
| **对数饱和（归一化）** | $\min\!\left(1, \dfrac{\ln(1+cx)}{\ln(1+c x_{\text{ref}})}\right)$ | $c=0.5, x_{\text{ref}}=20$ | `0.1691` | `0.5224` | `1.0000` | `4.63` | 须依赖预设上限 $x_{\text{ref}}$ 截断，不可裸用 |

- **社交正交建模要点**（源自 *Talk of the Town* / *CiF* / *Ensemble*）：将**熟悉度 $F \in [0,1]$**、**好感度 $A \in [-1, 1]$**（允许负值如 `-14`）与**近期互动/心情**正交拆解；关系门控表达为 $\tilde{A} = F \cdot A$（越熟的角色好恶影响越强，一面之缘的波动温和）。

---

## 四、开源游戏真实事件引擎工程避坑经验

1. **Space Station 14 (`space-wizards/space-station-14`)**：`EventManagerSystem` 在 `CanRun()` 中严格按开销从低到高短路（基础开关/人数 → 最早时间 → 历史统计冷却与次数上限），只把合法事件放进当轮 `EventTable`。
2. **Cataclysm: DDA (`CleverRaven/Cataclysm-DDA`)**：`weighted_int_list` 区分写操作与前缀和缓存；`effect_on_condition` 用休眠队列跳过长期不满足条件的事件，避免每回合空转。
3. **Endless Sky (`endless-sky/endless-sky`)**：在生成前增加容量/战力上限门控（对应本项目 `active_portraits.size() >= 3` 红线），防止滚雪球挤爆场景。
4. **Lootie (`sempitern0/Lootie`)**：配置 `Resource` 只读与运行时拷贝隔离；注意其 `roll_items_by_weight` 默认过滤多选，移植单抽事件导演时必须在前缀和首个命中处立即 `break` 返回。

---

## 五、核心一手参考出处

- [Godot RandomNumberGenerator.rand_weighted](https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html) · [Prioritized Experience Replay (arXiv:1511.05952)](https://arxiv.org/abs/1511.05952) · [Class-Balanced Loss (arXiv:1901.05555)](https://arxiv.org/abs/1901.05555) · [Top-P Nucleus Sampling (arXiv:1904.09751)](https://arxiv.org/abs/1904.09751)
- [Liquipedia Dota 2 Random Distribution (PRD)](https://liquipedia.net/dota2/Random_Distribution) · [WRS / Algorithm A-Res](https://akirat1993.github.io/MathPC/md/math/WRS.html) · [Valve GDC 2012 Dynamic Dialog](https://cdn.akamai.steamstatic.com/apps/valve/2012/GDC2012_Ruskin_Elan_DynamicDialog.pdf) · [Valve GDC 2009 L4D AI Director](https://steamcdn-a.akamaihd.net/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf)
- [Talk of the Town (GitHub)](https://github.com/james-owen-ryan/talktown) · [Johnson-Bey 2025 Social Simulation Dissertation](https://escholarship.org/content/qt4mr6c29j/qt4mr6c29j.pdf) · [CiF / Social Story Worlds](http://www.ben-samuel.com/wp-content/uploads/2015/09/TCIAIG-social-story-worlds-with-comme-il-faut.pdf) · [CiF-CK (arXiv:2207.13398)](https://arxiv.org/pdf/2207.13398)
- [space-station-14 (GitHub)](https://github.com/space-wizards/space-station-14) · [Cataclysm-DDA weighted_list.h](https://github.com/CleverRaven/Cataclysm-DDA/blob/master/src/weighted_list.h) · [endless-sky (GitHub)](https://github.com/endless-sky/endless-sky) · [Lootie (GitHub)](https://github.com/sempitern0/Lootie) · [Pennycook/godot-utility-ai](https://github.com/Pennycook/godot-utility-ai) · [rehhouari/WeightedChoice](https://github.com/rehhouari/WeightedChoice) · [wildwinter/storylet-framework](https://github.com/wildwinter/storylet-framework)
