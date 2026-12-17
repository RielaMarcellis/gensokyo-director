## 顶部表格行（插入 LOG.md 表格最上方）

| 2026-12-15 | v1.3.0 发布前预审准备（不发布）：全量回归、校验统计、三版本打包冒烟、三处隐私扫描与发布草稿（L3） | 待本人批准 |

## 收口小节（追加到 LOG.md 顶部表格之后）

## 2026-12-15 | v1.3.0 发布前预审准备（不发布）：全量回归、校验统计、三版本打包冒烟、三处隐私扫描与发布草稿（L3）

**本人批准：待本人批准。**

- 基线：分支 `v1.3-unified-r3`，HEAD `ce9b1c7`；规格真源 `SPEC_v1_3.md`（`v1.3-unified-r4`）；基线发布 tag `v1.2.2` = `c3d6f8b`。本轮只做发布前预审准备，未修改任何已跟踪文件，未执行 commit / tag / push / checkout / stash / reset，未调用 gh，未上传云盘。
- 全量回归：Godot 4.7.2 `--headless` 14 套合计 `13,556` checks / `0` failures（`batch_a_content` 60、`batch_a_world` 106、`phase1` 406、`phase2` 196、`phase3_backend` 376、`phase3_ui` 83、`sim_1000` 10,515、`v1_2_ux_fix` 155、`v1_2_phase3` 63、`v1_2_2_oneclick` 28、`module7` 1,190、`batch_b_notes` 42、`batch_b_state -- --samples` 221、`v1_3_r1_r9` 115）；另 `batch_a_content -- --personal` `90/90`；`pytest tests` `6 passed`。原始输出见 `research/release_prep_v1_3_0/logs/regression_raw.txt`。
- 校验器与统计：`gensokyo_director_card_tester.py --engine --store --selftest --taste-db --days 1000` 保持 `117/119` 基线，仅既有 2 条探索型 high 档旧验收线 FAIL，无新增 FAIL，退出码 `2`；`python tools/v1_3_stats.py` 输出 `STATS_FAILED=[]`，退出码 `0`（6 处秘境触发率降幅 `0.63~4.22` 个百分点均 < 5，本地 + 熟人占比 `90.3%~97.9%` 均 ≥ 55%，三处单居民点屋主 `owner_first=true`，全图昼夜可达 `66/66`，连续同人最大 `1`）。原始输出见 `logs/card_tester_raw.txt`、`logs/v1_3_stats_raw.txt`。
- 三版本打包与隔离冒烟：`python tools/pack_pck.py --variant all` 产出完整一键版 `dist/gensokyo_director.pck`（`297,030` 字节，SHA256 `8ea0ff9188e1ff29dbeb641e59682a24873a9ef4a2e6e3331d6b6353e3f0c8c5`，13 条目）与纯净轻量版 `dist/gensokyo_director_lite.pck`（`260,650` 字节，SHA256 `c020afac8e64a188261131f43e808f912bc7a3a3344fd72223f41576cd28fd8e`，11 条目）；`dist/public_vanilla_pack.zip`（`9,015` 字节，SHA256 `770b7f0518a2b544d02c2e4c28d3f85fb4704e89c73243ee84fdd7b700a5ad83`）由当前公开双表按 v1.2.2 同法确定性生成（`pack_pck.py` 本身不产出 zip，已记入清单）。隔离宿主 `build/release_prep_v1_3_0/host`（无 `mods/`）成品冒烟：full `26/26`、lite `25/25`，均 `0` failures。当前预审包内 `modmeta/mod.json` 仍为 `1.2.2`；正式发布前须应用版本补丁并同步 `tools/pack_pck.py` 的版本校验后重打包。
- 隐私扫描（固定脚本 `scan_pck_privacy.py`，原始输出与 hits 逐条留档）：成品 full / lite pck 与 zip 两个条目合计 `hits=0`；工作树已跟踪文件（58 个文本文件，排除 1 个二进制图片）+ 本轮新增草稿与清单 `hits=5`，全部位于 `tools/pack_pck.py` 第 49/50/59 行的隐私正则自身模式字面量（非真实凭据）；Git 历史 `v1.2.2..HEAD` 36 个新增 blob `hits=0`，全历史 166 个 blob `hits=39`（8 个 blob：旧 `AGENTS.md` 规则示例 2 处、历代 `tools/pack_pck.py` 正则字面量 28 处、封面 PNG 二进制偶合 9 处）；盲审包 6 个文件 `hits=0`。日志见 `logs/privacy_pck.txt`、`logs/privacy_worktree.txt`、`logs/privacy_history.txt`、`logs/privacy_blind_review.txt`。
- 发布草稿（全部在 `research/release_prep_v1_3_0/drafts/`，正式文件零改动）：`mod.json.v1.3.0.patch`、`README.v1.3.0.patch`、`工坊投稿简介.v1.3.0.md`、`RELEASE_NOTES_v1.3.0.md`、`LOG.v1.3.0_close.md`；清单 `RELEASE_CHECKLIST_v1_3_0.md` 与 `MANIFEST_SHA256.txt`；盲审输入 `blind_review_input/`（仅 SPEC 副本、`82eaab5..ce9b1c7` diff 与 name-only、第 1/2 步原始日志副本）。
- 改动范围：未修改任何已跟踪文件；`git diff --name-only`（工作树相对 HEAD）仅显示任务前他人改动 `AGENTS.md`、`SPEC.md`（已删除），本任务未触碰、未还原。新增产物仅在 `research/release_prep_v1_3_0/`（未跟踪）、`build/release_prep_v1_3_0/`（忽略）与 `dist/`（忽略）。
- 待用户拍板：版本号 `1.3.0` 与发布批准；从 `v1.3-unified-r3` 合入 `master` 的方式；tag `v1.3.0`；GitHub 账号切换 `RielaMarcellis`；Release 附件上传；游戏目录包是否换 lite / full；旧版双表是否需要提供自动迁移或提示；发布说明/工坊简介/PDF 说明书是否同步更新与回填最终哈希。
