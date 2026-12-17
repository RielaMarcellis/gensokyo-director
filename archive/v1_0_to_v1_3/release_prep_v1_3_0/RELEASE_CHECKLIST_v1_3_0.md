# gensokyo-director v1.3.0 发布前预审清单（不发布）

- 预审日期：2026-12-15
- 仓库基线：分支 `v1.3-unified-r3`，HEAD `ce9b1c7`（基线发布 tag `v1.2.2` = `c3d6f8b`，`master` 当前仍在 `c3d6f8b`）
- 规格真源：`SPEC_v1_3.md`（`v1.3-unified-r4`）
- 状态：**仅完成预审准备，未批准版本号与发布，未修改任何已跟踪文件**

---

## 1. 版本号变更点

| 位置 | 当前值 | 拟变更 | 草稿/说明 |
| :--- | :--- | :--- | :--- |
| `modmeta/mod.json` | `"version":"1.2.2"` | `"version":"1.3.0"`（`id` 保持 `GensokyoDirector`） | `drafts/mod.json.v1.3.0.patch`；已通过只读 `git apply --check` |
| `README.md` 顶部徽章 | `Version-v1.2.2` | `Version-v1.3.0` | `drafts/README.v1.3.0.patch`；已通过只读 `git apply --check` |
| `工坊投稿简介.md` 标题 | `v1.2.2` | `v1.3.0` | `drafts/工坊投稿简介.v1.3.0.md`（完整替换稿） |
| `RELEASE_NOTES` | 仓库无正式文件（参照 `dist/release_v1.2.2/RELEASE_NOTES_v1.2.2.md`） | 新建 `v1.3.0` 说明 | `drafts/RELEASE_NOTES_v1.3.0.md` |
| `LOG.md` | 顶部表格 + 收口小节 | 新增 2026-12-15 行与小节，状态 `待本人批准` | `drafts/LOG.v1.3.0_close.md` |
| **发布时必改（代码，未落草稿）** | `tools/pack_pck.py:113` 硬编码校验 `version == "1.2.2"` | 同步改为 `1.3.0` | 不先改此处，应用 `mod.json` 补丁后打包会直接报错；`tests/test_pack_pck.py:44` 夹具版本号也需同步 |
| **当前预审成品内版本** | `modmeta/mod.json` 仍为 `1.2.2` | 版本补丁批准并重打包后才是 `1.3.0` | 本轮未改 `mod.json`，`pack_pck.py` 校验通过；下方哈希均为「预审包」实测值，重打包后须全部重算并回填 |

## 2. README / 简介更新点

### `drafts/README.v1.3.0.patch`
- 顶部版本徽章 `v1.2.2 → v1.3.0`，目录新增「🌍 v1.3 新特性」入口。
- 新增「🌍 v1.3 新特性：空间一致性与在场通道重构」：`presence_of` 在场通道分流（`local` / `invited` / `traveler` 三态，物理铁律先行）、48 节点档案单一真源、闭塞地点分流与原著白名单、`owner_circle` 私室收口、`exempt_nodes` 定点豁免、事件卡 `encounter` 三态与 `when.outdoor_only`、异地隐藏 `{agenda}`、`immersion.enabled` 浸入感总开关。
- 新增「⬆️ 从 v1.2.x 升级与兼容说明」：
  - 存档兼容：不改原版存档；独立账本 `gensokyo_director_state.json` 仍为 `version: 1`，v1.2.x 记录沿用、读档回退仍回滚。
  - 旧配置兼容：旧 `remote.regions` 按低优先级并入 `nodes[id].cluster`（用户显式 `cluster` 优先）；缺失的新 `nodes` / `immersion` 键逐键回退默认值。
  - 旧双表处理（以 `store.gd` / `director_content.gd` / `world.gd` 实际行为为准）：已有 `user://mods/` 双表**不覆盖**；旧卡缺 `encounter` 按默认 `purposeful`、缺 `when.outdoor_only` 按 `false`、旧 `appointment` 仍可读取；角色缺 `power_tier` 回退本体原生档位（再缺省按 `pending_power_tier: 5`），缺 `exempt_nodes` 视为空数组。想要 v1.3 完整卡面标注与紫的 `exempt_nodes`，需先备份旧双表再删除让完整版重新释放，或用新版 `public_vanilla_pack.zip` 覆盖；`gensokyo_director_packs/` 自定义卡包保留。
- DIY 文档同步：角色字段由「6 个」改为当前字段并补充 `power_tier`、`exempt_nodes` 及 `{agenda}` 隐藏说明；事件卡补充 `encounter`、`when.outdoor_only`（`when` 键由 7 个改为 8 个），`appointment` 标注为旧字段仍兼容。
- 进阶配置补充 `options.immersion` 与 `options.nodes` 可调键说明。
- 后续计划：勾掉已在 v1.3.0 实现的两项（按实力/常驻地限制地点、普通人深夜出行限制），保留设置弹窗与导卡工具两项。
- 文件校验表：更新为第 3 节实测哈希（full / lite），并新增 `public_vanilla_pack.zip` 行。

### `drafts/工坊投稿简介.v1.3.0.md`
- 完整替换稿，面向玩家；新增 v1.3.0 变化 6 条与升级兼容 3 条；移除内部协议路径写法，不出现开发术语与内部路径；哈希回填第 3 节实测值。

### `drafts/RELEASE_NOTES_v1.3.0.md`
- 含附件说明（full pck / lite pck / public_vanilla_pack.zip）、v1.3.0 核心更新、升级兼容、10 秒安装、校验信息；发布日期与 Release 下载链接写 `待发布时填写`；顶部标注预审草稿及重打包后回填要求。

## 3. 成品包哈希（第 3 步实测，均为 `mod.json=1.2.2` 的预审包）

| 成品 | 路径 | 字节数 | SHA256 | 条目/备注 |
| :--- | :--- | ---: | :--- | :--- |
| 完整一键版 | `dist/gensokyo_director.pck` | 297,030 | `8ea0ff9188e1ff29dbeb641e59682a24873a9ef4a2e6e3331d6b6353e3f0c8c5` | 13 条目，含内置公开双表 |
| 纯净轻量版 | `dist/gensokyo_director_lite.pck` | 260,650 | `c020afac8e64a188261131f43e808f912bc7a3a3344fd72223f41576cd28fd8e` | 11 条目，不含 `defaults/` |
| 独立公开双表模板 | `dist/public_vanilla_pack.zip` | 9,015 | `770b7f0518a2b544d02c2e4c28d3f85fb4704e89c73243ee84fdd7b700a5ad83` | 2 个条目：角色表 19,087 B、事件表 17,077 B |

- 说明：`tools/pack_pck.py --variant all` 只产出 full / lite 两个 pck，不生成 zip；zip 由当前 `research/gensokyo_director_characters_v1.1_public.json` 与 `research/gensokyo_director_events_v1.1_public.json`（与 `mods/gensokyo_director/defaults/` 双表逐字节一致）按 v1.2.2 同法确定性生成（固定时间戳 `2026-12-15 00:00:00`、deflate、权限位 `0600`）。原始记录见 `logs/pack_raw.txt`。
- **重打包提示**：应用 `modmeta/mod.json` 版本补丁并更新 `tools/pack_pck.py` 校验后，三个成品须重新生成，`README` / 工坊简介 / `RELEASE_NOTES` / 本清单中的字节数与 SHA256 必须全部重算回填。

## 4. 测试与扫描结论

### 全量回归（`logs/regression_raw.txt`）

| 套件 | checks | failures | 退出码 |
| :--- | ---: | ---: | ---: |
| `batch_a_content` | 60 | 0 | 0 |
| `batch_a_world` | 106 | 0 | 0 |
| `phase1` | 406 | 0 | 0 |
| `phase2` | 196 | 0 | 0 |
| `phase3_backend` | 376 | 0 | 0 |
| `phase3_ui` | 83 | 0 | 0 |
| `sim_1000` | 10,515 | 0 | 0 |
| `v1_2_ux_fix` | 155 | 0 | 0 |
| `v1_2_phase3` | 63 | 0 | 0 |
| `v1_2_2_oneclick` | 28 | 0 | 0 |
| `module7` | 1,190 | 0 | 0 |
| `batch_b_notes` | 42 | 0 | 0 |
| `batch_b_state -- --samples` | 221 | 0 | 0 |
| `v1_3_r1_r9` | 115 | 0 | 0 |
| **14 套合计** | **13,556** | **0** | — |
| `batch_a_content -- --personal` | 90 | 0 | 0 |
| `pytest tests` | 6 passed | 0 | 0 |

- `pytest` 使用 `--no-header -p no:cacheprovider` 运行，避免原始日志写入本机绝对路径；测试结果与基线一致（6/6）。`module7` 对拍最大误差 `0.0000000000000284`。
- 隔离成品冒烟（`build/release_prep_v1_3_0/host`，无 `mods/`）：full `26 checks / 0 failures`（`logs/pck_smoke_full.txt`），lite `25 checks / 0 failures`（`logs/pck_smoke_lite.txt`）。

### 校验器与统计

- `gensokyo_director_card_tester.py --engine --store --selftest --taste-db ... --days 1000`：`117/119` 基线保持，内置自测 `32/32`，仅既有 2 条探索型 high 档旧验收线 FAIL（`1.781`、`1.725`，期望 `2~2.8` 未改），无新增 FAIL，退出码 `2`（`logs/card_tester_raw.txt`）。
- `python tools/v1_3_stats.py`：`STATS_FAILED=[]`，退出码 `0`；6 处秘境触发率降幅 `3.85 / 0.63 / 4.22 / 3.18 / 2.95 / 3.22` 个百分点（均 < 5），本地 + 熟人占比 `96.7% / 97.9% / 92.1% / 90.3% / 94.9% / 92.3%`（均 ≥ 55%），三处单居民点屋主 `owner_first=true`，全图昼夜可达 `66/66`，连续同人最大 `1`（`logs/v1_3_stats_raw.txt`）。

### 隐私扫描（固定脚本 `scan_pck_privacy.py`，按原样报告，不做取舍）

| 扫描位置 | 日志 | hits | 说明 |
| :--- | :--- | ---: | :--- |
| 三个成品（full / lite pck + zip 两个条目） | `logs/privacy_pck.txt` | 0 | 全部 PASS |
| 工作树已跟踪文件（58 个文本文件，排除 1 个二进制图片）+ 本轮新增草稿与清单 | `logs/privacy_worktree.txt` | 5 | 全部位于 `tools/pack_pck.py` 第 49/50/59 行隐私正则自身模式字面量（非真实凭据）；逐条列于日志 |
| Git 历史 `v1.2.2..HEAD`（36 个新增 blob） | `logs/privacy_history.txt` | 0 | 全部 PASS |
| Git 历史全历史 `--all`（166 个 blob） | `logs/privacy_history.txt` | 39 | 8 个 blob：旧 `AGENTS.md` 规则示例 2 处（第 14 行）、历代 `tools/pack_pck.py` 正则字面量 28 处、封面 PNG 二进制偶合 9 处；逐条列于日志 |
| 盲审输入目录（6 个文件） | `logs/privacy_blind_review.txt` | 0 | 全部 PASS |

## 5. 待用户拍板项

1. **版本号与发布批准**：是否批准 `1.3.0` 版本号补丁与正式发布（当前仅为预审准备，不发布）。
2. **合并方式**：从当前分支 `v1.3-unified-r3`（`ce9b1c7`）合入 `master`（当前 `master` 在 `c3d6f8b`）采用何种方式（merge / fast-forward / squash 等）。
3. **Tag**：是否创建并推送 `v1.3.0` tag（指向最终发布提交）。
4. **GitHub 账号切换**：发布操作是否切换至账号 `RielaMarcellis`。
5. **Release 附件上传**：是否上传 full pck / lite pck / public_vanilla_pack.zip 三个附件，以及是否同步更新云盘/工坊/PDF 说明书。
6. **游戏目录包**：本机游戏目录是否更换为 full 还是 lite，以及是否先清理旧测试包。
7. **旧双表迁移**：是否需要在发布说明中提示手动替换旧双表（当前代码不会自动迁移），或后续补自动迁移/提示机制。
8. **历史扫描命中处理**：全历史扫描 39 处命中是否接受现状（均为规则字面量/二进制偶合，未发现真实凭据），或是否安排历史清理（涉及改写历史，风险高，本轮未做）。
9. **发布信息回填**：发布日期、下载链接、最终重打包后的字节数与 SHA256（`待发布时填写` / 重打包后实测回填）。

## 6. 已知风险与遗留项

- **打包脚本版本校验阻断**：`tools/pack_pck.py:113` 仍硬编码 `version == "1.2.2"`；仅应用 `modmeta/mod.json` 补丁而不改脚本会导致打包失败。需同步更新 `tools/pack_pck.py` 与 `tests/test_pack_pck.py:44` 夹具，并重新打包/复跑 `pytest`。
- **当前预审成品版本仍为 1.2.2**：`dist/` 三个成品基于 HEAD `ce9b1c7` 与当前 `mod.json`（`1.2.2`）生成；所有文档草稿中的哈希均为预审包实测值，不是最终发布哈希。
- **zip 不在打包脚本内**：`tools/pack_pck.py` 无 zip 生成逻辑，本轮按 v1.2.2 同法确定性补生成；建议后续将 zip 纳入脚本或发布清单流程，避免遗漏。
- **工作树他人改动未触碰**：`AGENTS.md` 已修改、`SPEC.md` 显示已删除，另有大量未跟踪文件（含 `research/SPEC_v1_4_DRAFT.md`、`research/v1_3_r4_test_receipt.md` 等，原样见 `git status -s`）。这些均非本任务产生，未还原、未纳入统计；提交发布时须避免误带入。
- **既有 2 条探索型 high FAIL**：`card_tester` 维持 `117/119` 基线，属旧验收线标定（期望 `2~2.8`），本轮未改断言、未刷绿。
- **历史/工作树隐私扫描命中**：固定脚本报告工作树 5 处（`tools/pack_pck.py` 自身正则字面量）与全历史 39 处（旧规则示例、历史正则字面量、PNG 二进制偶合）；无真实凭据/个人路径证据，但按要求原样保留记录，是否清理由用户决定。
- **旧双表不自动迁移**：已有 v1.2.x 双表不会被覆盖也不会自动补新字段；用户需手动替换才能获得完整 v1.3 卡面标注与 `exempt_nodes`。
- **未跟踪预审产物**：`research/release_prep_v1_3_0/` 全部为本轮新增（含日志与盲审输入）；是否入库/上传由用户决定。`logs/privacy_*.txt` 为扫描器原始输出（含模式名），不建议直接对外公开。
- **盲审包**：`research/release_prep_v1_3_0/blind_review_input/` 仅含 `SPEC_v1_3.md` 副本、`r4_delta.diff`、`r4_delta_name_only.txt`、第 1/2 步原始日志副本（`regression_raw.txt`、`card_tester_raw.txt`、`v1_3_stats_raw.txt`），无叙事/说明/个人路径，扫描 `hits=0`；供主控转云端使用。
