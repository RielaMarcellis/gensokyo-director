# v1.4-engine-r2 验收测试明细回执

- **分支**：`v1.4-engine-r2`（基线 `commit:ce9b1c7`）
- **规格**：`SPEC_v1_4_ENGINE.md`（版本 `v1.4-engine-r2`，SHA256 `7400CA553989D62D399C16DE620D250AD2AD4A52966698215C9EC6ABF29F7FC2`）；模拟卡夹具与外部信箱格式对照 `SPEC_v1_4_CONTENT_PACK.md`
- **运行环境**：Godot `4.7.2.stable.official.ed1daf0bf` 无头模式（`--headless --path . --script <测试脚本>`）
- **执行日期**：2026-12-16
- **新增黑盒测试**：`tests/v1_4_r1_r6.gd` —— `v1.4 R1-R6: 7 groups, 554 checks, 0 failures, scenes 51 pass / 0 fail / 0 pending`（退出码 0，运行期零引擎/脚本错误）
- **主要日志目录**：`research/_local_refs/v1_4_engine_r2_rework_20261216/`（本地忽略目录，仅留档不入库）

---

## 1. 原 v1.3 全量回归（最终源码字节）

| 套件 | 日志文件 | 结果 | 失败 |
| :--- | :--- | :--- | :--- |
| `tests/batch_a_content.gd`（默认模式） | `suite_batch_a_content.log` | 4 groups, 60 checks | 0 |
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
| `tests/batch_b_state.gd -- --samples` | `suite_batch_b_state.log` | 221 checks | 0 |
| `pytest tests/test_sim_turns.py tests/test_pack_pck.py -q` | `suite_pytest.log` | 6 passed | 0 |

- 14 套 Godot 无头回归合计 **13,556** 项断言、**0** 失败；另 `--personal` 90/90、`pytest` 6/6，全部退出码 0。
- 各套日志中仅出现既有预期告警（总线缺失/版本不符静默停用、只读模板回退），无脚本错误、无引擎错误。

---

## 2. R1–R6 逐场景明细（`tests/v1_4_r1_r6.gd`）

> 夹具说明：`sig(...)` 为 `track: "signature"` 卡（`rarity_tier`/`cadence_tier`，无裸 `base_weight`/`cooldown_mins`）；`amb(...)` 为 `track` 缺省（ambient）日常卡；外部信箱写入各测试隔离目录的 `gensokyo_director_external_hooks.json`；所有时间戳以 `total_mins = day×1440 + mins`、`hist_len` 记账。场景实测字段直接取自测试脚本的不回显结构化输出。B1-5c 的同地种子记录改用无署名（cid 为空）日常记录，仅隔离「同地缓冲」变量，避免该角色 180 分钟 `char_cooldown` 提前把专属候选排除、误判为无候选；断言未改动。

### R1 三层隔离 + 同卡限次 + 原地不刷新 + 离开 3 回合再回刷新（7 场景，70 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| R1-1a | 激活钩子优先进第一层并计入消费账本。神社 480/hist1，灵梦+魔理沙在场，`memory_hooks=["答应帮灵梦整理赛钱箱的账目"]` | 信号池 1 条（归属灵梦、`hook_id` 前缀 `memory_`、类型含 `promise`、`is_promise=true`）；`layer=reactive`，`card=rxn_promise`，`pick.track=reactive`，`pick.cid=灵梦`，`director_note` 注入「钩子线索：答应帮灵梦整理赛钱箱的账目。」；记录 `track=reactive`，`Store.today=0`（不占第三层额度），`consumed_hooks[hook_id]={total_mins:7680,hist_len:1}`，`card_triggers.rxn_promise` 记 1 次，当日 `reactive_rows` 为空（`daily_cap=1`） | PASS |
| R1-1b | 第一层用满让位第二层且不挤占其额度。神社 500/hist2，灵梦 `char_until=7860` 冷却中，魔理沙好感 -1，原记忆钩子已消费 | 信号池仅剩 `affection_char_marisa_th06`（不等于已消费钩子），无匹配卡不出卡；`sig_reimu_a` 当日未用；`pace_block_cfg(5,0,"medium")=""`；`plan_turn` → `layer=signature`，`picked=sig_marisa_b`（灵梦角色冷却，抽中魔理沙专属卡） | PASS |
| R1-2 | 第二层同卡同日不重复。神社 480 首抽后 600/hist2，双人在场 | 首抽 `sig_marisa_b`，另一张 `sig_reimu_a`；记录后 `card_until[first]=8400`；600/hist2 时 `signature_rows` 仅 `["sig_reimu_a"]`；首张当日已用、另一张未用 | PASS |
| R1-3 | 原地待着不刷新第二次专属卡。神社触发首张后原地 590/hist2 与 700/hist3，idle=1 | 两时刻均 `locked=true`；`plan_turn` 均 `layer=ambient`（不触发第二层） | PASS |
| R1-4a | 离开满 3 回合再回可触发当地另一张专属卡。神社首抽 → 人间之里 2 条记录返回（仍锁）→ 再去 1 条满 3 回合后 600 返回 | 首抽 `sig_marisa_b`、`other=sig_reimu_a`；2 条 away 返回时 `locked=true` 且 `plan=ambient`；3 条 away 后 `locked=false`，600 返回 `layer=signature`、`card=sig_reimu_a`；当日 signature 记录 2 条、两张卡当日均已用 | PASS |
| R1-4b | `idle_ticks` 移动轨迹 3 回合后解除驻留锁。神社首抽后 `tick_idle` 在 human_village 写入 2 条与 3 条，再以 idle=4 于 600 返回 | 2 条 away 记录后仍锁（`plan=ambient`）；第 3 条后解锁（`idle_ticks` 共 4 条），600/hist6 以 `idle=4` 返回 `layer=signature`、`card=sig_reimu_a` | PASS |
| R1-5 | 无第一/二层命中时第三层保持 v1.3 基准。神社 480 仅灵梦，纯日常卡池；混合池关闭 `signature_enabled`；另测 `build_pool` 分流 | 纯日常池 `plan_turn` → `layer=ambient`，`build_pool` rows=`["amb_visit"]`；混合池 `skipped={signature_track:2, hook_types_only:1}`；关闭开关后 `layer=ambient` | PASS |

### R2 穿透、同地缓冲、换图清缓冲与自定义节奏（7 场景，161 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| R2-1a | 同地第 1 回合拦连发且长冷却卡不可入池。神社 480 记录 `amb_long`（冷却 1440 → `card_until=9120`），490/hist2，idle=0 | `layer=blocked`，`reason=track_b_buffer`；`build_pool` rows 空、`skipped.card_cooldown=1`；`pace_block_cfg(0,1,"medium")="cooldown"`；`card_until=9120` | PASS |
| R2-1b | 同地第 2 回合起第二层穿透第三层长冷却。神社 500/hist3，idle=1，`amb_long` 仍冷却至 9120 | `plan_turn` → `layer=signature`、`card=sig_a`；`amb_long` 被 `_blocked` 判 `card_cooldown`；`pace_block_cfg(1,1,"medium")="cooldown"`；`s.total(7880) < 9120` | PASS |
| R2-2 | 换新地点首回合清零第二层缓冲而不清第三层冷却。换到人间之里 510/hist4，idle=0，灵梦+莲子在 people，`amb_long` 仍在冷却 | `plan_turn` → `layer=signature`、`card=sig_v`；`card_until["amb_long"]` 仍为 9120；`amb_long` 仍报 `card_cooldown`；`build_pool` 空且 `skipped.card_cooldown=2` | PASS |
| R2-3 | 统一节奏配置默认值收口单一真源。核对 `Store.OPTION_DEFAULTS` 与 `Rules._reactive_cfg`/`_track_b_cfg` 缺键回退、三档 `PACE` | `reactive={daily_cap:1}`；`track_b={min_global_idle:2, revisit_away_turns:3, gate_chance:0.80, rarity_weights:{common:25.0, uncommon:40.0, rare:60.0, landmark:85.0}, cadence_cooldown_mins:{short:720, medium:1440, long:2880, once:0}}`；`signature_enabled=true`、`custom_daily_cap=0`、`custom_idle_turns=0`；`PACE` 三档 `low:[8,1] medium:[5,2] high:[3,3]` | PASS |
| R2-4 | 自定义节奏配置校验、读取与门控确定性。`coerce_option` 边界、`read_options` 配置文件集成、60 个不同 seed 分别以 gate 1.0/0.0/0.8 调 `plan_turn` | 边界：`custom_daily_cap` `-1→-1, 3.0→3, 5→5, -2→0, 1001→0`；`custom_idle_turns` `12→12, -1→0, 1001→0`；`signature_enabled` `false→false, "yes"→true`；`reactive.daily_cap` `2→2, -1→1, 1.0→1`；`track_b` 部分覆写与非法值回退均正确；配置文件读取生效且未写项取默认；gate `1.0=60/60`、`0.0=0/60`、`0.8=45/60` | PASS |
| R2-5 | `custom_daily_cap`（-1/2/5）与 `custom_idle_turns` 生效。写入 2 ambient + 1 reactive + 1 signature 记录；`tick_idle` 连续写入 | `Store.today=2`（只计 ambient）；cap2：`pace_block_cfg(8,2,"low")=daily_limit`、`(8,1)=""`；cap5：`pace_limits("high")={idle:3, cap:5}`、`(3,4)=""`、`(3,5)=daily_limit`、`idle_left(2)=1`；cap-1：`pace_limits("medium").cap=-1`、`(5,999)=""`、`(4,0)=cooldown`；idle12：`pace_limits("medium").idle=12`、`idle_left(11)=1`、`(11,0)=cooldown`、`(12,0)=""`；`tick_idle` 13 次全成功、`idle_ticks` 封顶 12 条；默认模板 9 次后封顶 8 条 | PASS |
| R2-6 | `pace_block` 原签名与既有行为不变。读取 `director_engine.gd` 签名行；三频 × 8 个 idle × 5 个 today 共 120 组比对 `pace_block` 与 `pace_block_cfg(...,{})` | 签名 `static func pace_block(idle_turns: int, today: int, frequency: String) -> String:` 保留；120 组 `mismatches=0`；`pace_block(4,0,"medium")="cooldown"`、`(5,0)=""`、`(5,2)="daily_limit"` | PASS |

### R3 永久限次 + `consumed_hooks` + SL 回退 + `void_pending`（8 场景，247 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| R3-1a | `max_triggers=1` 专属卡永久不二次触发。第 5 天 480 触发 `sig_once` 后，第 20 天 600/hist2 再访 | `card_triggers.sig_once[0]={total_mins:7680,hist_len:1}`；第 20 天 `_blocked=max_triggers`，非当日限次（`_signature_daily_used(...,20)=false`），`signature_rows` 空，`plan_turn → ambient` | PASS |
| R3-1b | `max_triggers=1` 日常卡同日不再入池。第 5 天 480 已触发 `amb_once`，700/hist2 再抽 | `_blocked=max_triggers`；`build_pool` rows 空且 `skipped.max_triggers=1` | PASS |
| R3-2a | 已消费记忆钩子永不二次触发（含跨天）。第 5 天触发后，第 6 天 480/hist2 再次携带同一 `memory_hooks` | 触发 `hook_id=memory_bbbcac4013183dd73f137b16`，`consumed_hooks={total_mins:7680,hist_len:1}`；第 6 天信号池 0 条、`reactive_rows` 空、`plan_turn → ambient` | PASS |
| R3-2b | 外部信箱已消费 `hook_id` 永不二次触发，其余钩子正常。`ext_r3`（`untracked_promise`）触发消费后，信箱更新为 `ext_r3`+`ext_keep2`，次日 700/hist2 再查 | 首日 `layer=reactive`、`hook_id=ext_r3`，note 注入「钩子线索：记得去神社还伞。」，`consumed_hooks.ext_r3={total_mins:7680,hist_len:1}`；次日信号池仅 `ext_keep2`，`reactive_rows` 仅 `ext_keep2` | PASS |
| R3-3a | SL `trim` 回退同步恢复 `consumed_hooks` 与当日次数。hist=12 触发后 `trim(7680,10)` | 回退前已触发且当日 cap 已满；`trim` 后 `records=0`、`card_triggers` 无 `rxn_promise`、`consumed_hooks` 空；信号池恢复 1 条、`reactive_rows` 1 条、`plan_turn → reactive` 同钩子可再次触发 | PASS |
| R3-3b | SL 两段回退依次恢复各账本与驻留锁。hist=10 触发 `sig_once` → hist=11 触发 reactive → `trim(7700,10)` → `trim(7679,10)` | 第一段：`trim(7700,10)` 后 `records=1`（signature）、`card_triggers.sig_once=1`、第二段 `card_triggers.rxn_promise` 与 `consumed_hooks` 已回退、当日同卡次数保留=true、驻留锁保留=true、钩子可再次匹配；第二段：`trim(7679,10)` 后 `records=0`、`card_triggers` 空、当日次数=false、驻留锁=false、`plan_turn(sA,...,5) → signature sig_once` | PASS |
| R3-4a | `void_pending` 撤回未出场访客同步恢复永久限次与驻留锁。神社 480 触发 `sig_once`（新记录 `pending=true`）后立即 `void_pending(灵梦)` | 返回 `true`；`records` 空、`visitors` 无灵梦、`card_triggers` 无 `sig_once`、当日已用=false、驻留锁=false；重新 `plan_turn → signature sig_once` | PASS |
| R3-4b | `presented` 后不可 `void_pending`；未出场 reactive 可完整回退。hist=11 同输入分别经 `presented` 与未 `presented` | `presented` 后 `void_pending=false`，`consumed_hooks`/`card_triggers` 保留、记录仍在；未 `presented` 时 `void_pending=true` 后 `records`/`consumed_hooks`/`card_triggers` 全空、信号池恢复 1 条、`reactive_rows` 1 条、可重新触发同钩子 | PASS |

### R4 双档同框、门控扩展与变体防绕过（10 场景，315 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| R4-1a | `optional_co_present` 配角缺席不拦截并切单人表现。神社 480，灵梦+魔理沙在 people，`portraits={}` `companions=[]` | `signature_rows` 1 条，`solo=true`、`co_present=false`、`co_present_ids=[]`；`plan_turn → signature`；`_apply_co_present` 注入完整句「同框：雾雨魔理沙此刻不在场也未同行，只写博丽灵梦一人的单人表现，不提缺席角色。」；含`单人表现`/两角色名、不含`双人互动`；原 `pick.card.director_note` 不含「同框：」（不原地修改） | PASS |
| R4-1b | `optional_co_present` 配角在场/同行切双人表现。`companions=["char_marisa_th06"]` 与 `portraits={char_marisa_th06:true}` 两组 | 两组均 `co_present=true`、`solo=false`、`co_present_ids=["char_marisa_th06"]`；注入完整句「同框：雾雨魔理沙此刻在场或同行，可依卡面展开双人互动。」；含`双人互动`、不含`单人表现` | PASS |
| R4-2a | `required_co_present` 配角缺席 100% 拦截。神社 480，`required_co_present=[魔理沙]`，`portraits={}` `companions=[]` | `_blocked=co_present_missing`；`signature_rows` 空；`plan_turn → ambient` | PASS |
| R4-2b | 缺 `portraits`/`companions` 数据时 `required` 卡按 `pending` 拦截。三变体：删除 `portraits` / 删除 `companions` / `portraits=[]` | 3/3 均 `_blocked=co_present_pending`，rows 空，`plan_turn → ambient` | PASS |
| R4-2c | `required_co_present` 配角在场/同行放行。神社 480，`companions=[魔理沙]` `portraits={魔理沙:true}` | `_blocked=""`；rows 1 条；`plan_turn → signature`、`card=sig_req` | PASS |
| R4-3a | `min_affection` 精确门控。同一 `sig_min`（`min_affection=30`），`affection=29` 与 `30` | 29：`_blocked=min_affection`、rows 空；30：`_blocked=""`、rows=`["sig_min"]` | PASS |
| R4-3b | `max_affection` 精确门控与负好感卡只许 `long` 档。`sig_grump`（`max_affection=-1`, `cadence_tier=long`）对 `affection=0/-1`；`sig_grump_short`（`cadence_tier=short`）加载 | `affection=0`：`_blocked=max_affection`；`affection=-1`：`_blocked=""`、rows=`["sig_grump"]`；短档负好感卡加载期拒收 1 张 | PASS |
| R4-3c | `has_promise` 精确门控。同一 `has_promise:true/false` 卡分别对无钩子、`memory_hooks`、外部 `untracked_promise` | 无钩子：`true` 卡 `_blocked=has_promise`、`reactive_rows` 空、`plan → ambient`、`build_pool skipped.has_promise=1`；记忆钩子：信号池 1 条、`_blocked=""`、`reactive_rows` 1 条、`plan → reactive`；外部钩子（summary「记得归还借来的伞。」）：`reactive_rows` 1 条、`plan → reactive` 且 `hook_id=ext_p`；`has_promise=false` 卡无钩子放行、有钩子被 `has_promise` 拦截 | PASS |
| R4-4 | `variants` 越权卡加载期 100% 拒收。2 张合法变体卡 + 8 张越权变体卡（`base_weight` / `max_triggers` / `required_co_present` / `when` 越界 / `director_note` 超 260 / 空覆盖 / `track` / bool 错型） | `kept=2`（`sig_variant`、`amb_variant`），`rejected=8/8` 且原因全为 `invalid_card`；合法变体解析保留 `title="清晨变体"`、`soft_move=false` | PASS |
| R4-5 | 运行时零引用 `ForcePortraits`。扫描 7 个运行时脚本（引擎/存储/内容/世界/备注/UI/自动加载）全文 | 7 个文件均可读且非空；`force_portraits_hits=0` | PASS |

### R5 损坏字段与坏信箱 `pending` 熔断（5 场景，417 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| R5-1a | 篡改 `card_triggers` 六种坏形状全部 `pending` 熔断。形状：非字典 / 数组 / 非法键 / 非数值时间戳 / 负数 / 小数；另测老存档缺字段 | 6/6 形状：`_rebuild` 置 `card_triggers_corrupt=true` 并清空为 `{}`，限次卡 `_blocked=card_triggers_pending`，`signature_rows` 空、`plan → ambient`，无 `max_triggers` 的普通卡不受影响；老存档 `{"records":[],"visitors":{}}` 补空两表且不标损坏，限次卡按 0 次放行 | PASS |
| R5-1b | 落盘 `card_triggers` 被篡改：读档不崩溃且损坏态粘性拦截。state 文件 `worlds[<32字符key>].card_triggers={"sig_once":"tampered"}`，连续两次 `Store.load_state` | 两次加载均成功；`card_triggers_corrupt=true` 且已落盘（`disk_flag=true`），`card_triggers` 清空；限次卡 `_blocked=card_triggers_pending`、`plan → ambient`；二次读档仍 `corrupt=true`、仍 `pending` | PASS |
| R5-1c | 篡改 `consumed_hooks` 七种坏形状全部熔断信号池。形状：值非字典 / 数组 / 空键 / 非数值 / 负数 / 小数 / 超长键；另测快照侧标记 | 7/7 形状：`consumed_hooks_corrupt=true` 且清空；带有效 `memory_hooks` 的场景信号池 0 条、`reactive_rows` 空、`plan → ambient`；快照侧 `consumed_hooks_corrupt=true` 时信号池 0 条 | PASS |
| R5-2 | 坏同框数据：`required` 按 `pending` 拦截，`optional` 切单人。三变体：删除 `portraits` / 删除 `companions` / `portraits=[]`；同池含 `sig_req`+`sig_opt` | 3/3 变体：`sig_req` `_blocked=co_present_pending`；`signature_rows(ev_co)` 仅 `sig_opt` 且 `solo=true, co_present=false`；仅 `sig_req` 池 `plan → ambient`；混合池 `plan → signature sig_opt` | PASS |
| R5-3 | 坏信箱 / 未来 `hist_len` / 过期 / 未知角色 全部 0 误放行且 0 崩溃。4 种坏文本（坏 JSON、`schema_version:2`、`hooks` 为对象、缺 `hooks`）；混合 10 条信箱（`ext_ok`、`ext_future(hist_len=99)`、`ext_expired`、`ext_unknown`、类型错、缺 `source_day`、超长 id、summary 非串、非字典条目、空白 hook_id）；day=5 hist=5 → 6 | 缺文件返回空；4/4 坏文档解析为空且 `plan → ambient`；混合文档保留结构合法 4 条 `["ext_ok","ext_future","ext_expired","ext_unknown"]`；day5/hist5 仅 `ext_ok` 进信号池并触发 `reactive`（note 含「钩子线索：灵梦听见了集市附近的传言。」）；`consumed_hooks.ext_ok={total_mins:7680,hist_len:5}`；day5/hist6 后信号池 0、`reactive_rows` 空、`plan_turn → ambient` | PASS |

### B1 盲审返工必补黑盒（10 场景，534 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| B1-1a | `variants` 运行期按 `when` 选中并覆盖 `title`/`director_note`/`soft_move`。早间 ctx + 两条变体（条件规模 1/2）+ 午间无匹配 | `plain=清晨标题`、`memo=备忘标题`（多条件取最具体）、`soft_move` 覆盖 true/false、`noon=原卡标题`；运行期渲染不污染原卡字典 | PASS |
| B1-1b | `{hook_summary}` 占位符原位替换与无占位符末尾追加双分支。含占位符 / 无占位符 / 超长含花括号摘要 | `slot=「她敲了敲门。她托你带句话。随后侧过身。」`（无残留占位符与追加句）；`append=「她敲了敲门。\n钩子线索：她托你带句话。」`；摘要剥花括号并截断到 70 字；原行卡未被污染 | PASS |
| B1-2 | 外部信箱与原生 `memory_hooks` 同回合共存、去重与次日接力。day5 重复承诺 + `ext_coexist` 同一追问卡；day6 hist2 再来 | `bus=2 order=[memory,external]`、`first=memory_bbbcac4013183dd73f137b16`、`day6_bus=ext_coexist`、`day6_plan=ext_coexist`；同回合仅消费一条，`daily_cap=1` 下不再出第二张 | PASS |
| B1-3 | `load_event_packs()` 真实目录端到端加载、同名覆盖、Track B 拒收与缺目录回退。隔离目录 a/b 两个真实 JSON 包 + 不存在目录 | `cards=4`、`main_title=覆盖后标题`、`rejected=["pack_bad_ids","pack_bad_weight"]`（裸 `base_weight` 与双人专属各拒收一张，归属 b 包、原因 `invalid_card`）、`no_dir_cards=2` | PASS |
| B1-4a | `custom_daily_cap`（-1/0/3）在 `plan_turn` 多回合推进中的真实门控。6 回合纯日常池，idle 门槛固定满足 | `results=["-1:6/","0:2/daily_limit","3:3/daily_limit"]`；当日 ambient 计数与成功次数一致，达上限后报 `daily_limit` | PASS |
| B1-4b | `custom_idle_turns`（3/默认 5）多回合空闲门槛。两轮 6 回合 `plan_turn`，`custom_daily_cap=-1` 隔离每日上限 | `results=["3:blocked=3,ok=3","0:blocked=5,ok=1"]`；拦截原因均为 `cooldown` | PASS |
| B1-5a | `tick_idle` 满额后滚动保留离地轨迹并解除驻留锁。神社触发后原地 tick 9 次，再切人间之里 tick 2/3 次 | `ticks=8 home=8`、`away_after2=locked`、`away_after3=3`、`unlocked=true`；满额改为滚动替换最旧条，离地满 3 回合可解锁 | PASS |
| B1-5b | offstage 反应卡按信号池类型匹配而非钩子归属人。记忆承诺（正）/ 负好感无承诺（负）分别对同一场外卡 | `rows=1`、`layer=reactive`、`cid=''`、`neg_rows=0`；无署名场外卡正常命中 `hook_types`/`has_promise` | PASS |
| B1-5c | 无专属候选时跳过 `track_b_buffer` 回落第三层。同地 480 已有记录（无署名日常），490/idle0；专属对象缺席 vs 在场 | `absent_layer=ambient`、`present_layer=blocked`、`present_reason=track_b_buffer`；无候选不误报缓冲，有候选照常拦截 | PASS |
| B1-5d | 损坏账本下非限次卡日常 flush 不覆盖磁盘原坏现场。state 文件 `card_triggers={"sig_once":"tampered"}`，随后写一条日常记录 | `disk_before=tampered`、`disk_after=tampered`、`corrupt_flag=true`、`records=1`；损坏标记照常落盘、坏现场保留 | PASS |

### R6 成品包与隐私扫描（引擎内复验，4 场景，553 checks，0 失败）

| 场景 | 验收点与输入条件 | 实际触发结果与关键断言 | 结论 |
| :--- | :--- | :--- | :--- |
| R6-1 | 未压缩成品 PCK 结构与源码一致性。`dist/gensokyo_director.pck`（full 变体，13 条目） | `bytes=342450`，`sha256=9853082aa1bc362b00b08a921610c938f1ca156960d172011ac936e1eaeb67f6`，`entries=13`；头部 `GDPC` / fmt4 / 4.7.2 / flags=2 / base=112，保留区全 0，条目连续且 md5 匹配、无尾部多余字节；10/10 运行时脚本与工作树一致（`\r\n`→`\n` 归一），2/2 defaults 与公开源一致，`modmeta=GensokyoDirector@1.2.2` 且含 full 变体标签；载荷未压缩 | PASS |
| R6-2 | 源码/配置/测试/验收报表隐私扫描。集合：`mods/**`、`modmeta/**`、`tests/**`、`tools/**`（排除 `__pycache__` 与点目录）、`project.godot`、`research/v1_4_engine_r2_test_receipt.md` | `files_scanned=45`，`privacy_hits=0`（规则与 `tools/pack_pck.py::privacy_patterns()` 等价，含当前账号与只读样本文件名字面量；不回显匹配内容） | PASS |
| R6-3 | 成品 PCK 内容隐私扫描。`dist/gensokyo_director.pck` 全部条目文本 | `entries_scanned=13`，`privacy_hits=0` | PASS |
| R6-4 | 本分支 Git 历史隐私扫描。`git log --format=%B HEAD`（HEAD 可达提交消息）+ `git diff ce9b1c7 HEAD`（相对基线改动） | `git_history_privacy_hits=0`，`diff_checked=true` | PASS |

---

## 3. 打包、隔离冒烟与单测

- **未压缩成品包**：`python tools/pack_pck.py`（full 变体）退出码 0，日志 `pack_pck.log`：
  - `Verified [full]: 13 entries, 342450 bytes, privacy_hits=0, extra_entries=0`
  - `SHA256 [full] 9853082aa1bc362b00b08a921610c938f1ca156960d172011ac936e1eaeb67f6`
  - 结构：PCK v4、Godot 4.7.2、`flags=2`、`file_base=112`；载荷为未压缩原文；13 条目 = 10 个运行时 `.gd` + `modmeta/mod.json`（`GensokyoDirector@1.2.2`）+ 2 个 `defaults/` 公开表（37 角色 / 22 卡）。
- **隔离宿主冒烟**：宿主目录仅含 `project.godot`、`tests/host.gd`、`tests/pck_smoke.gd`（不含 `mods/` 源码）；运行 `pck_smoke.gd -- --variant=full` 退出码 0，日志 `smoke_full.log`：
  - `PCK smoke [full]: pack-only UI mount, bus, GS arrival, PB note, move cleanup, JSON and unload; 29 checks, 0 failures`（含新增 v1.4 三层漏斗 reactive→signature→ambient 冒烟）
- **Python 单测**：`pytest tests/test_sim_turns.py tests/test_pack_pck.py -q` → `6 passed`（`suite_pytest.log`）。

---

## 4. 三处确定性隐私扫描（原始结果，脱敏）

- **规则来源**：`tools/pack_pck.py::privacy_patterns()` —— 8 段确定性字节正则（盘符路径、UNC/转义路径、敏感系统目录、凭据文件名、私钥头、常见密钥前缀、明文密钥赋值、存档槽位文件名）＋当前账号名与 `research/_local_save_samples` 只读样本文件名字面量；匹配到的内容一律不回显，仅输出计数与相对范围。
- **边界说明**：第 ③ 处按“本分支新增历史”定义：`git log --format=%B HEAD` 可读提交消息 + `git diff ce9b1c7 HEAD` 差异正文（即本分支相对基线引入的全部改动）；基线之前既有旧提交中的 `AGENTS.md` v12.1 正文措辞示例沿用既有文档口径，不计入本分支新增扫描，公开推送前按既有 caveat 清理。

扫描①源码与配置（含新增测试、验收报表与 `LOG.md`）：

```text
[scan-1 source] files_scanned=46 patterns=2 privacy_hits=0
```

扫描②最终成品包 `dist/gensokyo_director.pck` 全条目：

```text
[scan-2 pck] entries_scanned=13 bytes=342450 sha256=9853082aa1bc362b00b08a921610c938f1ca156960d172011ac936e1eaeb67f6 patterns=2 privacy_hits=0
```

扫描③本分支 Git 历史（提交消息 + 相对基线 `ce9b1c7` 的 diff）：

```text
[scan-3 git] commits_scanned=23 messages_privacy_hits=0 diff_privacy_hits=0 diff_checked=true patterns=2 privacy_hits=0
```

三处均为 `privacy_hits = 0`。
