# 🌸 Gensokyo Heartbeat v1.3.0 — 更真实的幻想乡：主动社交生态

> **状态**：本地打包与 tag 就绪，待推送发布（2026-12-16）  
> **以前是你在逛幻想乡；装上它，幻想乡开始主动来找你。**  
> 适配《幻想乡沙盒》V1.2.4+ + 东方幻想绘卷框架 v2.0+（模式 A 总线注册，零脚本劫持、零原版存档污染）。

---

## 📦 附件下载说明（二选一安装主程序）

| 文件 | 用途 | 放哪里 |
| :--- | :--- | :--- |
| **`gensokyo_director.pck`**（**工坊主推 · 完整一键版**） | 内置原版 **37 角色社交表 + 22 张公开事件卡**，首次启动自动安全释放到 `user://mods/`，单包即满血开玩 | 游戏目录 `mods/` |
| **`gensokyo_director_lite.pck`**（纯净轻量版 · DIY 专用） | 仅内置 4 张保底日常卡，不自动释放公开双表，适合想从零自建卡池的玩家（**与完整版二选一，勿同放**） | 游戏目录 `mods/` |
| **`public_vanilla_pack.zip`**（独立模板） | 独立的原版 37 角色 + 22 卡双 JSON，方便玩家随时重置或查阅模板 | 按需解压至 `user://mods/` |

- **发布日期**：2026-12-16
- **Release 页面 / 下载链接**：https://github.com/RielaMarcellis/gensokyo-director/releases/tag/v1.3.0

> 💡 **玩家自定义配置绝不会被覆盖**：只有当 `user://mods/` 下尚无对应配置文件时，完整一键版才会首次自动释放默认双表；如果你已放置或修改过自己的 JSON，将逐字节原样保留。若 `user://mods/` 因只读权限无法写入，MOD 会直接从内置只读模板加载进内存运行，不崩溃。

---

## ✨ v1.3.0 核心更新

1. **空间一致性与在场通道重构**：新增 `presence_of` 单次在场通道分流，按“物理铁律 → 本地身份 → 熟人邀请 → 外地访客”依次判定，互斥归入 `local` / `invited` / `traveler` 三态；普通人类深夜瞬移进永远亭、博丽巫女“顺路路过”迷途竹林等空间一致性破防问题得到根治。既有底层权重公式与节奏参数保持不变。
2. **闭塞地点分流、原著白名单与 `exempt_nodes`**：48 个已验证地点节点统一收口到 `nodes` 单一真源；偏僻秘境仅允许本地人自然偶遇，`purposeful` 专程来访按闭塞倍率与分桶占比封顶约束；华扇宫、地灵殿、红魔馆内部启用原著访客白名单；角色档案支持可选 `exempt_nodes`（如 `char_yukari_th07` 的 `hakugyokurou`）定点豁免“宅居”等惩罚标签。
3. **私室熟人圈收口**：`owner_circle` 仅认房主本人双向 `close_to`，不再把同 `bind_node` 居民或单向熟人纳入私室主人圈；同行者与路人立绘不会授予 `invited`。
4. **事件卡 `encounter` 三态与异地隐藏 `{agenda}`**：事件卡新增 `casual` / `purposeful` / `special` 三态与 `when.outdoor_only` 室内外门控；非本地在场时按配置隐藏 `{agenda}`；旧 `appointment` 字段仍可读取以兼容旧自定义卡包。
5. **浸入感总开关**：`immersion.enabled` 可关闭整套在场分流、夜间门禁与偶遇门控（仅保留物理铁律），其余档位、夜间门禁、闭塞倍率/封顶、隐藏议程与歇息关键词均可在配置中调整。

---

## ⬆️ 升级与兼容说明

- **存档兼容**：本 MOD 不修改《幻想乡沙盒》原版存档；独立账本 `user://mods/gensokyo_director_state.json` 仍沿用 `version: 1` 结构，v1.2.x 的冷却、来访与流言/口味记录可直接沿用，读档回退仍会自动回滚。
- **旧配置兼容**：`gensokyo_director_config.json` 中若仍保留旧版 `remote.regions`，读取时会按低优先级并入对应地点的 `cluster`（若 `nodes` 中已显式配置 `cluster` 则以显式值为准），不会报错；缺失的新 `nodes` / `immersion` 键会逐键回退默认值。
- **旧双表如何处理**：完整一键版只在 `user://mods/` 下尚无对应文件时自动释放内置默认双表，**不会覆盖**已有 `gensokyo_director_events.json` / `gensokyo_director_characters.json`。旧版 v1.2.x 双表仍可正常加载：缺少 `encounter` 的旧卡按默认 `purposeful` 处理、缺少 `when.outdoor_only` 按 `false` 处理、旧 `appointment` 字段继续兼容；角色缺少 `power_tier` 时回退读取游戏本体角色卡的原生实力档位（再缺省按 `pending_power_tier: 5`），缺少 `exempt_nodes` 视为空数组。若想获得 v1.3 的完整卡面标注与 `char_yukari_th07` 的 `exempt_nodes`，请先备份旧双表，再删除旧文件让完整版重新释放，或用新版 `public_vanilla_pack.zip` 覆盖；`gensokyo_director_packs/` 里的自定义卡包可继续保留。

---

## 🚀 10 秒安装

1. 通过幻想工坊一键安装，或下载 **`gensokyo_director.pck`** 放进游戏目录 `mods/` 文件夹（如装过旧版测试包请先删除）。
2. 启动游戏，按 `F12` 确认 `GensokyoDirector` 已启用，右侧栏出现控制卡片即安装成功，首次启动会自动在 `user://mods/` 生成可编辑双表。
3. 如需从零 DIY 自建卡池，改用 **`gensokyo_director_lite.pck`** 即可。

---

## 🔐 校验信息

- **锁定提交**：基线 `ce9b1c7`（`v1.3-unified-r3`）；已本地合入 `master` 并打本地 tag `v1.3.0`（未推送远端，待发布）
- **完整一键版 `gensokyo_director.pck`**：`297,030` 字节，SHA256 `753b0488ffe5e8b56f116eabcc328a4f3933f060a4fe746e3ed9b78c3417a689`
- **纯净轻量版 `gensokyo_director_lite.pck`**：`260,650` 字节，SHA256 `5c20484f0804de9bab2e4f6e63f031caa9143022bd83d6a394d5b874f9b3665e`
- **独立双表模板 `public_vanilla_pack.zip`**：`9,015` 字节，SHA256 `8ef0f72cf08425ca0ff95a85dbfb57f61b9443be8487ff708260ab33c56a6c9f`
- **自动化验证**：Godot 4.7.2 无头 14 套回归 `13,556` 项断言 `0` 失败 + `batch_a_content -- --personal` `90/90` + `pytest` `6/6`；隔离成品冒烟（`full` `26/26`、`lite` `25/25`）；`card_tester` 保持 `117/119` 基线（仅既有 2 条探索型 high 旧验收线 FAIL，无新增 FAIL）；`v1_3_stats.py` `STATS_FAILED=[]`；成品包隐私扫描 `0` 命中。
- **云端盲审**：PASS（无 Blocker / Major）；记录 1 条非阻塞 Minor：`presence_of` 白名单缺少 `access == "secluded"` 前置判断，明确延后至 `v1.4` 处理，本版不修改业务源码。
