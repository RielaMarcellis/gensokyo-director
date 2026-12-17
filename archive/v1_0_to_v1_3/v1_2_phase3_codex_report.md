# gensokyo-director v1.2 Phase 3 本地执行报告

- 日期：2026-12-12
- 执行方：本地 Claude Code（按 `TASK_PHASE3_FOR_CODEX_merge_fit_test.md` 直接执行）
- 风险档位：L3
- 输入绑定：`Phase1A+1B_vs_v1.1_patch.diff`，sha256 `c825c85ac4dc420926e44dd36c5ca771c806ce00cfd5ba16e292af48c74d68f4`
- 基线：`commit:82b17a3`（工作树是未提交的 v1.1 基线，本任务未新增提交）
- 输出绑定：`dist/gensokyo_director.pck`，sha256 `235451bd81139f8ff2c273b951010f65d95dcc35a1b1ce0030c6dc33ffbe985d`

## 一、结论

补丁已合入，`director_ui.gd` 零改动。合入时发现并修复了一处云端交付里的 Godot 4.7.2 编译级缺陷（`store.gd:724` 的局部变量无法推断类型），首次 `git apply` 还静默漏掉了两个文件，均已补齐并逐文件对镜像校验。

既有 11 套无头回归与新增 v1.2 实测全部通过：既有 72,720/72,720，新增 63/63。真实存档的只读蒙特卡洛拟合全部护栏达标，`store.gd` 的 `remote` / `world` / `taste` 初始常数直接锁定，未改任何常数。最终 `.pck` 已打包、读回并做成品冒烟（22/22）。

10 项 v1.2 实测中，8 项在纯逻辑与运行态均得到实锤；第 5 项的 `mapped` 受当前 CardDB 实际人数限制（不是映射缺陷）；第 9 项的纯逻辑已通过，但无头主菜单会话无法完成“立绘是否提前弹出”的实机观察，列为待人工实机复核，未改 SPEC。

## 二、合入与修复

1. 补丁 `Phase1A+1B_vs_v1.1_patch.diff` 的 8 个 `.gd` 文件全部合入，含新增的 `taste_bridge.gd`、`taste_fallback_db.gd`；`gensokyo_director_card_tester.py` 从镜像同步。逐文件按“去 CRLF 后 sha256”与镜像比对，9 个文件全部一致。
2. `store.gd` 与镜像仅差一行：`var last := ...` 改为 `var last: int = ...`。这是本地 Godot 4.7.2 的编译阻断，Python 双轨测不到；修复前 `phase1` 为 76/172（`GDScript::reload` 在 `store.gd:724` 报类型无法推断），修复后 406/406。没有改测试期望值来迁就它。
3. 首次 `git apply --verbose` 对 `GensokyoDirector.gd` 与 `director_content.gd` 报成功但实际未写入；用 `--include` 单独补应用后，两个文件与镜像逐字节一致（去 CRLF 比较）。其余 6 个文件未受影响。
4. `pack_pck.py` 的运行时清单补入 `taste_bridge.gd` 与 `taste_fallback_db.gd`，成品包从 8 个脚本变为 10 个。
5. `director_ui.gd` 合入前后 sha256 均为 `c63a787e5726c6bd55f1525ce88cc7dcee0e653a0435dc487a186431b7fb8657`。它出现在 `git diff --name-only` 里，是因为工作树在任务前就带着 v1.1 的未提交改动，不是本任务改的。
6. Python 校验器双版全绿：公开版 100/100 硬指标、个人隔离版 107/107；`--engine` 与 `--store` 均逐项一致。

## 三、无头回归与新增实测

全部从仓库根目录运行，Godot 为 `4.7.2.stable.official.ed1daf0bf`，控制台版。

| 套件 | 断言 | 退出码 |
| :--- | ---: | ---: |
| `phase1` | 406/406 | 0 |
| `phase2` | 196/196 | 0 |
| `phase3_backend` | 368/368 | 0 |
| `phase3_ui` | 83/83 | 0 |
| `sim_1000`（三档各 1,000 回合） | 69,996/69,996 | 0 |
| `batch_a_content -- --personal` | 90/90 | 0 |
| `batch_a_world` | 106/106 | 0 |
| `batch_b_notes` | 42/42 | 0 |
| `batch_b_state -- --samples` | 221/221 | 0 |
| `module7`（12 快照、125 对候选） | 1,190/1,190 | 0 |
| `pck_smoke`（最终包，隔离宿主） | 22/22 | 0 |
| `v1_2_phase3`（新增） | 63/63 | 0 |

合计 72,783 项断言，退出码全 0；其中既有 11 套 72,720，新增 63。

随 v1.2 规格更新了三处既有测试预期，均为规格变化而非放水：公共区拥挤门槛 3→5（`phase1`、`batch_b_state`）、`_try_event` 增加 `intimate` 参数（`sim_1000` 探针签名）、`Host.World` / `Host.Schedule` 补齐伴侣与日程字段（供新测试使用）。`module7` 的断言数从 788 增加到 1,190，是因为补了非中性世界快照与对应字段比对。

## 四、10 项 v1.2 实测

| # | 项 | 环境 | 结果 | 实测要点 |
| :---: | :--- | :--- | :--- | :--- |
| 1 | `_seasons_table` 实机读常量 | 纯逻辑 + 运行态 | PASS | 热挂子类的 `SEASONS` 只在基类脚本常量表里也能读到；第 1/30/31/61/91/121 天依次为盛夏/盛夏/深秋/寒冬/早春/盛夏。实机 `GameState` 的常量表存在、长度 4，第 1 天返回“盛夏”。 |
| 2 | 异变三接口双态 | 纯逻辑 + 运行态 | PASS | 未装三接口 → `available=false`、`active=false`、零报错；已装但无异变 → `available=true`、`active=false`；实机当前为后者。活跃态由合成快照覆盖。 |
| 3 | `get_incident_data()` 零污染 | 纯逻辑 + 运行态 | PASS | 调用前后对返回字典做 JSON 全量比对，纯逻辑与实机均为完全一致。 |
| 4 | 流言疲劳、饮食冷却与读档回滚 | 纯逻辑 | PASS | `cooldown_visits=0` 关闭；`skip_last` 语义；读档 `trim` 会回滚未来的 `taste_used` / `rumor_used`；`_active_rumors` 在注入满次数后把流言移出活跃池；流言组合键去重与降序通过。 |
| 5 | 外部 `card_tastes.json` 实读 | 纯逻辑 + 运行态 | PASS（范围说明） | 实机 `res://mods/data/card_tastes.json` 存在，日志为 `taste_bridge mode=connected mapped=32 skipped=42 fallback=67`，仅 1 条日志。当前 CardDB 只有 45 人，外部库有 74 条；32 人命中（26 条显示名直配 + 6 条别名），其余 13 名 CardDB 角色走内置库/原型回退，42 条外部条目是当前 CardDB 里没有的稀客。缺失外部库时纯逻辑测到 `fallback_only` 且仅 1 条日志。`mapped≈74` 在本机阵容下不可达，原因是阵容交集只有 32 人，不是别名表漏配。 |
| 6 | 正式赴约保护 | 纯逻辑 | PASS | 约定时间窗内进入约定地点，日志出现 `skip M1 player_date_window`，无到场、无记录；约定角色的可用性被标为 `player_date`；全程未写入 `is_player_date`，账本也不落该字段；已赴约后保护解除。`{pending_promise}` 只读升级返回“今天 HH:MM 在约定地点与玩家有约”。 |
| 7 | 650 字预算与便签 | 纯逻辑 | PASS | 增量 ≤ 650；71 字的 `world_hook` / `taste_hook` 整行省略；36 字来访理由整句省略；恰好 70 字的 hook 仍注入；`{pending_promise}` 优先命中正式约定；原协议字段保留。 |
| 8 | Module 7 非中性快照对拍 | 纯逻辑（GDScript↔Python） | PASS | 新增“异变活跃 + 流言持有 + 不可用名单 + 未探索远客”快照；12 快照、125 对候选，权重/世界乘子/远客标志/群落全部对齐，最大绝对误差 `2.84e-14`（< `1e-6`）。 |
| 9 | M4 `SOFT_CAST` 立绘时机 | 纯逻辑 + 运行态观察 | 纯逻辑 PASS；实机待人工复核 | 纯逻辑：亲密回合命中伴侣后便签包含 `cast_sync_cast`、伴侣 ID 与“门外”征兆，不拼流言/饮食钩子。实机：`allow_intimacy_visitor=true` 下已走到 `R5 partner_only`，伴侣白名单池与私密拥挤判定生效；但无头启动停在主菜单，宿主对合成到场的回执为 `arrival_unconfirmed`，立绘数保持 2→2，主场景也没有 `cast_sync_cast` 方法，因此“开门前立绘是否提前弹出”无法在本轮客观观察。未改 SPEC，列为待人工实机复核。 |
| 10 | 人群拥挤上限 5/3 | 纯逻辑 | PASS | 公共区 4 人放行、5 人记 `R6 crowded`；私宅主卧 2 人放行、3 人记 `R6 crowded`；亲密回合一律按私密档；配置键与 `--store` 同步检查通过。 |

## 五、真实存档蒙特卡洛拟合

只读读取本机真实存档，用个人隔离表与升级版 `card_tester.py` 的慢速路径统计；报告中只保留聚合量，不含存档文本、角色、剧情或路径。

| 指标 | 实测 | 验收区间 | 结果 |
| :--- | ---: | :--- | :--- |
| 已相识人数 | 24 | — | — |
| 好感范围 / 负好感人数 | -10 ~ 58 / 3 | — | — |
| 当日日程条数 | 15 | — | — |
| `low` 混合作息日均 | 0.997 | 0.95 ~ 1.00 | PASS |
| `medium` 公共区日均 | 1.919 | 1.70 ~ 2.00 | PASS |
| `high` 混合作息日均 | 2.593 | 2.30 ~ 2.60 | PASS |
| 平时远客占比 | 0.9297% | ≤ `cap_normal` 6% | PASS |
| 异变期远客占比 | 1.5836% | ≤ `cap_incident` 15% | PASS |
| 未探索远客乘子范围 | 0.21 ~ 1.00 | ≥ `m_floor` 0.1 且 ≤ 1.0 | PASS |
| 异变世界乘子 | 1.495 | `m_min` 0.7 ~ `m_max` 1.5 | PASS |
| 标签系数（爱热闹 / 宅居） | 1.3 / 0.6 | ≤ `f_tags_max` 1.6 | PASS |
| 饮食压制（负好感 / 异变 stage 2 / 常态） | 0.5 / 0.5 / 1.0 | 0.5 / 0.5 / 1.0 | PASS |

结论：全部护栏通过，`remote` / `world` / `taste` 初始常数直接锁定。本轮未调整任何常数；`store.gd` 的唯一改动是前述类型标注。

## 六、最终 `.pck` 与运行态探针

- `dist/gensokyo_director.pck`：10 个运行时脚本，221,118 字节，sha256 `235451bd81139f8ff2c273b951010f65d95dcc35a1b1ce0030c6dc33ffbe985d`。
- 打包器读回：`privacy_hits=0 / extra_entries=0`；`--verify-only` 与构建输出的大小、SHA256 一致。
- 成品冒烟：在不含 `mods/` 源码的隔离工程里直接挂载最终包，22/22 通过；入口、前端、总线注册、GS 到场、PB 便签、换区清场、三份 JSON 与卸载均正常。
- 运行态探针：独立临时 `user://`，只读复制运行所需 MOD 与框架文件，未写真实存档或真实 `user://mods`。结果：`GameState` / `ScheduleManager` / `CardDB` / 导演 / 总线全部存在；季节常量四季表可读且第 1 天为“盛夏”；异变三接口存在、当前 `active=false`、`get_incident_data` 零污染；饮食桥接 `connected` 且只记 1 条日志。探针结束后已退出，临时目录保留在本地供复核，不随交接箱外发。

## 七、三点隐私扫描

| 扫描点 | 命中 | 说明 |
| :--- | :--- | :--- |
| 最终 `.pck` | 0 | 打包器逐载荷扫描，`privacy_hits=0 / extra_entries=0`。 |
| 当前仓库（`git ls-files`，36 个文件） | 1 个文件、2 处 | 仅 `AGENTS.md` 的安全规则正文里出现两处凭据文件名示例；它们是规则本身的示例，不是凭据、路径或存档内容。 |
| Git 历史（17 个提交） | 1 个提交、2 处 | 仅 `429a230`（加入 `AGENTS.md` 的提交）同样命中这两个规则词。 |

实质命中（绝对路径、用户名、真实存档文件名/内容、token/密钥）为 0；字面扫描因 `AGENTS.md` 的规则措辞得到 2 处。未删改规则正文，也未改写 Git 历史（两者都需要本人决定）。最终包本身为 0。

## 八、改动范围与绑定

以任务前的未提交工作树为基线，本轮任务 diff 涉及：

- 运行时：`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/director_content.gd`、`director_engine.gd`、`notes.gd`、`store.gd`、`world.gd`、`taste_bridge.gd`（新）、`taste_fallback_db.gd`（新）。
- 工具：`tools/gensokyo_director_card_tester.py`、`tools/pack_pck.py`。
- 测试：`tests/host.gd`、`phase1.gd`、`sim_1000.gd`、`batch_a_world.gd`、`batch_b_state.gd`、`module7.gd`、`module7_oracle.py`、`fixtures/seasons_base.gd`（新）、`fixtures/seasons_hot.gd`（新）、`v1_2_phase3.gd`（新）。
- 回执：`LOG.md`。

`git diff --name-only`（相对 `HEAD 82b17a3`）另有任务前就存在的 v1.1 未提交改动：`LOG.md`、`SPEC.md`、`director_ui.gd`、`tests/pck_smoke.gd`、`phase2.gd`、`phase3_backend.gd`、`phase3_ui.gd` 等。它们不是本轮任务改的，审计时请以 `phase3_vs_pre_merge.diff` 为准。

本报告按 `AGENTS.md` #6 未提交、未改 `README.md`，等待本人核验后再决定提交与对外发布。Phase 4 跨家族盲审的绑定值用最终 `.pck` 的 SHA256 与本轮任务 diff 文件。

## 九、待决策与未完成

1. 第 9 项“开门前立绘是否提前弹出”需要一次带真实存档的实机回合观察；当前无头主菜单会话做不到，已如实记录为待复核项，未改 SPEC。
2. `AGENTS.md` 规则正文里的两处凭据文件名示例会触发字面隐私扫描；是否改写规则或把该文件加入扫描白名单，需要本人决定；改写规则也不清除 `429a230` 的历史命中。
3. 对外发布前仍需处理仓库里已跟踪的旧 v1.0 个人表；本轮未删除，按既有约定等本人确认。
4. `README.md` 的 v1.2 配置说明、最终提交与云盘归档，按任务书留到 Phase 4 盲审与本人验收之后。