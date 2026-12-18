# 🌸 更真实的幻想乡：主动社交生态 v1.4.0

> **状态**：公开发布版（2026-12-18）：仅含 37 原版角色事件卡；MOD 角色内容不随公开版发布。  
> **以前是你在逛幻想乡；装上它，幻想乡开始主动来找你。**  
> 适配《幻想乡沙盒》V1.2.4+ + 东方幻想绘卷框架 v2.0+（模式 A 总线注册，零脚本劫持、零原版存档污染）。

---

## 📦 附件下载说明（二选一安装主程序）

| 文件 | 用途 | 放哪里 |
| :--- | :--- | :--- |
| **`gensokyo_director.pck`**（**工坊主推 · 完整一键版**） | 内置原版 **37 角色社交表 + v1.4 全部 14 个卡包（168 张卡）+ 4 张保底基础卡**，共 172 张可触发卡；拖入即玩，首次启动安全释放可编辑表 | 游戏目录 `mods/` |
| **`gensokyo_director_lite.pck`**（纯净轻量版 · DIY 专用） | 仅内置 4 张保底日常卡，不自动释放内置表，适合想从零自建卡池的玩家（**与完整版二选一，勿同放**） | 游戏目录 `mods/` |
| **`public_vanilla_pack.zip`**（基础模板） | 独立的原版 37 角色 + 22 张基础事件卡双 JSON，方便随时重置或查阅基础表；v1.4 的 14 个卡包已内置在完整版 | 按需解压至 `user://mods/` |
| **`使用说明书_v1.2.2.pdf`**（可选，随包） | 面板用法、进阶选项与 DIY 写卡教程；v1.4 新增内容以本页与 README 为准 | 阅读 |

- **发布日期**：2026-12-18（候选；以正式 Release 为准）
- **Release 页面 / 下载链接**：`https://github.com/RielaMarcellis/gensokyo-director/releases/tag/v1.4.0`（待发布）

> 💡 **玩家自定义配置绝不会被覆盖**：完整一键版只在 `user://mods/` 下尚无对应文件时自动释放可编辑表；你已放置或修改过自己的 JSON 会逐字节保留。若 `user://mods/` 因只读权限无法写入，MOD 会直接从内置只读模板加载进内存运行，不会崩溃。

---

## ✨ v1.4.0 核心更新

1. **三层优先级漏斗（reactive → signature → ambient）**：瞬时钩子、角色专属、日常填充三层各自独立配额与冷却。反应/专属事件优先，日常卡只在余量里补位，专属事件不再被海量日常卡稀释。
2. **CK3 单池空签槽与永久账本**：以 `nothing_weight` / `rest_mult` / `pity_div` 单一真源替代旧的两段式门禁；连续空签会递减 `pity_div`，把专属事件保底抬回来；`card_triggers` / `consumed_hooks` 永久账本与回放裁剪隔离，终身限次与读档回退不再冲突。
3. **事件/状态解耦与全局时间坐标**：`reactive` 层只消费瞬时钩子（原生 `memory_hooks` + 外部信箱）；记忆与钩子按全局 `total_mins = day×1440 + mins` 记账，跨房 `hist_len` 不再误杀。
4. **14 个内置内容卡包（168 张卡）**：按地点/场景拆分为 14 个事件包，直接内置在完整版 pck；安装即含 37 角色社交网 + 168 张 v1.4 事件卡 + 4 张保底基础卡（共 172 张）。外部卡包仍可放入 `user://mods/gensokyo_director_packs/` 热加载。
5. **可观测性与单一真源**：`debug.log` 补齐 `track` / `location` / `hook_id` / `nothing_w` / `miss_streak` / `reactive_cap` 等字段；引擎调参与叙事模板外置到 `store.gd` / `narrative_templates.json`，Option B 去硬编码。
6. **v1.3 全部保留**：空间一致性、闭塞地点分流、原著白名单、私室熟人圈、`encounter` 三态、异地隐藏 `{agenda}`、浸入感总开关均继续生效。

---

## ⬆️ 升级与兼容说明

- **存档兼容**：不修改《幻想乡沙盒》原版存档；独立账本 `user://mods/gensokyo_director_state.json` 沿用 `version: 1` 结构，v1.2.x / v1.3.x 的冷却、来访、流言与口味记录可直接沿用，读档回退仍自动回滚。
- **旧双表与自定义卡包**：完整版不会覆盖 `user://mods/` 下已有的 `gensokyo_director_characters.json` / `gensokyo_director_events.json` 与 `gensokyo_director_packs/`；旧卡缺新字段时按默认规则运行（旧 `appointment` 仍兼容）。想体验 v1.4 的 14 个内置卡包，可先备份旧表，再用完整版重新释放或直接使用内置卡包。
- **配置兼容**：旧 `remote.regions` 会低优先级并入 `nodes` 的 `cluster`；缺失的 `nodes` / `immersion` 键逐键回退默认值。

---

## 🚀 10 秒安装

1. 通过幻想工坊一键安装，或下载 **`gensokyo_director.pck`** 放进游戏目录 `mods/`（装过旧版测试包请先删除）。
2. 启动游戏，按 `F12` 确认 `GensokyoDirector` 已启用，右侧栏出现控制卡片即安装成功。
3. 如需从零 DIY 自建卡池，改用 **`gensokyo_director_lite.pck`**；需要重置基础 37 角色 + 22 张基础事件卡时，用 `public_vanilla_pack.zip`。

---

## 🔐 校验信息（本地候选实测）

- **发布分支**：`release/v1.4.0`（本地，未推送；已合并 v1.3.0 release 提交），tag `v1.4.0` 本地待推
- **完整一键版 `gensokyo_director.pck`**：`453,679` 字节，27 条目，SHA256 `8bbec3a62894463ec26e7c00a044510ed54d5cdd79aafbb131a69286bd460979`
- **纯净轻量版 `gensokyo_director_lite.pck`**：`323,535` 字节，12 条目，SHA256 `75f90a833ecf4cdf75fa345ad379386e43af3cf7a67c244f04daa97b2984fbe2`
- **基础模板 `public_vanilla_pack.zip`**：`9,015` 字节，SHA256 `1ab14b052122d7a2bc6d26e2e80fc19765803d78f1d83b1cc0df5b263d4cfd21`
- **验证**：v1.4 引擎与完整内容的私有实机/离线验收已通过；公开版为 37 原版角色子集（14 个卡包 / 168 张事件卡 + 4 张保底基础卡 = 172），本候选结构/MD5 复核、lite 12 条目打包校验、隐私扫描 `0` 命中。

---

## ⚠️ 已知问题（已转 v1.5，不阻塞 v1.4）

- **PT-005（Type B，空间一致性）**：`reactive` 层仍缺角色避人/避昼空间域约束，白昼人间之里可能抽到避世/夜行妖怪（如避世/夜行角色）；v1.5 与 `PT-201` 一并前移到抽签前准入过滤。
- **PT-201（Type B，游戏本体侧）**：游戏本体 `try_sync_npc_arrival` 对部分角色返回 `sm_has=false`（博丽神社实机复现）；导演侧安全重试兜底、不报错，但会有抽后撞墙损耗。
- **PT-103~105 / PT-202（Type A / 待取证）**：反应卡文案、外部钩子日限、私宅场景权重与读档静默期；v1.5 统筹。

---

## 🔗 发布链接（待发布）

- 仓库：`https://github.com/RielaMarcellis/gensokyo-director`
- Release（待建）：`https://github.com/RielaMarcellis/gensokyo-director/releases/tag/v1.4.0`
- 工坊：`https://mod.thsandboxworkshop.top/`（条目待更新至 v1.4.0，封面/说明书同步补）

> 本候选的完整包内容来自 v1.4 实机验收的 28 条目成品包，仅将 `modmeta/mod.json` 升为 `1.4.0`；lite 包按 v1.4 源码重新打包。发布前请复核本页 SHA256 与实际附件一致。