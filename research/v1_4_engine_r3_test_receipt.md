# v1.4-engine-r3 验收测试明细回执

- **分支**：`v1.4-engine-r2`（基线 `commit:ce9b1c7`；本次实施前 HEAD `commit:a5d347f`）
- **规格**：`SPEC_v1_4_ENGINE.md`（版本 `v1.4-engine-r3`「底层根治定稿」）；配套内容包格式见 `SPEC_v1_4_CONTENT_PACK.md`
- **运行环境**：Godot `4.7.2.stable.official.ed1daf0bf` 无头模式（`--headless --path . --script <测试脚本>`）、Python 3 + pytest
- **执行日期**：2026-12-16
- **本地日志目录**：`research/_local_refs/v1_4_engine_r3_20261216/`（本地忽略目录，仅留档不入库）

本版在 `v1.4-engine-r2`（`a5d347f`）基础上落地 **4 项架构根治 + Option B 去硬编码**：①事件/状态解耦（`reactive` 仅消费瞬时钩子，移除 `affection<=-1` 伪钩子）；②统一全局世界时间坐标（跨房 `hist_len` 不再误杀）；③CK3 单池空签槽（`nothing_weight` / `rest_mult` / `pity_div`，取代 `gate_chance` 硬门禁）；④引擎调参收口 `store.gd` SSOT + 叙事模板外置 `defaults/narrative_templates.json`。

---

## 1. 复用的原 v1.3 全量回归（14 套，最终源码字节，均 0 失败）

| 套件 | 日志文件 | 结果 | 失败 |
| :--- | :--- | :--- | ---: |
| `tests/batch_a_content.gd`（默认） | `suite_batch_a_content.log` | 4 groups, 60 checks | 0 |
| `tests/batch_a_content.gd -- --personal` | `suite_batch_a_content_personal.log` | 5 groups, 90 checks | 0 |
| `tests/batch_a_world.gd` | `suite_batch_a_world.log` | 3 groups, 106 checks | 0 |
| `tests/phase1.gd` | `suite_phase1.log` | 10 groups, 406 checks | 0 |
| `tests/phase2.gd` | `suite_phase2.log` | 7 groups, 196 checks | 0 |
| `tests/phase3_backend.gd` | `suite_phase3_backend.log` | 9 groups, 376 checks | 0 |
| `tests/phase3_ui.gd` | `suite_phase3_ui.log` | 5 groups, 83 checks | 0 |
| `tests/sim_1000.gd` | `suite_sim_1000.log` | 3 × 1000 turns, 10515 checks | 0 |
| `tests/v1_2_ux_fix.gd` | `suite_v1_2_ux_fix.log` | 12 groups, 155 checks | 0 |
| `tests/v1_2_phase3.gd` | `suite_v1_2_phase3.log` | 7 groups, 63 checks | 0 |
| `tests/v1_2_2_oneclick.gd` | `suite_v1_2_2_oneclick.log` | 28 checks | 0 |
| `tests/module7.gd` | `suite_module7.log` | 1190 checks（对拍 max_abs_error=0.0000000000000284） | 0 |
| `tests/batch_b_notes.gd` | `suite_batch_b_notes.log` | 42 checks | 0 |
| `tests/v1_3_r1_r9.gd` | `suite_v1_3_r1_r9.log` | 11 groups, 115 checks | 0 |
| `tests/batch_b_state.gd -- --samples` | `suite_batch_b_state_samples.log` | 221 checks | 0 |

- 14 套 Godot 无头回归合计 **13,556** 项断言、**0** 失败；另 `--personal` 90/90；`pytest` 6/6，全部退出码 0。
- 各套日志仅含既有预期告警（总线缺失/版本不符静默停用、只读模板回退），无脚本错误、无引擎错误。本版仅对失败项做最小修复：隔离 `pck_smoke` 三段漏斗冒烟原用已废弃的 `gate_chance=1.0` 强压专属层，改为 r3 单池语义 `nothing_weight=0.0`（等价旧 `gate=1.0`），断言未变。

---

## 2. R1–R6 逐场景明细（`tests/v1_4_r1_r6.gd`）

**总结果**：`8 groups, 2405 checks, 0 failures, scenes 52 pass / 0 fail / 0 pending`（退出码 0，运行期零引擎/脚本错误）。

> 夹具说明：`sig(...)` 为 `track="signature"` 卡（带 `rarity_tier`/`cadence_tier`，禁裸 `base_weight`/`cooldown_mins`）；`amb(...)` 为 ambient 日常卡；外部信箱写入各隔离目录 `gensokyo_director_external_hooks.json`；时间戳以 `total_mins = day×1440 + mins`、`hist_len` 记账。

### R1 三层隔离 + 同卡限次 + 原地不刷新 + 离开 3 回合再回刷新（7 场景，累计 70 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| R1-1a | 激活钩子优先进第一层并计入消费账本 | 神社 480/hist1，`memory_hooks=答应帮灵梦整理赛钱箱的账目` → `layer=reactive`、`card=rxn_promise`、`hook_id=memory_bbbcac...`、`consumed_hooks={total_mins:7680,hist_len:1}`、`today_ambient=0` | PASS |
| R1-1b | 第一层用满/无信号让位第二层不挤占额度 | 灵梦 `char_until=7860`、魔理沙好感 -1、原钩子已消费 → `bus=0`、`layer=signature`、`picked=sig_marisa_b` | PASS |
| R1-2 | 第二层同卡同日不重复 | 首抽 `sig_marisa_b`，`card_until[first]=8400`，600/hist2 `rows=["sig_reimu_a"]` | PASS |
| R1-3 | 原地待着不刷新第二次专属卡 | 590/hist2、700/hist3 均 `locked=true`、`layer=ambient` | PASS |
| R1-4a | 离开满 3 回合再回触发当地另一张专属卡 | 2 回合返回仍锁；满 3 回合后 600 返回 `layer=signature card=sig_reimu_a`，当日 signature 计 2 | PASS |
| R1-4b | `idle_ticks` 移动轨迹 3 回合后解驻留锁 | away 3 条后 `unlocked`，`ticks=4`，600/idle4 返回 `layer=signature card=sig_reimu_a` | PASS |
| R1-5 | 无第一/二层命中时第三层保持 v1.3 基准 | 纯日常池 `plain_layer=ambient`、`pool_rows=["amb_visit"]`、`skipped={signature_track:2,hook_types_only:1}`；关闭 `signature_enabled` 后 `ambient` | PASS |

### R2 穿透、同地缓冲、换图清缓冲与自定义节奏（7 场景，累计 165 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| R2-1a | 同地第 1 回合拦连发且长冷却卡不入池 | `layer=blocked reason=track_b_buffer`、`skipped.card_cooldown=1`、`card_until=9120` | PASS |
| R2-1b | 同地第 2 回合起第二层穿透第三层长冷却 | `layer=signature card=sig_a`，amb_long 仍 `card_cooldown`、pace `cooldown` | PASS |
| R2-2 | 换图首回合清第二层缓冲不清第三层冷却 | 换人间之里 `layer=signature card=sig_v`，`card_until[amb_long]=9120`、`skipped.card_cooldown=2` | PASS |
| R2-3 | 统一节奏配置默认值收口 SSOT | `reactive.daily_cap=1`；`track_b` idle2/away3/nothing120；`rarity_weights{25/40/60/85}`；`cadence{720/1440/2880/0}` | PASS |
| R2-4 | 配置校验/读取与空签槽确定性 | `coerce=PASS config=PASS`；空签权重 0 时 `60/60` 命中专属，巨大 `0/60`，默认呈概率分布 `5/60` | PASS |
| R2-5 | `custom_daily_cap`(-1/2/5) 与 `custom_idle_turns` 生效 | cap2/cap5→`daily_limit`、cap-1 放行；idle12→`cooldown` 门槛；`tick_cap12=12`、默认 `8` | PASS |
| R2-6 | `pace_block` 原签名与既有行为不变 | `signature_preserved=true`；120 组 `mismatches=0` | PASS |

### R3 永久限次 + `consumed_hooks` + SL 回退 + `void_pending`（8 场景，累计 251 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| R3-1a | `max_triggers=1` 专属卡永久不二次触发 | 第 20 天 `blocked=max_triggers`、`rows_empty=true`、`layer=ambient` | PASS |
| R3-1b | `max_triggers=1` 日常卡同日不再入池 | `blocked=max_triggers`、`skipped.max_triggers=1` | PASS |
| R3-2a | 已消费记忆钩子跨天不二次触发 | `consumed={7680,1}`；第 6 天 `day6_bus=0`、`day6_layer=ambient` | PASS |
| R3-2b | 外部信箱已消费 `hook_id` 不重复 | 首日 `consumed.ext_r3={7680,1}`；次日 `bus=ext_keep2`、`rows=ext_keep2` | PASS |
| R3-3a | SL `trim` 回退同步恢复两表与当日次数 | `trim` 后 `records=0`、`triggers_has=false`、`consumed_size=0`、钩子可再触发 `layer=reactive` | PASS |
| R3-3b | SL 两段回退依次恢复账本与驻留锁 | trim1 保留 signature 段；trim2 全清并恢复可重抽 | PASS |
| R3-4a | `void_pending` 撤回未出场访客同步恢复限次/锁 | `void=true`、`records=0`、`triggers/daily/locked=false`、重规划 `signature` | PASS |
| R3-4b | `presented` 后不可 `void_pending`；未出场 reactive 可回退 | `presented_void=false`、`consumed_kept=true`；未出场 `void=true` 后全清并 `layer_after=reactive` | PASS |

### R4 双档同框、门控扩展与变体防绕过（10 场景，累计 319 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| R4-1a | `optional_co_present` 缺席不拦截并切单人 | `rows=1 solo=true co_present=false`，注入单人表现句、原 pick 未被污染 | PASS |
| R4-1b | `optional_co_present` 在场/同行切双人 | companions/portraits 两组 `co_present=true`、`ids=[魔理沙]`、注入双人表现句 | PASS |
| R4-2a | `required_co_present` 缺席 100% 拦截 | `blocked=co_present_missing`、`rows=0`、`layer=ambient` | PASS |
| R4-2b | 缺 `portraits`/`companions` 按 pending 拦截 | 3/3 变体 `co_present_pending`、rows 空、`ambient` | PASS |
| R4-2c | `required_co_present` 在场放行 | `blocked=''`、`rows=1`、`layer=signature card=sig_req` | PASS |
| R4-3a | `min_affection` 精确门控 | 29→`min_affection`；30→`rows=["sig_min"]` | PASS |
| R4-3b | `max_affection` 门控与负好感卡只许 long | 0→`max_affection`；-1→放行 `rows=["sig_grump"]`；short 档负好感 `short_rejected=1` | PASS |
| R4-3c | `has_promise` 精确门控（无/记忆/外部/要求无） | 无钩子→`has_promise`；记忆/外部→`reactive`；`has_promise=false` 反向拦截 | PASS |
| R4-4 | `variants` 越权卡加载期 100% 拒收 | `kept=2 rejected=8/8 invalid_card=true` | PASS |
| R4-5 | 运行时零引用 `ForcePortraits` | `files=7 force_portraits_hits=0` | PASS |

### R5 损坏字段与坏信箱 `pending` 熔断（5 场景，累计 421 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| R5-1a | 篡改 `card_triggers` 六种坏形状全 pending | `shapes_blocked=6/6`、老存档缺字段补空不标损坏 | PASS |
| R5-1b | 落盘 `card_triggers` 篡改：读档不崩溃且粘性拦截 | `corrupt=true disk_flag=true`、二次读档仍 `reload_corrupt=true` | PASS |
| R5-1c | 篡改 `consumed_hooks` 七种坏形状熔断信号池 | `shapes_blocked=7/7`、快照侧标记 `snapshot_flag_bus=0` | PASS |
| R5-2 | 坏同框数据：required pending / optional 单人 | `variants_ok=3/3`、`required_pending=true`、`optional_solo=true` | PASS |
| R5-3 | 坏信箱/未来全局时间/过期/未知 0 误放行 0 崩溃，旧 `hist_len` 忽略 | `bad=4/4`；混合 14 条保留结构合法 8 条、`bus` 仅全局时间/来源日合法 4 条；消费后不复活 | PASS |

### B1 盲审返工必补黑盒（10 场景，累计 539 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| B1-1a | `variants` 运行期按 `when` 选中覆盖三字段 | `plain=清晨标题 memo=备忘标题 noon=原卡标题`，不污染原卡 | PASS |
| B1-1b | `{hook_summary}` 占位符替换 / 自然句追加双分支 | 占位符原位替换；无占位符自然追加；超长剥离花括号并截断 70 字；空摘要整行省略 | PASS |
| B1-2 | 外部信箱与原生记忆钩子同回合共存/去重/次日接力 | `bus=2 order=[memory,external]`；`day6_bus=ext_coexist`；同回合仅消费一条 | PASS |
| B1-3 | `load_event_packs()` 真实目录加载/覆盖/Track B 拒收/缺目录回退 | `cards=4 main_title=覆盖后标题`；`rejected=[pack_bad_ids,pack_bad_weight]`；`no_dir_cards=2` | PASS |
| B1-4a | `custom_daily_cap`(-1/0/3) 多回合真实门控 | `results=["-1:6/","0:2/daily_limit","3:3/daily_limit"]` | PASS |
| B1-4b | `custom_idle_turns`(3/默认) 多回合空闲门槛 | `results=["3:blocked=3,ok=3","0:blocked=5,ok=1"]`，拦截均 `cooldown` | PASS |
| B1-5a | `tick_idle` 满额滚动保留离地轨迹并解驻留锁 | `ticks=8 home=8`、满额后 away 3 条 `unlocked=true` | PASS |
| B1-5b | offstage 反应卡按信号池类型匹配而非钩子归属人 | `rows=1 layer=reactive cid='' neg_bus=0` | PASS |
| B1-5c | 无专属候选时跳过 `track_b_buffer` 回落第三层 | `absent_layer=ambient`、`present_layer=blocked track_b_buffer` | PASS |
| B1-5d | 损坏账本下非限次卡 flush 保留磁盘原坏现场 | `disk_before=tampered disk_after=tampered corrupt_flag=true records=1` | PASS |

### S1–S4 v1.4-r3 根治项专项验收（累计 2384 checks，0 失败）

| 子项 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| S1 | SSOT 去硬编码静态扫描 | 10 个运行时脚本零 `gate_chance`、零「钩子线索」；引擎改用 `Store.PACE/TIME_SLOTS/HOOK_WINDOW_SIZE`；`notes.gd` 不再写死 HEADER/AFTER/BUDGET；模板外置文件存在 | PASS |
| S2 | 注入正文零元词汇红线 | `compose` 输出不含 `玩家`/`钩子线索`/`visitor_arrival`/`untracked_promise`；亲密回合同样干净 | PASS |
| S3 | 300 游戏日节奏模拟（900 回合双跑） | `turns=900`、同时出现专属 `sim_sig=6` 与日常 `sim_amb=594`、每日日常 ≤ 上限 `max_day_amb=2`、相同状态两次逐回合一致、记录数吻合 | PASS |
| S4 | 空签保底与 SL 回档 | 连空 30 次后命中显著提升 `pity=12`（基线 `2`）；回档后 `track_b_miss` 连击清零 | PASS |

### R6 成品包与隐私扫描（引擎内复验，4 场景，累计 2404 checks，0 失败）

| 场景 | 验收点 | 关键实测 | 结论 |
| :--- | :--- | :--- | :--- |
| R6-1 | 未压缩成品 PCK 结构与源码一致性 | `bytes=349529 sha256=4c836b32...ec57b7 entries=14 runtime_match=10/10 defaults_match=2/2 modmeta=GensokyoDirector@1.2.2 uncompressed=true`（含 `narrative_templates.json` 逐字节一致） | PASS |
| R6-2 | 源码/配置/测试/验收报表隐私扫描 | `files_scanned=46 privacy_hits=0` | PASS |
| R6-3 | 成品 PCK 内容隐私扫描 | `entries_scanned=14 privacy_hits=0` | PASS |
| R6-4 | 本分支 Git 历史隐私扫描 | `git_history_privacy_hits=0 diff_checked=true` | PASS |

---

## 3. 300 日模拟统计（S3/S4 引擎内）

- **S3 节奏模拟**：`turns=900`（=300 游戏日 × 每日 3 回合采样），全程返回分层；`sim_sig=6`（专属命中）、`sim_amb=594`（日常命中）、`max_day_amb=2`（每日日常不超过 medium 上限 2）；相同世界状态两次模拟逐回合一致；`records == sig + amb + 离场回合`。
- **S4 空签保底**：以 24 个不同采样比较，连空 30 次后专属命中 `pity=12` 次 vs 基线 `2` 次（`pity=12/2`），空签权重按 `nothing_weight / pow(pity_div, miss_streak)` 显著衰减；`Store.track_b_miss_streak` 回档后由 6 清零。

## 4. SSOT 静态检查（S1）

- 10 个运行时脚本全部：无 `gate_chance` 两段式硬门禁残留、无「钩子线索」元词汇；`director_engine.gd` 不再复制 `hooks.size()-16` 与 `"low": [8,1]` 等常量，改用 `Store.PACE` / `Store.TIME_SLOTS` / `Store.HOOK_WINDOW_SIZE` 别名；引擎无 `affection_` 伪钩子静态 ID。
- `notes.gd` 不再写死 `HEADER` / `AFTER` / `BUDGET:=650`，叙事模板与预算收口 `store.gd` 与 `defaults/narrative_templates.json`；`notes.gd`、`director_content.gd` 均不含「玩家」。

---

## 5. 打包、隔离冒烟与单测

- **未压缩成品包**（复用本轮已重打的 `dist/gensokyo_director.pck`，未再重打）：PCK v4 / Godot 4.7.2 / `flags=2` / `file_base=112`，**349,529 字节**，**14 条目**（`mods/gensokyo_director/defaults/narrative_templates.json` + 10 个运行时 `.gd` + `modmeta/mod.json`(`GensokyoDirector@1.2.2`) + 2 个 `defaults/` 公开表 37 角色 / 22 卡），SHA256 `4C836B3235ED26F7EE29B4830FC9D928F499A68536555AB99401620593EC57B7`；载荷未压缩。`pack_pck.log` 记录 `Verified [full]: 14 entries, 349529 bytes, privacy_hits=0, extra_entries=0`。
- **无源码隔离宿主冒烟**：宿主目录仅含 `project.godot`、`tests/host.gd`、`tests/pck_smoke.gd`（不含 `mods/` 源码），运行 `pck_smoke.gd -- --variant=full` 退出码 0，`smoke_full.log`：
  - `PCK smoke [full]: pack-only UI mount, bus, GS arrival, PB note, move cleanup, JSON and unload; 30 checks, 0 failures`（含叙事模板随包校验与 v1.4 三层漏斗 reactive→signature→ambient 冒烟）。
- **Python 单测**：`pytest tests/test_sim_turns.py tests/test_pack_pck.py -q` → `6 passed`（`suite_pytest.log`）。

---

## 6. 四处确定性隐私扫描（原始结果，脱敏）

- **规则来源**：`tools/pack_pck.py::privacy_patterns()` —— 8 段确定性字节正则（盘符路径、UNC/转义路径、敏感系统目录、凭据文件名、私钥头、常见密钥前缀、明文密钥赋值、存档槽位文件名）＋当前账号名与 `research/_local_save_samples` 只读样本文件名字面量；命中内容一律不回显，仅输出计数与范围。

扫描① 源码/配置/模板/测试/报表/`LOG.md`：

```text
[scan-1 source] files_scanned=46 patterns=2 privacy_hits=0
```

扫描② 仓库根目录 `README.md` 与 `SPEC*.md`：

```text
[scan-2 docs] files_scanned=4 names=README.md,SPEC_v1_3.md,SPEC_v1_4_CONTENT_PACK.md,SPEC_v1_4_ENGINE.md patterns=2 privacy_hits=0
```

扫描③ 成品 `dist/gensokyo_director.pck` 全部条目：

```text
[scan-3 pck] entries_scanned=14 bytes=349529 sha256=4c836b3235ed26f7ee29b4830fc9d928f499a68536555ab99401620593ec57b7 patterns=2 privacy_hits=0
```

扫描④ 本分支 Git 历史（HEAD 可达提交消息 + 相对基线 `ce9b1c7` 的 diff）：

```text
[scan-4 git] commits_scanned=24 messages_privacy_hits=0 diff_privacy_hits=0 diff_checked=true base=ce9b1c7 patterns=2 privacy_hits=0
```

> 说明：扫①在回执落盘前记为 46 文件；回执 `research/v1_4_engine_r3_test_receipt.md` 与更新后的 `LOG.md` 纳入后复跑，命中数恒为 0。扫④为提交前值（含本轮改动）；提交后复跑四处，计数随本轮提交增加但 `privacy_hits` 仍为 0（提交后原始结果见 `privacy_scan_postcommit.log`）。四处均 `privacy_hits = 0`。

---

## 7. 交付边界与 `director_ui.gd` 零改动证明

- **`director_ui.gd` 零改动**：`git diff mods/gensokyo_director/director_ui.gd` 输出为空（无任何差异）；`git diff --name-only a5d347f..HEAD` 不含 `mods/gensokyo_director/director_ui.gd`。
- **未改其它红线**：未改 `modmeta/mod.json` 版本（保持 `1.2.2`）、未改 `README.md`；未调用/依赖 `ForcePortraitsModUI`；未改 `Rules.pace_block` 原签名（R2-6 已验证）；未打 Tag、未 push、未改游戏安装目录。
- **提交范围**：本轮 r3 仅暂存源码/模板/打包脚本/测试、`research/v1_4_engine_r3_test_receipt.md` 与 `LOG.md`；未纳入 `AGENTS.md`、`SPEC.md`、`.codeartsdoer/`、`.security/`、`tests/_repro_r2.gd`、`packs/` 及未跟踪文档。
- **原始日志**：`research/_local_refs/v1_4_engine_r3_20261216/`（`v1_4_r1_r6.log`、`smoke_full.log`、`suite_pytest.log`、`privacy_scan.log`、`pack_pck.log` 等，本地忽略目录，仅留档不入库）。
