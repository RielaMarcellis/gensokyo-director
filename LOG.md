# 交付回执

| 日期 | 里程碑 | 状态 |
| :--- | :--- | :--- |
| 2026-12-20 | v1.5.0 正式验收、Wave 4 392 卡加载与三变体打包发版收口（L3，个人/公开/分离三包逐包无头实测全绿） | 已验收收口（v1.5.0，本人批准 2026-12-20） |
| 2026-12-19 | v1.5 Wave 3 第二轮盲审收口（L3，P0 `all_pre_existing` 清盘根治 + 4×P2 边界清零，commit `c6aa7fd`） | 已并入 v1.5.0 收口（本人批准 2026-12-20） |
| 2026-12-18 | v1.5 Wave 1A：真黑名单动态世界目录 + 非漫游池安全来访（L3，W-2~W-6 与全量回归） | 待本人核验 |
| 2026-12-18 | v1.5 Stage 1 终局只读探针：临时出行接口与当前子房间格式（隔离无头，两探项） | 待本人核验；隔离门禁因外部同步未通过（见报告） |
| 2026-12-18 | v1.4 实机验收通关与正式收口（L3，28 条目完整包 + PT-106 实机核验通过） | 已验收收口（v1.4，本人批准 2026-12-18） |
| 2026-12-17 | v1.4-engine-r3 可观测性补强（PT-106）与 `v1.4-r3-fix1` 合并全量验收（L2） | 已并入 v1.4 收口（本人批准 2026-12-18） |
| 2026-12-16 | v1.4-engine-r3 底层根治（事件/状态解耦、全局时间坐标、CK3 单池空签槽）与 Option B 去硬编码（L3） | 已并入 v1.4 收口（本人批准 2026-12-18） |
| 2026-12-16 | v1.4-engine-r2 Stage 3 盲审返工：4 项源码修复 + 4 项黑盒补齐与全量复跑（L3） | 已并入 v1.4 收口（本人批准 2026-12-18） |
| 2026-12-16 | v1.4-engine-r2 三层优先级漏斗、统一节奏真源、永久账本与 R1–R6 全量离线验收（L3） | 已并入 v1.4 收口（本人批准 2026-12-18） |
| 2026-12-14 | v1.3-unified-r4 Step 2–4：闭塞节点倍率/分桶封顶、原著白名单、`exempt_nodes` 与全量离线验收（L3） | 待本人核验 |
| 2026-12-14 | v1.3-unified-r3 盲审返工：immersion 总开关、pending 档位、歇息误判、cluster 覆盖与留证补齐（L3） | 待本人核验 |
| 2026-12-14 | v1.3-unified-r3 Step 2–4 核心重构、全量离线验证与统计底线（L3） | 待本人核验 |
| 2026-12-13 | v1.2.2 单 `.pck` 一键满血版 / 纯净轻量版双版本构建、首次启动自释放与边界修复（L2） | 本地验收通过；待推送确认 |
| 2026-12-13 | v1.2.1 跨地点 hist_len 误裁热修、modmeta/mod.json 框架清单与正式发布收口（L3） | 已批准发布（2026-12-13） |
| 2026-12-12 | v1.2 UX 体验修补合入、Godot 回归与重打包（12 套 69,559 + 隔离冒烟 22 全绿，PCK SHA256 `5fff6774a1b6f347bd8b8df384f13eb585caccd80063398e2af4e34139362fdd`） | 已批准发布（2026-12-13） |
| 2026-12-12 | v1.2 Phase 3 本地合入、真实存档拟合与实机回归 | 已并入 v1.2.0 收口 |
| 2026-12-12 | v1.1 联合盲审一次性修复与最终收口 | 待本人核验 |
| 2026-12-12 | v1.1 模块 ② 合入与全量验收收口 | 本地验收通过；待本人核验 |
| 2026-12-12 | v1.1 B 批 · ④备注、①底盘与无头回归 | 待本人核验；GS 优先级 1 项未过 |
| 2026-12-11 | v1.1 批次 A · 云端同步、③卡包、⑤世界快照 | 已验收 |
| 2026-12-10 | v1.0 内容补全与 v1.1 前置探针 | 待本人核验 |
| 2026-12-10 | Phase 3 · 盲审 5 项修复与成品 PCK | 已验收收口（v1.0，`68b5148`） |
| 2026-12-10 | Phase 3 · 前端接线、全量真测与成品 PCK | 待本人核验 |
| 2026-12-10 | Phase 3 · 后端接口与紧急清场 | 待本人核验 |
| 2026-12-10 | 第 1 轮实机回归 · 到场与读档边界 | 待本人核验 |
| 2026-12-09 | Phase 1 · 最小安全底盘 | 已过离线真测（检查点 `662bd8d`） |
| 2026-12-10 | Phase 2 · 单池引擎、双 JSON、千回合模拟与测试 PCK | 待本人核验 |

## 2026-12-20 | v1.5.0 正式验收、Wave 4 392 卡与三变体发版收口（L3）

**本人批准：已批准（2026-12-20，游戏实装个人完整版，三变体成品直传云盘，本地已提交未 push）。**

- **Wave 4 内容与实机验收**：
  - 合入 21 个卡包共 392 张事件卡（含 73 张 `arrival_chars` 多人来访卡与 70 张 `pack_14_reactive_hooks.json` 清洗反应卡）；Godot 4.7.2 无头 `Content.load_event_packs()` 实测 **392/392 加载成功、0 拒载、0 重复 ID、0 Parse/Script Error**，确定性隐私扫描 **`privacy_hits = 0`**。
  - `tools/gensokyo_director_card_tester.py`（v1.2-ux 旧工具）经用户批准本轮跳过，以 Godot 4.7.2 真机无头加载与逐包隔离 `pck_smoke` 为准。
- **Stage 4 三变体打包升级与只读盲审闭环**：
  - 升级 `tools/pack_pck.py`、`tests/test_pack_pck.py`、`tests/pck_smoke.gd`：支持 `--variant personal|public|lite|all` 同步产齐三变体，强制校验「输出文件名 `_vX.Y.Z.pck` == `modmeta/mod.json` == `DIRECTOR_VERSION`」三方对齐（`1.5.0`）。
  - 本机 `acp-bridge` 只读盲审检出 1×P1（`public` 变体漏裁 3 张运行时 JSON 中的非原版角色）与 1×P2（`pck_smoke.gd` 默认路径指向旧无版本 `.pck`），已一次性先红后绿修复：`public` 内存裁剪 `taste_fallback_db.json`（67→37）、`room_owners.json`（17→13）、`node_overrides.json`，`verify()` / `pytest` / `pck_smoke.gd` 三重零泄露强断言守死。
- **三变体成品与逐包 Godot 4.7.2 隔离无头实测（`pytest` 11 passed、`privacy_hits = 0`）**：
  - 自用完整版 `dist/gensokyo_director_personal_v1.5.0.pck`：`807,941 B`｜42 条目｜21 包 392 卡｜SHA256 `65d929bc837f930ba16c0a9ca12f3671cc2a1606130e25323cee40ba106f10a2`｜`13/13 .gd`、`pck_smoke` 46/46、0 Error
  - 公开隔离版 `dist/gensokyo_director_public_v1.5.0.pck`：`589,305 B`｜40 条目｜19 包 209 卡｜SHA256 `951bdd67323ccb2524a61ec95a73201be0ab7da1a84c7b12411770f531dae6b4`｜`13/13 .gd`、`pck_smoke` 51/51、`PUBLIC leaks=0`、0 Error
  - 分离版 `dist/gensokyo_director_lite_v1.5.0.pck`：`431,067 B`｜19 条目｜0 内置包｜SHA256 `9df63e014011e8a37c3dba39b360ad0c7fec4becef1668bda1f1ebe9a3cc7494`｜`13/13 .gd`、`pck_smoke` 40/40、0 Error
- **部署与归档**：
  - 游戏本体已替换为 `gensokyo_director_personal_v1.5.0.pck`（旧包与外置卡包已备份至 `_mod_backups/`）；全部 3 个未压缩 `.pck` 已直传云盘 `_云端交接箱/MOD_已修复成品/` 且 SHA-256 逐字节一致。

## 2026-12-19 | v1.5 Wave 3 第二轮盲审收口（L3，commit `c6aa7fd`）

**本人批准：待本人核验（尚未进入 Stage 4 归档与 Wave 4 内容收尾）。**

- **status: READY_FOR_VERIFICATION（唯一 P0 + 4 条实用 P2 已清零）**。
- **第二轮修复明细（commit `c6aa7fd`，叠于首轮 `2f40f7f` 之上）**：
  1. **[P0] `GensokyoDirector.gd`**：`all_pre_existing` 分支同步执行 `pick = pick.duplicate(); pick["cid"] = ""`，杜绝 `_store.record()` 写入 `presence=""` / `presence_sources={}` 导致下次 `load_state()` 触发 `_valid_slot()` 失败清盘；补 `record()→flush()→load_state()` 完整往返断言。
  2. **[P2] `GensokyoDirector.gd`**：多人卡 `max_attempts = maxi(max_retries + 1, 2)`，保证 `max_arrival_retries == 0` 时多人 Saga 失败仍可执行 1 次单人卡兜底。
  3. **[P2] `world.gd` & `indoor_spots_v1_1.gd`**：`"-词"` 移除默认私密词同步扣除 `_scene_type()` 与 `Spots.classify_indoor_state()`，与 `is_private_sub_spot()` 三处口径一致。
  4. **[P2] `GensokyoDirector.gd`**：收紧 `_direct_address_match()`（排除「灵梦和你谁更强」「我刚和灵梦，她说明天来」等第三人称误判）；`third_person` 使用显式 `Array[String]`。
  5. **[P2] `public_locker.gd`**：`notify_listeners()` 按 `pruned_entries[pk]` 比对未变才删除，防止误删回调重入同名重注册的新存活监听；`unregister_listener()` 损坏自愈保留 `prev_rev`。
- **离线验证实绩（最终字节）**：
  - `tests/v1_5_engine_flow.gd`：**11 groups, 111 checks, 0 failures, 5 scenes pass**（零报错，含 P0 往返与两句第三人称回归）
  - `tests/v1_5_world_and_arrival.gd`：**6 groups, 71 checks, 0 failures**
  - `tests/v1_5_signals.gd`：**1 group, 38 checks, 0 failures, 8 scenes pass**
  - `tests/v1_5_integration.gd`：**3 groups, 69 checks, 0 failures, 3 scenes pass**（含回调重入同名重注册回归）
  - `tests/v1_2_phase3.gd`：**7 groups, 63 checks, 0 failures**
  - `pytest tests/test_pack_pck.py`：**3 passed**
  - `tests/v1_5_sim_300d.gd`：**11 checks, 0 failures**（蹲点 low 日均 2.53 / 跑图 medium 3.25 / 高频 SL high 2.08 / custom_daily_cap=2 严格触顶 30 天）
- **最新成品包与隔离冒烟（`privacy_hits=0`）**：
  - Full `dist/gensokyo_director.pck`：21 条目、`467,461 B`、SHA256 `5e5615c837f1cb6d1f82348b46a674e97b8ecb372cb83248b2bbee1048ce9723`、`pck_smoke` **37/0**
  - Lite `dist/gensokyo_director_lite.pck`：19 条目、`431,081 B`、SHA256 `974e935c070e560266fd7106269356845bd8485ac976a77ec547af53f0dea009`、`pck_smoke` **36/0**

## 2026-12-19 | v1.5 Wave 3 盲审 NO-GO 全量根治与交付收口候选（L3）

**本人批准：待本人核验（尚未进入 Stage 4 归档与 Wave 4 内容收尾）。**

- **status: READY_FOR_REVIEW（11×P1 + 全部 P2 已清零，待复审或实机核验）**。
- **修复范围与关键变更**：
  1. **引擎流与状态机（`SPEC_v1_5_ENGINE_FLOW.md`）**：
     - 多人 Saga 次成员记录打 `"group_member": true`；`Store.today()` / `Store.day_total()` 与 `Rules.rebuild_rhythm()` 跳过次成员记录，根治双倍计费 `custom_daily_cap` 与 2 倍张力。
     - 挽留宽限期新增 `grace_left` 硬锁定 `due = false`，稳续满 `MAX_GRACE_TURNS = 2` 回合，彻底消除首宽限回合 66.7% 提前再告辞。
     - 收紧 `_direct_address_match()`，移除 `trimmed.substr(0, idx)` 含第二人称即命中的误判，修复「你认识灵梦吗？」误给第三者续期。
     - `layer == "ambient"` 被 `pace_block_cfg` 或 `empty_pool` 跳过时调用 `_restore_track_b_miss()` 回滚 `track_b_miss`。
     - 多人 Saga 全部目标已在 `pre_existing` 时返回 `all_pre_existing: true`，`_try_event()` 正常提交记账不误判 `arrival_unconfirmed`。
     - 多人 Saga 失败后重抽单人卡锁死最多 1 次（`saga_fallback_used` 命中即 `break`）。
  2. **世界目录、数据与打包（`SPEC_v1_5_WORLD_AND_DATA.md`）**：
     - `World.social()` 严格区分角色卡缺失 `bind_node` 键与 MOD 显式 `"bind_node": ""` 硬锁，避免 Stage P1 误锁。
     - `Spots.classify_indoor_state()` 同步接收 `private_sub_spot_keywords_extra`；`World.private_sub_spot_keywords()` 支持 `"-词"` 移除默认词；`World.build_catalog()` 对局部覆写节点用 `CATALOG_DEFAULT_OPEN` 补齐缺键。
     - `tools/pack_pck.py` 补全 4 份新迁 `defaults/*.json` 语义结构校验，`mod.json` 版本号改为 semver 校验（移除 `"1.2.2"` 硬编码）。
  3. **集成层、信号与公共寄存柜（`SPEC_v1_5_INTEGRATION.md`）**：
     - `_expired_hooks()` 原生轨用 `consumed.has(memory_id)` 去重，消除命名空间失配导致的无限复读。
     - `WorldSignals._scan_external()` 写入 `consumed` 时补齐 `total_mins` / `hist_len` 对齐 `Store._stamp_ok()`；`_scan_native()` 增加 `seen_ids` 自去重。
     - `PublicLocker.register_listener()` / `unregister_listener()` 在 meta 损坏时自愈重建；`notify_listeners()` 回调结束后重读最新 locker 仅删失效键防止重入覆盖；`_publish_locker()` 增加内容签名去重（避免 `_monitor()` 每 0.45s 无条件广播）；`_notify_missing_framework()` 停用时清理寄存柜。
     - `WritebackGate` 补全 `spawn_rumor` / `set_temp_mood` 空参拒绝（`empty_arg`）；`attempt()` 传参数量/类型错误改为 `refused / invalid_args`，不再触发永久 `DISABLED`。
- **偏差说明（已获用户明确批准）**：
  - `mods/gensokyo_director/director_ui.gd` 于提交 `1e51b5f` 经用户明确授权精修（根治 0 宽折行造成的底部大片空白、无上限模式显示 `N 次` 而非 `N / 0`）；本轮顺带将 `daily_cap` 缺省值改为 `0` 并在 `_get_framework_bridge()` 调用 `get_tree()` 前增加 `is_inside_tree()` 守卫。
- **离线验证实绩**：
  - `tests/v1_5_engine_flow.gd`：**11 groups, 108 checks, 0 failures, 5 scenes pass**（零报错）
  - `tests/v1_5_world_and_arrival.gd`：**6 groups, 70 checks, 0 failures**
  - `tests/v1_5_signals.gd`：**1 group, 38 checks, 0 failures, 8 scenes pass**
  - `tests/v1_5_integration.gd`：**3 groups, 68 checks, 0 failures, 3 scenes pass**
  - `tests/v1_2_phase3.gd`：**7 groups, 63 checks, 0 failures**
  - `pytest tests/test_pack_pck.py`：**3 passed**
  - `tests/v1_5_sim_300d.gd`：**11 checks, 0 failures**（蹲点 low 日均 2.53 / 跑图 medium 3.25 / 高频 SL high 2.08 / custom_daily_cap=2 严格触顶 30 天）
- **最新成品包与隔离冒烟（含 v1.5 静态 JSON 与新模块加载检查）**：
  - Full `dist/gensokyo_director.pck`：21 条目、`465,886 B`、SHA256 `b250e0666afa3837527cd05d017d9c685cbc733634c9092b860f622925d5f57b`、`privacy_hits=0`、`pck_smoke` **37/0**
  - Lite `dist/gensokyo_director_lite.pck`：19 条目、`429,506 B`、SHA256 `ca9bbdeab0f742695fcfbc81fbcafdc462bb04325242e747f70e0dd9e09b6e45`、`privacy_hits=0`、`pck_smoke` **36/0**
- **后续排期（未执行）**：
  - 获本人核验批准后进入 Stage 4（改状态为 `本人批准`、更新 `README.md`、裸 `.pck` 直传云端成品区、归档旧草案）与 Wave 4（`PT-103` 70 张旧反应卡清洗）。

## 2026-12-18 | v1.5 Wave 1A：真黑名单动态世界目录与非漫游池安全来访（L3）

**本人批准：待本人核验。**

- **status: DONE（本地自验与过程盲审返工通过，待本人核验）**。
- **过程质检**：本机 `ai review --full --staged` 复核检出 5 项真实缺陷（1×P1、3×P2、1×P3）并已完成一次性返工闭环；复审 `hardcode` 仅留 1 条非阻塞 P3（`CATALOG_DEFAULT_OPEN` 重复定义）留待 Wave 2A 收口；Godot 4.7.2 无头全量回归 + `pack_pck.py` 权威隐私扫描全过。
- **改动文件（`git diff --name-only`）**：`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/director_content.gd`、`mods/gensokyo_director/director_engine.gd`、`mods/gensokyo_director/store.gd`、`mods/gensokyo_director/world.gd`。**新建**：`tests/v1_5_world_and_arrival.gd`。未触碰并行线 B（`world_signals.gd`/`public_locker.gd`/`writeback_gate.gd`）、UI 与 `pack_pck.py`。
- **W-2 ~ W-6 黑盒验收**：`v1_5_world_and_arrival.gd` **6 组 / 65 校验 / 0 失败**全绿（W-2 未知新地图默认 open 入池；W-3 端到端中文私密词与 `private_sub_spot_keywords_extra`；Stage P3 反应层跨区门控；W-4 硬锁 P1 剔除且不调 add_future_roam_trip；W-5 追加模式到场、未确认精准回滚 `gd_visit` 与畸形 trip 0 写入；W-6 撞车不抢人零消耗；>20 字 `disabled_nodes` 长 ID 拉黑）。
- **既有回归 0 新增失败**：batch_a_content 60/0、batch_a_world 106/0、batch_b_state 208/0、phase1 406/0、phase2 196/0、v1_3_r1_r9 115/0、v1_4_r1_r6 2474（R1–R5/B1/S1–S7/R6-1~3 全 PASS；仅 **R6-4 Git 历史隐私**为预存失败，与基线一致 557，非本波引入）。
- **隐私**：本波文件 `privacy_hits=0`（`pack_pck.privacy_patterns` 权威规则）；重新打包 `dist/gensokyo_director.pck` 18 条目、SHA256 `595cc98b5933c239ee35c949102b979881c635d1d8e9994a6a3bfdd605f599d0`、`privacy_hits=0`。
- **完整原始输出**：`research/_local_refs/wave1a_rework_test_output.txt`。

## 2026-12-18 | v1.5 Stage 1 终局只读探针：临时出行接口与当前子房间格式

**本人批准：待本人核验。**

- 唯一正式报告：`research/v1_5_stage1_trip_and_subspot_probe.md`。
- 核心实锤：`add_future_roam_trip` 与 `apply_story_schedule_change` 均可在真实存档第 6 日 17:00 当场放行 3 名非漫游池样本（`char_remilia_th06` / `char_nitori_th09` / `char_yukari_th07`）；`can_npc_visit_player_here` 仍为 false，不能用它做唯一门禁。同日 `add_future_roam_trip(..., append_mode=true)` 保留原生日程；`apply_story_schedule_change(action="add")` 同样保留；默认/replace 会覆写目标当日日程，`action="cancel"` 会删除整段当日日程。次日行程经 `future_roam_plans["7"][cid]` 生效，第 8 日无 sentinel 残留；对照确认 `char_yukari_th07` 第 8 日原生在神社，不是残留。
- 关键负面事实：`add_future_roam_trip` 对 `trip` 零校验（畸形行会进入计划表）；`conclude_active_trip_on_departure` 只截断到 `now-1` 并留 `concluded=true`，因约 ±60 分钟到达宽限，目标在 `now+59` 内仍可被 `try` 放行；故事行有独立故事层，`conclude` 不终止，须 `action="cancel"`；`GameState` 运行期无 `roam_plan` 属性（仅存档 JSON 键）。
- 子房间：`current_sub_spot` 在本次所有样本中为中文显示名或空串；真实存档为 `神社偏院厢房`；本体私宅在 `house_level=3` 时返回 9 个中文房间名；静海离宫 MOD 写入 `静海离宫内殿`。`get_valid_sub_spots_for_node("junko_palace")` 仍只有 `[主区域]`；英文键经宿主解析器一律 `__NOOP__`；第三方中文名的 `find_owner_node_for_sub_spot`/`resolve_node_id` 会误判（如 `静海离宫内殿`→`eientei`），不可作隐私判定依据。
- 任意位置私宅 MOD：`estate_game_state.gd` 在当前隔离宿主解析失败（`move_family_home` 签名不匹配），其运行期子地点注入确认不可加载；源码房间名仍为中文，真实游戏进程未运行（红线）。
- 隔离门禁：真实存档 SHA256 在探针期间由 `8A5C3C71…3567DF` 变为 `8A5C3C71893ED2443D9A5F5A88A8CBFC2B2D022CBD455E76B34C3476AA3567DF`（外部同步替换，非探针写入；大小/mtime 未变；新旧关键状态字段一致）。按任务书红线，报告中该门禁标为**未通过**，不写成通过；所有用例使用开始快照 `8A5C…` 的隔离副本。
- 本轮改动文件：`research/v1_5_stage1_trip_and_subspot_probe.md`、`LOG.md`；探针脚本与输出均在 `research/_local_refs/pt201_probe_20261218/trip_subspot_20261218/`（git 忽略区）。零运行时代码修改。

## 2026-12-18 | v1.4 实机验收通关与正式收口（L3）

**本人批准：已批准收口（2026-12-18，暂不升版本号、不改公开 `README.md`、不打 Tag、不推远端）。**

- **实装成品包**：28 条目完整版 `dist/gensokyo_director.pck`（`603,333` 字节，SHA256 `d304088c8e572b2bff6d2b9083be96677101520a8d58e69c8f4cb9d22d6b5a07`，`privacy_hits=0`），已覆盖安装至游戏 `mods/gensokyo_director.pck`；隔离无头挂载实测确认 `total=284 / signature=191 / reactive=70 / ambient=23 / rejected=0`，`v1_4_r1_r6.gd`（9 组 / 2,473 checks / 55 scenes）及 14 套基础回归全绿。
- **实机验证摘要（2026-12-17 22:25 – 2026-12-18 01:34）**：
  - `godot.log` 零 `GensokyoDirector` 相关报错。
  - 运行状态累计 11 条触发记录（`ambient=6`、`signature=4`、`reactive=1`），三层优先级漏斗与永久账本端到端工作正常。
  - CK3 单池空签槽 `pity_div` 递减曲线（`88.889 -> 65.844 -> 48.773 -> 36.128`）实测命中专属事件 `char_reimu_th06_c001`。
  - `PT-106` 观测补强生效，`track_b_buffer`、分层 `excluded`、`nothing_w`、`miss_streak` 等可观测字段正常输出。
- **错题归档与移交 v1.5**：
  - `PLAYTEST_ISSUES.md` 已归档 `PT-001~004`、`PT-101~102`、`PT-106` 共 7 项已解决条目。
  - 2026-12-18 00:08–00:38 在博丽神社实机实锤 `PT-201`（连续抽中隐岐奈、蕾米、阿吽、荷取、莉莉白、琪露诺、紫均被本体 `try_sync_npc_arrival` 拒收返回 `sm_has=false`，仅灵梦返回 `sm_has=true`，导演侧安全重试兜底），正式升级为 Type B 并连同 `PT-005`、`PT-103~105`、`PT-202` 移交 `v1.5_BACKLOG.md` 统筹治本。
  - `v1.5_BACKLOG.md` 已整合云端交接补充单（2026-12-17）并附上 3+1 份 v1.5 SPEC 拆分地图。
- **本轮改动文件清单**（纯文档收口，零运行时代码修改）：
  - `PLAYTEST_ISSUES.md`
  - `LOG.md`
  - `v1.5_BACKLOG.md`

## 2026-12-17 | v1.4-engine-r3 可观测性补强（PT-106）与 `v1.4-r3-fix1` 合并全量验收（L2）

**本人批准：待本人核验。**

- 关联问题：`PLAYTEST_ISSUES.md` 中 `PT-106`（补强 1.4-r3 `debug.log` 可观测字段），合并验证工作区已有 `v1.4-r3-fix1` 改动（`director_engine.gd` / `store.gd` / `director_content.gd` / `GensokyoDirector.gd`）。
- 改动要点（纯只读观测，零抽签/权重/冷却逻辑改动）：
  1. **`director_engine.gd`**：为 `_layer_row()`、`reactive_rows()`、`signature_rows()` 增加可选参数 `skipped_out` 统计第一/二层拦截原因；`plan_turn()` 透传 `reactive_cap_reached` 与分层 `skipped` 计数。
  2. **`GensokyoDirector.gd` & `store.gd`**：使用 `_last_obs` + `log_turn(outcome, pool, obs)` 传递观测字段（不污染 `trace`，保持 `sim_1000.gd` 冷却/在场空 `trace` 契约）；在每条判定/触发/跳过日志追加 `track=`、`location=`、`hook_id=`、`nothing_w=`、`miss_streak=`、`reactive_cap=`，并为 `reactive`/`signature` 触发保留非空 `excluded={...}`。
  3. **`taste_bridge.gd`**：在 `skipped > 0` 时于初始化日志末尾追加最多 5 条脱敏 `skipped_samples=[...]`。
  4. **`tests/v1_4_r1_r6.gd`**：修正 `S5-4` 日常卡夹具（移除冲突的 `cadence_tier` 字段），并新增 `S6` 覆盖 PT-106 全部观测字段与兼容断言。
- 全量验证（最终源码字节）：
  - Godot 4.7.2 `--headless` 原 v1.3 回归 14 套（含 `--personal` 90 与 `batch_b_state -- --samples` 221）合计 **13,646** 项断言 **0** 失败（其中 `sim_1000.gd` 3×1000 回合 10,515 checks / 0 failures）；`pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - `tests/v1_4_r1_r6.gd`：`8 groups, 2437 checks, 0 failures, scenes 54 pass / 0 fail / 0 pending`。
  - 成品包：`python tools/pack_pck.py` 重打未压缩 `dist/gensokyo_director.pck`（14 条目，**355,760 字节**，SHA256 `9814B784787D66C9633FEB3873A52BC30180DB046218A5A70FD32CAB4C543933`）；隔离宿主 `pck_smoke.gd -- --variant=full` 30/30 通过。
  - 边界与隐私：`director_ui.gd`、`modmeta/mod.json`、`README.md` 零改动；四处确定性隐私扫描（源码/测试/文档/成品包/Git 历史）全部 `privacy_hits=0`。

## 2026-12-16 | v1.4-engine-r3 底层根治（事件/状态解耦、全局时间坐标、CK3 单池空签槽）与 Option B 去硬编码（L3）

**本人批准：待本人核验。**

- 规格基线：`SPEC_v1_4_ENGINE.md`（`v1.4-engine-r3`「底层根治定稿」）；配套内容包格式见 `SPEC_v1_4_CONTENT_PACK.md`。分支 `v1.4-engine-r2`，基线 `commit:ce9b1c7`，本次实施前 HEAD `commit:a5d347f`。
- 核心实现（4 项架构根治 + Option B 去硬编码）：
  1. **事件/状态解耦**：`director_engine.gd::hook_bus()` 的 `reactive` 层仅消费瞬时钩子（原生 `memory_hooks` ＋ 外部信箱），移除 `affection <= -1` 伪钩子。
  2. **统一全局世界时间坐标**：记忆/外部钩子以全局 `total_mins = day×1440 + mins` 记账，跨房 `hist_len` 不再误杀。
  3. **CK3 单池空签槽**：以 `nothing_weight` / `rest_mult` / `pity_div`（`store.gd` SSOT）取代旧 `gate_chance` 两段式硬门禁，空签权重按 `nothing_weight / pow(pity_div, miss_streak)` 衰减。
  4. **SSOT 收口与模板外置**：引擎调参收口 `store.gd`（`PACE` / `TIME_SLOTS` / `HOOK_WINDOW_SIZE`），叙事模板与预算外置 `mods/gensokyo_director/defaults/narrative_templates.json`，`notes.gd` 不再写死 `HEADER` / `AFTER` / `BUDGET`。
- 全量验证（最终源码字节，日志见 `research/_local_refs/v1_4_engine_r3_20261216/`）：
  - Godot 4.7.2 `--headless` 原 v1.3 回归 14 套共 `13,556` 项断言 `0` 失败（含 `--personal` 90、`batch_b_state -- --samples` 221）；另 `pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - 新增 `tests/v1_4_r1_r6.gd`：`8 groups, 2405 checks, 0 failures, scenes 52 pass / 0 fail / 0 pending`（R1–R6 原样 ＋ B1 10 场景 ＋ S1–S4 专项）；逐场景明细见 `research/v1_4_engine_r3_test_receipt.md`。
  - 300 日节奏模拟（S3）：`turns=900`（300 日 × 每日 3 回合采样），`sim_sig=6`（专属命中）、`sim_amb=594`（日常命中）、`max_day_amb=2`（每日日常不超 medium 上限 2），同状态两跑逐回合一致；空签保底（S4）连空 30 次后专属命中 `pity=12`（基线 `2`），回档后 `track_b_miss` 连击清零。
  - 成品包：复用本轮已重打的未压缩 `dist/gensokyo_director.pck`，**349,529 字节**，**14 条目**（`narrative_templates.json` ＋ 10 运行时 `.gd` ＋ `modmeta/mod.json`（`GensokyoDirector@1.2.2`）＋ 2 `defaults/` 公开表），SHA256 `4C836B3235ED26F7EE29B4830FC9D928F499A68536555AB99401620593EC57B7`，载荷未压缩；无源码隔离宿主 `pck_smoke.gd -- --variant=full` 30/30 通过。
  - 四处确定性隐私扫描（`tools/pack_pck.py::privacy_patterns()`，脱敏不回显）：① 源码/配置/模板/测试/报表/`LOG.md` `files_scanned=46 privacy_hits=0`；② 根目录 `README.md` 与 `SPEC*.md` `files_scanned=4 privacy_hits=0`；③ 成品 PCK 14 条目 `privacy_hits=0`；④ 本分支 Git 历史（HEAD 可达提交消息 ＋ 相对基线 `ce9b1c7` diff）`privacy_hits=0`；提交后复跑四处计数随提交增加但均 `privacy_hits=0`（原始结果见 `research/_local_refs/v1_4_engine_r3_20261216/privacy_scan_postcommit.log`）。
- 改动范围（`git diff --name-only a5d347f..HEAD`，单一提交含本 `LOG.md`）：
  ```text
  LOG.md
  mods/autoloads/GensokyoDirector.gd
  mods/gensokyo_director/defaults/narrative_templates.json
  mods/gensokyo_director/director_content.gd
  mods/gensokyo_director/director_engine.gd
  mods/gensokyo_director/notes.gd
  mods/gensokyo_director/store.gd
  mods/gensokyo_director/world.gd
  research/v1_4_engine_r3_test_receipt.md
  tests/pck_smoke.gd
  tests/test_pack_pck.py
  tests/v1_4_r1_r6.gd
  tools/pack_pck.py
  ```
- `director_ui.gd` 零改动证明：`git diff mods/gensokyo_director/director_ui.gd` 输出为空（无任何差异）；且 `git diff --name-only a5d347f..HEAD` 不含该文件。
- 交付边界：未改 `modmeta/mod.json`（版本保持 `1.2.2`）、`README.md`；未调用/依赖 `ForcePortraitsModUI`；未改 `Rules.pace_block` 原签名；未打 Tag、未 push、未改游戏安装目录；`M AGENTS.md`、`D SPEC.md`、`.codeartsdoer/`、`.security/`、`tests/_repro_r2.gd`、`packs/` 及未跟踪文档/`research/` 文件保持不动、未纳入提交。
- 原始日志：`research/_local_refs/v1_4_engine_r3_20261216/`（`v1_4_r1_r6.log`、`smoke_full.log`、`suite_pytest.log`、`privacy_scan.log`、`privacy_scan_postcommit.log`、`pack_pck.log` 等，本地忽略目录，仅留档不入库）。

## 2026-12-16 | v1.4-engine-r2 Stage 3 盲审返工：4 项源码修复 + 4 项黑盒补齐与全量复跑（L3）

**本人批准：待本人核验。**

- 返工依据：Stage 3 盲审 8 项清单（1–4 源码必修 + 5–8 黑盒必补）；基线 `commit:ce9b1c7`，返工前 HEAD `commit:6214538`，分支 `v1.4-engine-r2`。
- 8 项返工落地：
  1. [P0] `store.gd::tick_idle()`：满额不再停写，改为滚动替换最旧一条、保留近期地点滑窗，`_signature_residence_locked()` 可正常统计离地回合并解除驻留锁；`idle_turns` / `opening_ticks` / `idle_ticks` 与 SL `trim()` 行为不变。
  2. [P0] `director_engine.gd::_blocked()`：`cid == ""` 的无署名 offstage 反应卡不再恒被拦截，`hook_types` / `has_promise` 按信号池类型匹配而非钩子归属人。
  3. [P1] `director_engine.gd::_inject_hook()`：`director_note` 含 `{hook_summary}` 时原位替换清理后的摘要，否则保持末尾追加「钩子线索：…。」旧行为。
  4. [P1] 两项边界：`plan_turn()` 无专属候选时先返回 `ambient`、不误报 `track_b_buffer`；`store.gd::flush()` 对 `*_corrupt` 槽位保留磁盘原坏现场、不把内存清空后的空账本写回（损坏标记照常落盘，R5 粘性 `pending` 不变）。
  5. [P0] `tests/v1_4_r1_r6.gd` 新增 B1-1a/1b：`variants` 运行期按 `when` 选中并覆盖 `title` / `director_note` / `soft_move` 且不污染原卡字典；`{hook_summary}` 原位替换与末尾追加双分支。
  6. [P0] B1-2：`external_hooks` 与原生 `memory_hooks` 同回合共存、去重、优先级与 `daily_cap=1` 次日接力。
  7. [P0] B1-3：`Content.load_event_packs()` 真实目录端到端加载、同名原位覆盖、Track B 裸 `base_weight` / 双人 `ids` 拒收与缺目录回退。
  8. [P1] B1-4a/4b/5a–5d：`custom_daily_cap`（-1/0/3）与 `custom_idle_turns`（3/默认）在 `plan_turn()` 多回合推进中的真实门控；第 1–4 项回归（满额换图解锁、offstage 放行、无候选跳缓冲、非限次卡 `flush()` 保留原坏现场）；`tests/pck_smoke.gd` 补 v1.4 三层漏斗 `reactive→signature→ambient` 冒烟。
- 全量验证（最终源码字节，日志见 `research/_local_refs/v1_4_engine_r2_rework_20261216/`）：
  - Godot 4.7.2 `--headless` 原 v1.3 回归 14 套共 `13,646` 项断言（含 `--personal` 90 与 `batch_b_state -- --samples` 221）`0` 失败；另 `pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - 新增 `tests/v1_4_r1_r6.gd`：`7 groups, 554 checks, 0 failures, scenes 51 pass / 0 fail / 0 pending`（R1–R5 原样、新增 B1 10 场景、R6 复验）；逐场景明细见 `research/v1_4_engine_r2_test_receipt.md`。
  - 成品包：`python tools/pack_pck.py` 重建未压缩 full 版 `dist/gensokyo_director.pck`（13 条目），**342,450 字节**，SHA256 `9853082aa1bc362b00b08a921610c938f1ca156960d172011ac936e1eaeb67f6`；无源码隔离宿主 `pck_smoke.gd -- --variant=full` `29 checks / 0 failures`。
  - 三处确定性隐私扫描（`tools/pack_pck.py::privacy_patterns()`，脱敏不回显）：① 源码/配置/测试/报表/`LOG.md` `files_scanned=46 privacy_hits=0`；② 成品 PCK 13 条目 `privacy_hits=0`；③ 本分支 Git 历史（HEAD 可达提交消息 + 相对基线 `ce9b1c7` diff）`privacy_hits=0`；原始结果见 `research/v1_4_engine_r2_test_receipt.md`，提交后复跑同为零命中。
- 改动范围：本次单一提交 6 文件 = `mods/gensokyo_director/store.gd`、`mods/gensokyo_director/director_engine.gd`、`tests/v1_4_r1_r6.gd`、`tests/pck_smoke.gd`、`research/v1_4_engine_r2_test_receipt.md`、`LOG.md`；`git diff --name-only ce9b1c7..HEAD` 累计 8 文件（另含前序提交的 `mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/director_content.gd`）。
- 交付边界：未改 `director_ui.gd`、`modmeta/mod.json`（版本保持 `1.2.2`）与 `README.md`；未调用/依赖 `ForcePortraitsModUI`；未改 `Rules.pace_block` 原签名；未打 Tag、未 push、未改游戏安装目录；`M AGENTS.md`、`D SPEC.md` 及未跟踪文档/`research/` 文件保持不动、未纳入提交。

## 2026-12-16 | v1.4-engine-r2 三层优先级漏斗、统一节奏真源、永久账本与 R1–R6 全量离线验收（L3）

**本人批准：待本人核验。**

- 规格基线：`SPEC_v1_4_ENGINE.md`（`v1.4-engine-r2`，SHA256 `7400CA553989D62D399C16DE620D250AD2AD4A52966698215C9EC6ABF29F7FC2`）；配套内容包格式仅作夹具对照（`SPEC_v1_4_CONTENT_PACK.md`），不修改该文档。
- 核心实现：
  1. `store.gd`：`OPTION_DEFAULTS` 收口 `signature_enabled: true`、`custom_daily_cap: 0`、`custom_idle_turns: 0`、`reactive: {daily_cap: 1}`、`track_b`（`min_global_idle: 2`、`revisit_away_turns: 3`、`gate_chance: 0.80`、`rarity_weights`、`cadence_cooldown_mins`）；`INT_RANGES` 覆盖 `custom_daily_cap [-1,1000]`、`custom_idle_turns [0,1000]`；`coerce_option` / `_coerce_reactive` / `_coerce_track_b` 逐键校验回退；存档槽位新增永不裁剪的 `card_triggers` 与 `consumed_hooks`（`_triggers_valid` / `_consumed_valid` / `_stamp_pair`，坏形状置粘性 `*_corrupt` 标记并清空）；`trim()` 按 `_future` 同步回退两表；`void_pending()` 同步回退 `card_triggers` / `consumed_hooks` / 记录；`record()` 落账 `track` / `location` / `hook_id` / `cooldown_mins` 并写两表；`tick_idle()` 支持 `custom_idle_turns` 上限并写 `opening_ticks` / `idle_ticks`；`external_hooks()` 只读净化 `gensokyo_director_external_hooks.json`（`schema_version == 1`、合法 `hook_id` / `char_id` / 时间戳逐条跳过坏项）。
  2. `director_content.gd`：`when` 白名单扩展 `min_affection` / `max_affection` / `has_promise` / `hook_types`；`EXTRA_FIELDS` 增 `track` / `rarity_tier` / `cadence_tier` / `max_triggers` / `required_co_present` / `optional_co_present`；signature 卡强制 `rarity_tier` + `cadence_tier` 且禁用裸 `base_weight` / `cooldown_mins`，`when.ids.size() == 1`；`max_affection < 0` 只许 `cadence_tier == "long"`；`required_co_present` / `optional_co_present` 校验标识符数组且不与 `when.ids` 重叠；`_valid_variants()` 收窄为表现层白名单（`title` / `director_note` / `soft_move`，`when` 仅 `time_slots` / `has_agenda` / `has_memo` / `indoor`），越权整卡拒收。
  3. `director_engine.gd`：统一三层漏斗 `plan_turn()`（`reactive` → `signature` → `ambient`）；`hook_bus()` 聚合原生未履约 `memory_hooks`、负好感 `affection <= -1` 与外部信箱；`reactive_rows()` 每日 `daily_cap` 限额与钩子匹配（`_hook_matches`）；`signature_rows()` 同卡每日最多 1 次（`_signature_daily_used`）、原地驻留锁（`_signature_residence_locked`）与离开满 `revisit_away_turns` 解除；同地 `min_global_idle` 缓冲（`track_b_buffer`）与换图首回合清零、`gate_chance` 确定性判定；`_blocked()` 增 `min_affection` / `max_affection` / `has_promise` / `hook_types` / `co_present_pending` / `co_present_missing` / `card_triggers_pending` / `max_triggers`；`pace_block()` 原签名保留，新增 `pace_limits` / `pace_block_cfg` / `idle_left_cfg` 承接 `custom_daily_cap`（含 `-1` 不限次）与 `custom_idle_turns`；`build_pool()` 分流 `signature_track` / `hook_types_only` 并跳过限次卡；`_inject_hook()` 将钩子摘要注入 `director_note`。
  4. `GensokyoDirector.gd`：`_apply_co_present()` 按 `optional_co_present` 选中双人/单人同框提示注入卡面副本，不原地修改原 pick；核验四文件其余接线与 v1.3 兼容（老存档缺失字段自动补空，损坏字段粘性 `pending`）。
- 全量验证（最终源码字节，日志见 `research/_local_refs/v1_4_engine_r2_20261216/`）：
  - Godot 4.7.2 `--headless` 原 v1.3 回归 14 套共 `13,556` 项断言 `0` 失败（含 `batch_a_content` 默认 60、`--personal` 90、`batch_b_state -- --samples` 221）；另 `pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - 新增 `tests/v1_4_r1_r6.gd` 黑盒验收：`6 groups, 437 checks, 0 failures, scenes 41 pass / 0 fail / 0 pending`，逐场景明细（输入条件、实际触发结果、关键数值/状态断言与 PASS/FAIL）落盘 `research/v1_4_engine_r2_test_receipt.md`。R1 三层隔离/同卡限次/原地不刷新/离开 3 回合再回（7 场景）、R2 穿透/同地缓冲/换图清缓冲/自定义节奏（7 场景）、R3 `max_triggers` + `consumed_hooks` + SL 回退 + `void_pending`（8 场景）、R4 双档同框/门控/变体拒收/零 `ForcePortraits`（10 场景）、R5 损坏字段与坏信箱 `pending` 熔断（5 场景）、R6 成品包与隐私（4 场景）全部 PASS。
  - 成品包：`python tools/pack_pck.py` 重建未压缩 full 版 `dist/gensokyo_director.pck`（PCK v4、Godot 4.7.2、flags=2、13 条目），**340,693 字节**，SHA256 `7a84b359dfb14f16fbaaec99694047d8e3f3e20b2d490580ad1147660b026196`；无源码隔离宿主 `pck_smoke.gd -- --variant=full` 26/26 通过。
  - 三处确定性隐私扫描（`tools/pack_pck.py::privacy_patterns()` 规则，脱敏不回显）：① 源码与配置（含新增测试、验收报表与 `LOG.md`）`files_scanned=45 privacy_hits=0`；② 成品 PCK 13 条目 `privacy_hits=0`；③ 本分支 Git 历史（HEAD 可达提交消息 + 相对基线 `ce9b1c7` 改动 diff）`privacy_hits=0`；原始结果已写入 `research/v1_4_engine_r2_test_receipt.md`。
- 改动范围（`git diff --name-only` 相对 `ce9b1c7`，单一提交含本 `LOG.md`）：`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/director_content.gd`、`mods/gensokyo_director/director_engine.gd`、`mods/gensokyo_director/store.gd`、`tests/v1_4_r1_r6.gd`（新）、`research/v1_4_engine_r2_test_receipt.md`（新）、`LOG.md`。
- 交付边界：未改动 `director_ui.gd`、`modmeta/mod.json`（版本保持 `1.2.2`）与 `README.md`；未调用/依赖 `ForcePortraitsModUI`；未硬编码外部专属卡进内置默认 JSON；未改 `Rules.pace_block` 原签名；未打 Tag、未 `git push`、未改游戏安装目录；工作区既有 `AGENTS.md`、`SPEC.md` 及未跟踪文档/`research/` 文件保持不动、未纳入本次提交。
- 原始日志：`research/_local_refs/v1_4_engine_r2_20261216/`（本地忽略目录，仅留档不入库）。

## 2026-12-14 | v1.3-unified-r4 Step 2–4：闭塞节点倍率/分桶封顶、原著白名单、`exempt_nodes` 与全量离线验收（L3）

**本人批准：待本人核验。**

- 规格基线：`SPEC_v1_3.md`（`v1.3-unified-r4`，唯一真源）；对照参考镜像 `tools/gensokyo_director_card_tester_v13.py` 逐项核实并同步本地 `tools/gensokyo_director_card_tester.py`。
- 核心实现：
  1. `store.gd`：48 节点表补齐 7 处锁定配置（`thwiki_aqshouse` / `hieda_residence` 的 `local_mult: 2.6`、`traveler_cap: 0.30`；`bamboo_forest_of_the_lost` `traveler_cap: 0.25`；`eientei` / `hakugyokurou` `traveler_cap: 0.15`；`kasen_palace` / `chireiden` / `scarlet_devil_mansion_interior` 的 `visitor_mode: "whitelist"` 与 SPEC 原著白名单）；`immersion` 新增 `secluded_local_mult: 2.3`、`secluded_invited_cap: 0.30`、`secluded_traveler_cap: 0.20`、`local_exempt_penalty_tags: ["宅居"]`；`_coerce_nodes` / `_coerce_immersion` 按范围逐键校验并回退非法值。
  2. `director_engine.gd`：`node_profile()` 读取/钳位新字段；`presence_of()` 在 `traveler` 通道执行 `whitelist` 白名单拦截；`modified_weight()` 支持按 `local_exempt_penalty_tags` 跳过扣分型修正；`build_pool()` 对 `local` 绕过偏远区衰减、按 `local_mult` 加权、对 `exempt_nodes` 命中者视同 `local` 豁免惩罚标签，并在闭塞节点汇总阶段执行 `invited_cap` / `traveler_cap` 分桶封顶。
  3. 与参考镜像的基线兼容修正：参考镜像将 `scene_mult` 提前到生面孔封顶之前且对全部节点豁免 `local` 的生面孔封顶，会打破锁定的 v1.2 117/119 基线（极端空池、自家主卧与 2 条内置自测新增 FAIL）。按 SPEC §4「零新增 FAIL」与底层权重口径，保留 v1.2 生面孔封顶顺序（`pre_scene` 口径不变），并仅在 `node.access == "secluded"` 下将 `local` 排除出生面孔封顶，使 `tools/v1_3_stats.py` 六处秘境触发率降幅全部 < 5 个百分点；`tools/gensokyo_director_card_tester.py` 与引擎保持同一实现。
  4. `director_content.gd` / `world.gd`：角色白名单新增可选 `exempt_nodes`（节点 ID 字符串数组，非法整条剔除）；`world.social()` 向候选角色透传 `exempt_nodes`。
  5. 数据文件：`mods/gensokyo_director/defaults/gensokyo_director_characters.json` 与 `research/gensokyo_director_characters_v1.1_public.json` 为 `char_yukari_th07` 增加 `"exempt_nodes": ["hakugyokurou"]`；本地个人角色表同步（`research/_local_v1_1/` 按约定忽略不入库）。事件卡 `defaults/gensokyo_director_events.json` 与公开/个人卡表已具备 r4 要求的 `encounter` / `outdoor_only` / 场外地点与文案，本轮无需再改。
  6. `tools/gensokyo_director_card_tester.py`：同步 r4 节点默认值、`immersion` 新键、`modified_weight` 惩罚豁免、`node_profile` 新字段、`presence_of` 白名单、`local` 远程衰减绕过与 `local_mult`、`exempt_nodes` 惩罚豁免、闭塞分桶封顶；`CHAR_KEYS` / `validate_characters` / `build_people` 支持 `exempt_nodes`。
  7. `tests/v1_3_r1_r9.gd`：新增 R11（r4 节点表锁定值、`immersion` 默认键、配置校验回退、`exempt_nodes` 白名单与透传、白名单拦截、`local_mult`、`exempt_nodes` 惩罚豁免、分桶封顶、本地绕过远程衰减、开放/闭塞节点生面孔封顶口径）；先落测试实测 `11 groups, 113 checks, 26 failures` 红灯，落地后 `11 groups, 115 checks, 0 failures`。
- 全量验证（最终代码字节，日志见 `research/_local_refs/v1_3_r4_step2_4_20261214/`）：
  - Godot 4.7.2 `--headless` 14 套共 `13,556` 项断言 `0` 失败：batch_a_content 60、batch_a_world 106、phase1 406、phase2 196、phase3_backend 376、phase3_ui 83、sim_1000 10,515、v1_2_ux_fix 155、v1_2_phase3 63、v1_2_2_oneclick 28、module7 1,190、batch_b_notes 42、batch_b_state 221、v1_3_r1_r9 115；另 `batch_a_content -- --personal` 90/90、`pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - `gensokyo_director_card_tester.py --engine --store --taste-db --selftest --days 1000`：引擎常量与 `store.gd` 同步均 `[通过]`，37/37 角色与 22/22 公开卡有效，内置自测 `32/32` 全过，硬指标 `117/119`；仅既有 2 条探索型 high 档 `1.781` / `1.725`（期望 2~2.8，旧验收线未改）FAIL，无新增 FAIL，退出码 `2`；`defaults/` 双表快速校验同为 32/32 自测通过。
  - `python tools/v1_3_stats.py`：`STATS_FAILED=[]`（退出码 0）；6 处秘境触发率降幅 `3.85 / 0.63 / 4.22 / 3.18 / 2.95 / 3.22` 个百分点（均 < 5），本地 + 熟人占比 `96.7% / 97.9% / 92.1% / 90.3% / 94.9% / 92.3%`（均 ≥ 55%），三处单居民点屋主 `owner_first=true`，全图昼夜可达 `66/66`，带冷却连续同人最大 `1`。
- 改动范围（`git diff --name-only` 相对 `82eaab5`，单一提交含本 `LOG.md`）：`mods/gensokyo_director/defaults/gensokyo_director_characters.json`、`mods/gensokyo_director/director_content.gd`、`mods/gensokyo_director/director_engine.gd`、`mods/gensokyo_director/store.gd`、`mods/gensokyo_director/world.gd`、`research/gensokyo_director_characters_v1.1_public.json`、`tests/v1_3_r1_r9.gd`、`tools/gensokyo_director_card_tester.py`、`LOG.md`。
- 交付边界：未打包 `.pck`、未手动上传云盘、未改动 `director_ui.gd`、`README.md` 与工作区原有未跟踪 `research/` 文件。
- 原始日志：`research/_local_refs/v1_3_r4_step2_4_20261214/`（`step2_r11_red.log`、`r11_after.log`、`godot_suite_r4.log`、`card_tester_selftest_1000.log`、`card_tester_defaults_quick.log`、`stats_3seeds_2000.log`；本地忽略目录，仅留档不入库）。

## 2026-12-14 | v1.3-unified-r3 盲审返工：immersion 总开关、pending 档位、歇息误判、cluster 覆盖与留证补齐（L3）

**本人批准：待本人核验。**

- 交付代码提交：`commit:20287ce`；本回执所在的 `LOG.md` 为紧随其后的单独提交（避免把提交自身的 SHA 写入自身）。
- 修复（逐条对应返工单）：
  1. `immersion.enabled` 总开关接通。`director_engine.gd` 新增 `immersion_on()`；关闭时 `presence_of()` 只保留 Step A 物理铁律（`unavailable` 与 `roaming_elsewhere` 的 `scheduled_elsewhere`），`night_blocked()` 返回 `false`，`build_pool()` 跳过 `casual` / `outdoor_only` / `secluded_traveler_mult`；`world.gd::social()` 不产出 `resting_elsewhere`；`GensokyoDirector.agenda_hidden()` 不再隐藏 `{agenda}`。`tools/gensokyo_director_card_tester.py` 的 `presence_of / night_blocked / encounter_gate / FastPool` 同步；关闭态慢/快路径在 235 行快照上同集同权。
  2. `world.gd::social()` 缺失档位改读 `immersion.pending_power_tier` 并钳位 `0..5`，不再硬编码 `5`；R10 实测 `pending=3` 生效、`pending=9` 钳到 `5`。
  3. `world.gd::roaming_maps()` 空 `sub_spot` + 歇息原因归 `resting_elsewhere`，不再误给 `roaming_here`（×2.0）；具名歇息子地点与玩家同房时仍归 `roaming_here`。
  4. `store.gd::_merge_legacy_regions()` 只要用户 `nodes[id]` 显式出现 `cluster` 键（含空串）就跳过旧 `remote.regions`；未给该键时仍兼容旧配置。
  5. 留证：`tests/sim_1000.gd` 断言 `66,642 → 10,515` 的成因见 `research/_local_refs/v1_3_rework_20261214/sim_1000_check_count.md`；8 个既有测试文件的完整脱敏 diff 在 `research/_local_refs/v1_3_step2_4_20261214/tests_diff.patch`。
- 验证（重跑）：
  - Godot 4.7.2 `--headless` 14 套：`13,512` checks / `0` failures（`v1_3_r1_r9` 扩到 R1–R10，71 checks；`sim_1000` 10,515；`batch_b_state -- --samples` 221）；`batch_a_content -- --personal` 90/90；`pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - `card_tester.py --selftest --days 1000`（public 37 角色 / 22 卡既有基线，真实 `--taste-db`）：硬指标 `117/119`，2 FAIL 仅既有两条探索型 high（10% `1.781`、15% `1.725`，期望 `2~2.8` 未改）；内置自测 `32/32` 全过（含新增 6 条）。
  - 3 种子（42 / 2026 / 7777）× 每场景 2,000 抽：`STATS_FAILED=[]`；48 节点昼夜可达 `66/66`；6 个秘境单抽率相对 v1.2 降幅 `1.65~3.45` 个百分点；本地+熟人占比 `86.0%~96.1%`；三处单居民点屋主均 `owner_first=true`；带 `char_cooldown` 的连续同人最大 `1`。
- 改动范围（`git diff --name-only` 代码提交）：`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/director_engine.gd`、`mods/gensokyo_director/store.gd`、`mods/gensokyo_director/world.gd`、`tests/v1_3_r1_r9.gd`、`tools/gensokyo_director_card_tester.py`；回执提交：`LOG.md`。`director_ui.gd` 零改动。
- 原始日志（脱敏）：`research/_local_refs/v1_3_rework_20261214/`（`godot_suite_rework.log`、`card_tester_selftest_1000.log`、`stats_3seeds_2000.log`、`sim_1000_check_count.md`、`sim_1000_night_probe.log`、`parity_disabled_slow_fast.log`）与 `research/_local_refs/v1_3_step2_4_20261214/tests_diff.patch`；已同步云盘镜像对应目录。

## 2026-12-14 | v1.3-unified-r3 Step 2–4 核心重构、全量离线验证与统计底线（L3）

**本人批准：待本人核验。**

- 规格基线：`SPEC_v1_3.md` 已确认 `v1.3-unified-r3` / 定稿 `2026-12-14`；本地 `mods/` 与云端镜像代码哈希一致。Step 2 先落 `tests/v1_3_r1_r9.gd`，改动源码前实测 `9 groups / 47 checks / 27 failures`，R1/R2 均红；Step 3 后同一套扩到 `9 groups / 49 checks / 0 failures`。
- 核心实现：
  - `store.gd` 新增 48 节点 `OPTION_DEFAULTS.nodes`（含 `hieda_residence`、收紧后的 `max_tier: 2/3/5`、`residents: ["char_akyuu"]`）与 `OPTION_DEFAULTS.immersion`；`remote.regions` 仍保留低优先级旧配置合并。
  - `world.gd` 补齐阿求/小铃卧室 `ROOM_OWNERS`；新增原生 `power_tier` 解析（`^T\s*(\d{1,2})`，缺失按 `pending=5`）；`daily_roam_plan` 改为区分 `roaming_here / roaming_elsewhere / resting_elsewhere`，过滤过期、已结案与客房歇息记录。
  - `director_engine.gd` 新增 `presence_of()` 单行道分流与 `casual / purposeful / special` 门控；`owner_circle()` 收口为仅认 `room_owner_id` 双向 `close_to`，删除同 `bind_node` 与单向透传。
  - `director_content.gd`、`notes.gd`、`GensokyoDirector.gd` 与 `defaults/gensokyo_director_events.json`：加入 `encounter` / `outdoor_only` / 可选 `power_tier` 白名单；公共 22 卡与本地全量 27 卡完成标注、文案微调、`地底 ×0.2` 清理；非 local 的 `{agenda}` 按 `immersion.hide_nonlocal_agenda` 置空。
  - `tools/gensokyo_director_card_tester.py` 同步 nodes / immersion / owner_circle / presence_of / encounter；新增 `tools/v1_3_stats.py` 与 `research/v1_3_power_tiers.json`（Gate 0 真实 67 人档位与绑定节点）。
- 全量验证：
  - Godot 4.7.2 `--headless` 14 套，合计 `13,490` 项断言 `0` 失败：batch_a_content 60、batch_a_world 106、phase1 406、phase2 196、phase3_backend 376、phase3_ui 83、sim_1000 10,515、v1_2_ux_fix 155、v1_2_phase3 63、v1_2_2_oneclick 28、module7 1,190、batch_b_notes 42、batch_b_state 221、v1_3_r1_r9 49；另 `batch_a_content -- --personal` 90/90、隔离 `pck_smoke` 26/26、`pytest tests/test_sim_turns.py tests/test_pack_pck.py` 6/6。
  - `card_tester.py --selftest --days 1000`（真实 `--taste-db`）：**117/119 PASS，2 FAIL**，仅既有两条探索型 high 验收线（10% 拥挤 `1.781`、15% 拥挤 `1.725`，期望 `2~2.8` 未改），无新增 FAIL；第 9 组口味桥接 11/11 PASS。
  - 3 种子（42 / 2026 / 7777）× 每场景 2,000 抽：`STATS_FAILED=[]`；6 个秘境单抽率相对 v1.2 降幅 `1.65~3.45` 个百分点（均 < 5），本地+熟人占比 `86.0%~96.1%`；48 节点昼夜可达性 `66/66`（排除自带 `禁足` 的 `char_flandre_th06`）；三处单居民点屋主均为 `presence=local` 第一；6 个秘境带 `char_cooldown` 的连续同人最大 `1`。
- 交付边界：本轮不打包最终发布 `.pck`；仅以 `build/v1_3_smoke/gensokyo_director.pck` 做隔离冒烟，未写入 `dist/`、未打包发布、未手动上传云盘。`defaults/` 双表已随仓库提供（37 角色 / 22 公开卡）；个人全量 27 卡表在本地 `_local_v1_1` 同步更新，入库仍按既有约定忽略。
- 改动范围（`git diff --name-only HEAD~1 HEAD`；含未跟踪新增文件）：`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/director_content.gd`、`mods/gensokyo_director/director_engine.gd`、`mods/gensokyo_director/notes.gd`、`mods/gensokyo_director/store.gd`、`mods/gensokyo_director/world.gd`、`mods/gensokyo_director/defaults/gensokyo_director_events.json`（新）、`mods/gensokyo_director/defaults/gensokyo_director_characters.json`（新）、`research/gensokyo_director_events_v1.1_public.json`、`research/v1_3_power_tier_probe.md`、`research/v1_3_power_tiers.json`（新）、`tools/gensokyo_director_card_tester.py`、`tools/v1_3_stats.py`（新）、`tests/v1_3_r1_r9.gd`（新）、`tests/batch_a_world.gd`、`tests/batch_b_state.gd`、`tests/host.gd`、`tests/module7.gd`、`tests/phase1.gd`、`tests/phase2.gd`、`tests/sim_1000.gd`、`tests/test_sim_turns.py`、`LOG.md`。`director_ui.gd` 零改动。
- 原始日志（脱敏，仅 `res://` / `user://` 相对路径、结构、计数与断言）：`research/_local_refs/v1_3_step2_4_20261214/`。

## 2026-12-13 | v1.2.2 单 `.pck` 一键满血版 / 纯净轻量版双版本构建、首次启动自释放与边界修复（L2）

**本地验收通过：Godot 4.7.2 完整 13 套无头回归 69,598/69,598 项断言 0 失败（含新增 `v1_2_2_oneclick` 28/28），隔离成品冒烟双版本全绿（`full` 26/26、`lite` 25/25），`pack_pck` 单测 3/3，`module7` GDScript↔Python 对拍最大误差 `0.0000000000000284`；完整一键版 `gensokyo_director.pck`（271,022 字节，SHA256 `fdab71074de4f469fbdd1185aea4a562342ea17cdccd0d7cc777847fa6e51e38`）与纯净轻量版 `gensokyo_director_lite.pck`（234,759 字节，SHA256 `80604674d271b6d76e3f77d8e88893326ada4ecf0317f02f7b26fddff30bce61`）均通过校验且三点隐私扫描 0 真实命中。**

- 单包自释放与边界修复（`mods/gensokyo_director/store.gd`）：
  - `_open_dir()` 统一先通过 `ProjectSettings.globalize_path()` 转换 `user://` / `res://` 路径再递归创建目录，避免全新存档 `user://mods/` 不存在时建目录失败。
  - `content(name)` 新增首次启动安全自释放：仅当 `user://mods/` 下目标文件不存在且包内 `res://mods/gensokyo_director/defaults/<name>` 存在时，先建目录再释放 37 角色 + 22 卡公开双表并记 `seed_default_pack file=<name>`；绝不覆盖玩家已有的自定义 JSON；写入失败时打印 warning、记录 `seed_default_pack_readonly file=<name>` 并直接从内置只读模板加载进内存且命中缓存；纯净版（无 `defaults/`）安静跳过释放，保持 4 张保底日常卡逻辑。
- 双版本打包与元数据升级（`modmeta/mod.json`、`tools/pack_pck.py`、`tests/test_pack_pck.py`）：
  - `modmeta/mod.json` 版本号升级为 `1.2.2`（`id` 保持 `GensokyoDirector`）。
  - `tools/pack_pck.py` 新增 `--variant full|lite|all`：`full` 产出 `dist/gensokyo_director.pck`（13 个包内条目，含 `defaults/*.json` 37 角色 + 22 卡）；`lite` 产出 `dist/gensokyo_director_lite.pck`（11 个包内条目，严禁含 `defaults/`）。
- 全量回归与双包冒烟：
  - 13 套无头回归合计 `69,598` 项断言 `0` 失败：`phase1` 406 / `phase2` 196 / `phase3_backend` 376 / `phase3_ui` 83 / `sim_1000` 66,642 / `module7` 1,190 / `batch_a_content -- --personal` 90（无 `--personal` 60）/ `batch_a_world` 106 / `batch_b_notes` 42 / `batch_b_state -- --samples` 221（无 `--samples` 208）/ `v1_2_phase3` 63 / `v1_2_ux_fix` 155 / `v1_2_2_oneclick` 28。
  - 隔离宿主冒烟：`pck_smoke -- --variant full` 26/26（验证自动释放 37 角色 + 22 卡）、`pck_smoke -- --variant lite` 25/25（验证无释放且仅 4 张保底卡）。
- 发布产物与文档对齐：
  - `dist/release_v1.2.2/` 整理齐 4 个公开文件：`gensokyo_director.pck`（271,022 B）、`gensokyo_director_lite.pck`（234,759 B）、`public_vanilla_pack.zip`（8,906 B，SHA256 `08b7741ce4bb9964a1344af0834827c5c8f26c1952603b5892ffe4f8d90d0862`）、`RELEASE_NOTES_v1.2.2.md`。
  - 已同步云盘最新 `README.md`、`工坊投稿简介.md` 并回填全部真实 SHA256（全仓与交付目录占位符、重复词及待定标记扫描均 0 命中），`gensokyo_director.pck` 已覆盖本机游戏目录 `mods/` 与云盘 `MOD_已修复成品/`。

## 2026-12-13 | v1.2.1 跨地点 hist_len 误裁热修、modmeta/mod.json 框架清单与正式发布收口（L3）

**本地复跑通过：Godot 4.7.2 完整 12 套无头回归 69,570/69,570 项断言 0 失败，隔离成品冒烟 22/22，`module7` GDScript↔Python 对拍最大误差 `0.0000000000000284`；最终 PCK 233,502 字节，SHA256 `65a77d7f3ff47d1d6347eaa6247a1d2c66c72b1b9fca519df29a52d61f3c4cc3`，与游戏 `mods/gensokyo_director.pck` 逐字节一致。本人批准：已批准发布（2026-12-13）。**

- 回归：12 套合计断言 `69,570`、失败 `0`（phase1 406 / phase2 196 / phase3_backend 376 / phase3_ui 83 / sim_1000 66,642 / module7 1,190 / batch_a_content 90 / batch_a_world 106 / batch_b_notes 42 / batch_b_state 221 / v1_2_phase3 63 / v1_2_ux_fix 155）；隔离 pck_smoke `22/22`；`module7` 最大误差 `0.0000000000000284`（< `1e-6`）。
- modmeta/mod.json 字段核验：引用框架 v2.15 源码（`core/pck_tool.py`、`godot_bridge/ModManagerUI.gd`、`core/mod_analyzer.py`、`core/workshop.py`），框架不解析 `modmeta/mod.json` —— pck_tool 只做 PCK 读写合并，ModManagerUI 只按运行时节点发现 MOD；唯一被识别的清单文件是任意子目录下 basename 为 `mod_meta.json` 的文件，且只提取 `dependencies`/`requires`。最终只写入标准字段 `id`/`name`/`version`/`author`/`description`/`entry`/`tags`/`provides`，两项跨 MOD 联动（《幻想乡动态异变录》《幻想美食纪行》）只写在 `description`，未添加框架不支持的无效联动键。
- 缺绘卷 2.0 启动提示：`_notify_missing_framework(reason)` 已在 `_ready()` 缺总线各分支前调用，仅非无头非测试模式弹一次性 AcceptDialog，无头下单测 `test_missing_framework_silent_exit` 通过。
- 隐私清理：`tools/gensokyo_director_card_tester.py` 旧夹具描述中的存档文件名引用已替换为「脱敏测试样本」，未改逻辑或断言。
- 发布封面：README 顶部启用 `gensokyo_heartbeat_工坊封面_16x9.png`（1672×941 PNG），替代旧 JPG 注释位。
- 改动范围（`git diff --name-only`，相对当前 HEAD，相对路径）：`modmeta/mod.json`（新）、`tools/pack_pck.py`、`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/store.gd`、`tests/v1_2_ux_fix.gd`、`tools/gensokyo_director_card_tester.py`（隐私清理一行）、`gensokyo_heartbeat_工坊封面_16x9.png`（发布封面，新）、`README.md`、`工坊投稿简介.md`、`LOG.md`、`.gitignore`、`research/gensokyo_director_characters_personal_v1.0.json`（删除跟踪）、`research/gensokyo_director_events_personal_v1.0_tuned.json`（删除跟踪）。
- 隐私扫描：成品 PCK 0 真实命中；Git 跟踪文件 0 真实命中（仅 `AGENTS.md` 规则正文 2 处凭据文件名示例，属允许）；Git 历史 0 真实命中；既有私有历史中的旧个人表文件名与旧存档槽位名文本提及，列为「公开推送前需评估历史清理」的 caveat。

## 2026-12-12 | v1.2 Phase 3 本地合入、真实存档拟合与实机回归（L3）

**本地执行通过：既有 11 套 72,720/72,720，新增 v1.2 实测 63/63；真实存档拟合全部护栏达标，常数锁定；最终 PCK 221,118 字节，SHA256 `235451bd81139f8ff2c273b951010f65d95dcc35a1b1ce0030c6dc33ffbe985d`，成品冒烟 22/22。本人批准：已批准发布（2026-12-13）。** 本轮未降低既有通过标准；只按 v1.2 规格更新了公共区拥挤门槛、`_try_event` 签名与测试宿主字段。

- 合入：8 个 `.gd` + 更新版 `card_tester.py`；`pack_pck.py` 补入两个 taste 脚本；`director_ui.gd` 零改动。修了一处 `store.gd:724` 的 GDScript 类型推断编译阻断（修复前 76/172，修复后 406/406），并把首次 apply 静默漏掉的两个文件补齐。
- 实测：10 项 v1.2 清单见 [Phase 3 报告](research/v1_2_phase3_codex_report.md)。第 5 项实机 `mapped=32/74`（当前 CardDB 45 人，32 为交集，42 条外部条目不在本机阵容）；第 9 项纯逻辑通过，无头主菜单会话无法完成立绘提前弹出的实机观察，留待人工实机复核。
- 拟合：low/medium/high 混合日均 0.997 / 1.919 / 2.593；远客平时 0.93%、异变 1.58%；世界乘子 1.495；饮食压制 0.5/0.5/1.0。全部达标，未调常数。
- 隐私：最终 PCK 0；仓库与历史只有 `AGENTS.md` 规则正文的 2 处凭据文件名示例，属规则措辞，不是路径/凭据/存档内容；未改规则、未改写历史。
- 改动范围（相对任务前工作树）：`mods/autoloads/GensokyoDirector.gd`、`mods/gensokyo_director/{director_content,director_engine,notes,store,world}.gd`、新增 `taste_bridge.gd` / `taste_fallback_db.gd`、`tools/gensokyo_director_card_tester.py`、`tools/pack_pck.py`、`tests/host.gd`、`tests/phase1.gd`、`tests/sim_1000.gd`、`tests/batch_a_world.gd`、`tests/batch_b_state.gd`、`tests/module7.gd`、`tests/module7_oracle.py`、新增 `tests/fixtures/` 与 `tests/v1_2_phase3.gd`、`research/v1_2_phase3_codex_report.md`。
- `git diff --name-only`（相对 `HEAD 82b17a3`）另有任务前的 v1.1 未提交改动：`LOG.md`、`SPEC.md`、`director_ui.gd`、`tests/pck_smoke.gd`、`tests/phase2.gd`、`tests/phase3_backend.gd`、`tests/phase3_ui.gd`。`director_ui.gd` 本轮哈希未变（`c63a787e…`），不是本轮改的。
- 未提交、未改 `README.md`；等本人核验后再提交、更新 README 与云盘归档。

## 2026-12-12 | v1.1 联合盲审一次性修复与最终收口（L3）

**本地复跑通过：Godot 4.7.2 共 11 套、72,318/72,318 项断言通过；公开版与个人隔离版均以原生 `0.67` 通过 70/70 项硬指标；打包单测 2/2。上述命令均退出 `0`。本人批准：待本人核验。** 本轮只重打成品、复跑和补回执，未改运行时代码、核心参数或测试期望。

- **最终成品**：[dist/gensokyo_director.pck](dist/gensokyo_director.pck)，**140,296 字节**，SHA256 `1c8b930ae8daa4cd55a24dcf74a4afd3ea66936273ee659afac75b9651701ddb`。构建及成品读回均为 `privacy_hits=0 / extra_entries=0`；仅含 8 个运行时脚本，无 JSON。无 `mods/` 源码的隔离宿主直接挂载该包，烟测 22/22。
- **读档范围**：3 份仓内脱敏样本各走完一次 PB/GS，整数值浮点时钟与面板一致，未触发 `R8 bad_game_state`。实时存档和游戏实机未跑；云盘同步本轮未执行。
- **提交前**：仍有 2 份已被 Git 跟踪的旧 **v1.0 个人表**，须经本人确认后清理，清理前不整仓外发。本轮保留原表，未提交；v1.1 个人隔离双表均被 Git 忽略、未被跟踪、不在成品包内。

<details>
<summary>联合盲审清单：FIX-0～10、SYNC-1～4 和 Astra 读档复核</summary>

| 项 | 本轮核对结果 |
| :--- | :--- |
| FIX-0 | 整数值浮点时钟正常采样；分数、NaN、无穷及异常值仍被拒。`batch_a_world`、`batch_b_state -- --samples`、成品 `pck_smoke` 通过。 |
| FIX-1 | 换图、红线、拥挤、时钟异常、写盘受阻或备注无法注入等路径均静默撤回待开场访客；覆盖、停留、待开场签、告辞标记清空，后续不补告辞。已出场者正常告辞。`batch_b_state`、`phase2` 通过。 |
| FIX-2 | 角色配置仅剔除单个坏条目，其余角色原样保留。`batch_a_content` 通过。 |
| FIX-3 | 单角色好感、情节备忘或深度事件字段损坏时只跳过该人。`batch_a_world` 通过。 |
| FIX-4 | 私汤唯一熟人被宿主拒绝时，重试只跳过外门，仍可能抽中空签；空签不收费。`batch_b_state` 通过。 |
| FIX-5 | 跨午夜的访客退场后首个有效空闲回合只累计 1，重挂后进度仍在；普通新日仍按规格解封。`batch_b_state` 通过。 |
| FIX-6 | 破冰加成仅公共区生效，随熟人数增加归零；非公共场景不放大。`module7` 双端快照、双版校验器、成品公共区日志均通过。 |
| FIX-7 | `w_floor` 接受非负值、拒绝负值；内置样包留白率 `0.67`。`batch_a_content` 通过。 |
| FIX-8 | 卡面与 `when.time_slots` 的时段交集为空时拒收该卡，理由为 `invalid_card`。`batch_a_content` 通过。 |
| FIX-9 | 面板六态（`--`、访客在场、已暂停、今日已满、余 N 回合、就绪）文案和优先级通过 `phase3_ui`。 |
| FIX-10 | 20 字场外卡无退场者时不追加 `AFTER`，仍满足备注下限。`batch_b_notes` 通过。 |
| Astra 读档静默清理 | 冷启动重挂只给已开场者补告辞；按时钟或历史长度回到开场前，静默清覆盖、保留原触发账、不提示未来才出场的访客告辞。`batch_b_state` 两轴断言通过。 |
| SYNC-1 | 本体四个伴侣字段的类型与行号见下表；`lover_ids: ["char_reimu_th06"]` 实测进入 `lover` 关系档，标签和挚友名单不代替伴侣字段。`batch_a_world` 通过。 |
| SYNC-2 | 模拟器 8 处 `bind_node` 与仓内 CardDB 摘录一致；告辞占一回合、红线冻结停留、角色冷却从到场起算、时段边界与 `world.gd` 一致。中期混合作息 high 日均公开版 `2.409`、个人版 `2.364`，均在 `2.3～2.6`；公共区退场至再触发间隔分别为 `6.79`、`6.70` 回合。 |
| SYNC-3 | 本地 `SPEC.md`（`v1.1-r1`）、[拟合基准](research/v1_1_formula_benchmark_and_targets.md) 与现行引擎口径一致；两版 `--engine` 常量核对通过，源码与成品均实测注册 `PB=975 / GS=1010`。本轮未覆写引擎、未回推核验修复前基线；云盘同步未跑。 |
| SYNC-4 | v1.1 隔离双表未入 Git 或 PCK，Git 可见 JSON 无同内容副本；成品隐私与额外条目均为 0。旧 v1.0 个人表按本次要求仅提醒、不删除；可选文案未改。 |

**SYNC-1 本体依据**：由 `research/_local_refs/core-src/game_state.gdc` 的字节码原始行号表定位，不把字符串提取行号当成源码行号。

| 字段 | 类型 | 声明行 | 存盘行 | 读盘行 |
| :--- | :--- | ---: | ---: | ---: |
| `lover_id` | `String` | 137 | 3108 | 3263 |
| `lover_ids` | `Array[String]` | 291 | 3054 | 3198 |
| `spouse_id` | `String` | 138 | 3108 | 3266 |
| `spouse_ids` | `Array[String]` | 140 | 3109 | 3268 |

同文件 `char_relation_tags`（292 行）为关系标签字典，`platonic_ids`（354 行）为单独的挚友 ID 数组；导演只从上表四项认定伴侣。便于文本检索：同目录 `game_state.strings.txt` 的四个字段分别在 3563、3504、3564、3566 行。3 份脱敏样本的单值为空字符串、名单为空数组；非空名单行为由上述单测验证。

</details>

<details>
<summary>全量实测命令、断言数与退出码</summary>

| Godot 4.7.2 无头套件 | 通过 / 总断言 | 退出码 |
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
| `module7`（11 份快照、104 对候选） | 788/788 | 0 |
| `pck_smoke`（最终包） | 22/22 | 0 |
| **合计 11 套** | **72,318/72,318** | **全部 0** |

`module7` 的 GDScript ↔ Python 最大绝对误差为 `1.42e-14`（小于 `1e-6`）。11 套启动时均报 `Failed to read the root certificate store.`，离线断言均执行到末尾。

| Python 命令 | 实测结果 | 退出码 |
| :--- | :--- | ---: |
| 公开版 `card_tester --selftest` | 37/37 人、22/22 卡；21 条内置自测 OK，70/70 硬指标通过 | 0 |
| 个人隔离版 `card_tester --selftest` | 69/69 人、27/27 卡；22 条内置自测 OK，70/70 硬指标通过 | 0 |
| `python tools/pack_pck.py` | 8 个脚本；`privacy_hits=0 / extra_entries=0` | 0 |
| `python -m unittest tests/test_pack_pck.py` | 2/2：隐私拒绝时保留旧包，首次失败不留包 | 0 |
| `python tools/pack_pck.py --verify-only` | 直接读回最终包，大小、SHA256 与构建输出一致；`privacy_hits=0 / extra_entries=0` | 0 |

逐套输出、打包读回和本体行号摘录存放在 [本轮本地验收记录](build/final_merge/joint-audit-acceptance-20261212/)。从仓库根目录运行，`$G` 指向指定的 Godot 4.7.2 控制台，双版均读取 JSON 原值，不从命令行覆写。

```powershell
$env:PYTHONUTF8 = '1'
$env:PYTHONDONTWRITEBYTECODE = '1'
& $G --version  # 4.7.2.stable.official.ed1daf0bf，退出 0
foreach ($s in 'phase1','phase2','phase3_backend','phase3_ui','sim_1000','batch_a_content','batch_a_world','batch_b_notes','batch_b_state','module7') {
    $a = @('--headless','--path','.','--script',"tests/$s.gd")
    if ($s -eq 'batch_a_content') { $a += @('--','--personal') }
    if ($s -eq 'batch_b_state') { $a += @('--','--samples') }
    & $G @a; "$s : $LASTEXITCODE"
}
python tools/gensokyo_director_card_tester.py --events research/gensokyo_director_events_v1.1_public.json --chars research/gensokyo_director_characters_v1.1_public.json --engine mods/gensokyo_director/director_engine.gd --selftest
python tools/gensokyo_director_card_tester.py --events research/_local_v1_1/gensokyo_director_events_v1.1_personal.json --chars research/_local_v1_1/gensokyo_director_characters_v1.1_personal.json --engine mods/gensokyo_director/director_engine.gd --selftest
$T = New-Item -ItemType Directory -Force 'build/final_merge/joint-audit-acceptance-20261212/pack-test-temp'
$env:TEMP = $env:TMP = $T.FullName
python tools/pack_pck.py
python -m unittest tests/test_pack_pck.py
python tools/pack_pck.py --verify-only
$H = "build/final_merge/joint-audit-pck-host-$PID"
New-Item -ItemType Directory -Path "$H/tests" -Force | Out-Null
Copy-Item -LiteralPath 'project.godot' -Destination $H
Copy-Item -LiteralPath 'tests/host.gd','tests/pck_smoke.gd' -Destination "$H/tests"
& $G --headless --path $H --script res://tests/pck_smoke.gd
```

</details>

<details>
<summary>改动范围：git diff --name-only（含前轮、共 17 个已跟踪文件）</summary>

```text
LOG.md
SPEC.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/director_content.gd
mods/gensokyo_director/director_engine.gd
mods/gensokyo_director/director_ui.gd
mods/gensokyo_director/notes.gd
mods/gensokyo_director/store.gd
mods/gensokyo_director/world.gd
tests/pck_smoke.gd
tests/phase1.gd
tests/phase2.gd
tests/phase3_backend.gd
tests/phase3_ui.gd
tests/sim_1000.gd
tools/gensokyo_director_card_tester.py
tools/pack_pck.py
```

上表只有 `LOG.md` 在本轮修改。已存在但未跟踪的验收输入包括 `mods/gensokyo_director/indoor_spots_v1_1.gd`、公开双表、拟合基准和 CardDB 摘录，以及 `tests/batch_a_content.gd`、`tests/batch_a_world.gd`、`tests/batch_b_notes.gd`、`tests/batch_b_state.gd`、`tests/module7.gd`、`tests/module7_oracle.py`。重打的 `dist/gensokyo_director.pck` 和本地验收记录均在 Git 忽略目录。

</details>

---

## 2026-12-12 | v1.1 模块 ② 合入与全量验收收口（L3）

**本地验收通过：Godot 4.7.2 的 11 套无头测试共 31,242 项通过、0 失败；双版原生硬指标各 65/65；打包回归 2/2。所有套件及打包命令退出码均为 `0`。** 上轮唯一失败的钩子顺序已在源码总线和最新成品内分别实测：`PB=975 / GS=1010`。本轮未改运行时代码、核心系数或测试期望。**本人批准：待本人核验。**

| 无头套件 | 通过 / 总数 | 验证要点 |
| :--- | ---: | :--- |
| `phase1`、`phase2` | 400/400、190/190 | 底盘与抽签回归 |
| `phase3_backend`、`phase3_ui` | 332/332、77/77 | 后端与侧栏 |
| `sim_1000` | 29,226/29,226 | 低、中、高各 1,000 回合 |
| `batch_a_content -- --personal`、`batch_a_world` | 84/84、86/86 | 双版内容与世界快照 |
| `batch_b_notes`、`batch_b_state` | 40/40、150/150 | 备注、状态与真实注册顺序 |
| `module7` | 637/637 | GDScript ↔ Python：五场景、9 份快照、86 对候选；最大绝对误差 `0.0000000000000142`，小于 `1e-6` |
| `pck_smoke` | 20/20 | 无 `mods/` 源码的宿主直接挂载本轮 `dist` 成品，验证侧栏、钩子、到场、备注、换图清理与卸载 |

- **校验器与数据**：指定的 `research/gensokyo_director_card_tester.py` 不存在。另查 Git 非忽略范围时，首次发现 2 个同名脚本（唯一性检查退出 `1`）；将未跟踪的 v1.0 工具包原样移入 `research/_local_legacy/` 后，复验只剩 `tools/gensokyo_director_card_tester.py`（退出 `0`）。双版直接读取 JSON 原值 `0.67`，未覆写参数；个人版载入 69/69 人、27/27 卡，公开版 37/37 人、22/22 卡，分别通过内置自测和 65/65 项硬指标。
- **最终成品**：[dist/gensokyo_director.pck](dist/gensokyo_director.pck)，**136,119 字节**；SHA256 `47a5238256d0ab70ffa58827717dc555b06403d101f231008deb9e625b351053`。构建及直接读回均为 8 个运行时脚本、`privacy_hits=0 / extra_entries=0`；无 JSON。打包单测另验隐私拒绝后保留旧成品、首次构建失败不留包。v1.1 个人双表在 Git 忽略区，非忽略 JSON 中无其内容副本。
- **交接**：若整仓外发，须先排除已被 Git 跟踪的两份 **v1.0** 个人表；它们不在本次 PCK 中，本轮未删改 Git 历史。批次 A §2 的 5 项留待云端全仓盲审后统一处理；本轮未提交。

<details>
<summary>实测命令与逐套输出</summary>

下列命令从仓库根目录执行，`$G` 指向指定的 Godot 控制台。套件逐一取退出码；[本轮逐套统计及成品读回记录](build/final_merge/closeout-20261212/)。Godot 启动时报告 `Failed to read the root certificate store.`；上述离线套件均执行到末尾。

```powershell
Test-Path -LiteralPath 'research/gensokyo_director_card_tester.py'  # False
Test-Path -LiteralPath 'tools/gensokyo_director_card_tester.py' -PathType Leaf  # True
git ls-files --cached --others --exclude-standard -- '*gensokyo_director_card_tester.py'
git check-ignore -- research/_local_v1_1/gensokyo_director_events_v1.1_personal.json research/_local_v1_1/gensokyo_director_characters_v1.1_personal.json
& $G --version  # 4.7.2.stable.official.ed1daf0bf
foreach ($s in 'phase1','phase2','phase3_backend','phase3_ui','sim_1000','batch_a_content','batch_a_world','batch_b_notes','batch_b_state','module7') {
    $a = @('--headless','--path','.','--script',"tests/$s.gd")
    if ($s -eq 'batch_a_content') { $a += @('--','--personal') }
    & $G @a; "$s : $LASTEXITCODE"
}
python tools/gensokyo_director_card_tester.py --events research/_local_v1_1/gensokyo_director_events_v1.1_personal.json --chars research/_local_v1_1/gensokyo_director_characters_v1.1_personal.json --engine mods/gensokyo_director/director_engine.gd --selftest
python tools/gensokyo_director_card_tester.py --events research/gensokyo_director_events_v1.1_public.json --chars research/gensokyo_director_characters_v1.1_public.json --engine mods/gensokyo_director/director_engine.gd --selftest
python tools/pack_pck.py
python -m unittest tests/test_pack_pck.py
# 在新目录里只放工程描述、测试宿主与冒烟脚本；PCK 从原 dist 路径挂载。
$H = "build/final_merge/closeout-pck-host-$PID"
New-Item -ItemType Directory -Path "$H/tests" -Force | Out-Null
Copy-Item -LiteralPath 'project.godot' -Destination $H
Copy-Item -LiteralPath 'tests/host.gd','tests/pck_smoke.gd' -Destination "$H/tests"
& $G --headless --path $H --script res://tests/pck_smoke.gd
python tools/pack_pck.py --verify-only
```

</details>

<details>
<summary>改动范围：git diff --name-only（整个工作树，17 个已跟踪文件）</summary>

```text
LOG.md
SPEC.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/director_content.gd
mods/gensokyo_director/director_engine.gd
mods/gensokyo_director/director_ui.gd
mods/gensokyo_director/notes.gd
mods/gensokyo_director/store.gd
mods/gensokyo_director/world.gd
tests/pck_smoke.gd
tests/phase1.gd
tests/phase2.gd
tests/phase3_backend.gd
tests/phase3_ui.gd
tests/sim_1000.gd
tools/gensokyo_director_card_tester.py
tools/pack_pck.py
```

上表仅 `LOG.md` 由本次收尾编辑。另有已参与本轮验收的未跟踪文件：`mods/gensokyo_director/indoor_spots_v1_1.gd`、`research/gensokyo_director_events_v1.1_public.json`、`research/gensokyo_director_characters_v1.1_public.json`、`tests/batch_a_content.gd`、`tests/batch_a_world.gd`、`tests/batch_b_notes.gd`、`tests/batch_b_state.gd`、`tests/module7.gd`、`tests/module7_oracle.py`。重新生成的 `dist/gensokyo_director.pck` 为 Git 忽略产物。

</details>

---

## 2026-12-12 | v1.1 B 批 · ④备注 → ①底盘（L3）

**验收结论：10 套无头脚本实跑，9 套退出 0；28,669 项中 28,668 通过、1 失败。** 唯一失败是总线实际注册 `PB=975 / GS=975`，本批要求 `PB=975 / GS=1010`。仓内 `SPEC.md` §2.1 仍为 `960~990`，而且本批禁止改规格。请规格持有人先把该条同步为 `1010`（在 SceneCastSync `1000` 之后、DirectorModeFW `9999` 之前），或本人明确豁免这一次“先升规格”的顺序；随后由本地负责方改 GS 注册值、同步 Phase 1 的旧范围断言并复验。当前不能签收防立绘抢跑。

- **④ 备注**：实际 PB 序列化增量上限 650 字符，计入新建字段、引号及转义，超限舍整句。按实时场景、时段、事务和备忘选变体；只有室内来访注入原句。事务按角色避开前两次来访用过的项，只有实际送入备注才记标识；原生备忘取最新正文前 30 字；约定按归属、窄日期、完成标记与同角色日程筛选。相邻独立占位符各自成句，内嵌缺项连整句去掉；不落盘私人正文。
- **① 底盘**：全局间隔只数合法空闲回合，在场、告辞、红线、移动及重复结算均不扣；跨日归零，单卡/单人继续按分钟。旧账本 `next_eligible_total_mins` 保留读取：首次观测按尚余的旧间隔比例向上折算，回到迁移前重新折算。写盘失败不扣回合。三个只读状态已在实际侧栏控件上验证。到场未确认从同池剔除该人所有卡签，最多首抽加三次重试，种子递增，不重开留白门。PB 与 GS 不再按房间名拦人；亲密信号为 `true` 仍拦，私室内的战斗、结局及拥挤红线也保留。
- **内容与②对接**：`Store.content()` 已把卡包增删及同秒同长度改写纳入缓存，拒收日志只记包序号、卡序号、受限 ID 与原因。23:53 双版事件表复验：public 22 卡 / 37 人，personal 27 卡 / 69 人，零误拒、零样卡回退。②仍接收 `sample + social` 的时段、场景、房主、顺路名单、浴区、在场性别及每人十字段；未修改算法或模拟器。
- **实测明细**（通过/总数）：`batch_a_content -- --personal` 84/84，`batch_a_world` 86/86，`batch_b_notes` 40/40，`batch_b_state` **99/100（退出 1）**，`phase1` 399/399，`phase2` 186/186，`phase3_backend` 332/332，`phase3_ui` 77/77，`sim_1000` 27,348/27,348（三档各 1,000 回合），`pck_smoke` 17/17。施工前的定向复现：④ 19 项失败、① 44 项失败。原分钟门控、私室禁入、500 字及分钟面板用例仅迁移受新合同影响的部分，保留分钟级单卡/角色、幂等、精准清场、只读、失败恢复断言。

  ```powershell
  # $G 为本机 Godot 4.7.2 控制台。每个脚本单独检查退出码。
  & $G --headless --path . --script tests/batch_a_content.gd -- --personal
  foreach ($s in 'batch_a_world','batch_b_notes','batch_b_state','phase1','phase2','phase3_backend','phase3_ui','sim_1000') { & $G --headless --path . --script "tests/$s.gd"; "$s : $LASTEXITCODE" }
  & $G --headless --path build/batch_b/pck/sandbox/hosts/game --script res://tests/pck_smoke.gd
  ```

  [逐套输出和测试包清单](build/batch_b/)；无源码隔离工程挂载本批测试包，包内 8 个脚本读回相符，隐私命中 0、额外条目 0；未替换正式包。**⑦待 Claude 的②及拟合报告合入后**，再联跑五场景和 3,000 模拟日五组指标，核验正式 PCK 并交 L3 盲审。

**改动范围（`git diff --name-only`，整个工作树）：**

```text
LOG.md
SPEC.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/director_content.gd
mods/gensokyo_director/director_ui.gd
mods/gensokyo_director/notes.gd
mods/gensokyo_director/store.gd
mods/gensokyo_director/world.gd
tests/phase1.gd
tests/phase2.gd
tests/phase3_backend.gd
tests/phase3_ui.gd
tests/sim_1000.gd
tools/pack_pck.py
```

本批另新增未跟踪的 `tests/batch_b_notes.gd`、`tests/batch_b_state.gd`。上述 `SPEC.md`、`director_content.gd`、`world.gd`、`pack_pck.py` 差异均在 B 开工前已存在；`phase2.gd`、`LOG.md` 叠加在 A 的改动上。**本人批准：待本人核验。未提交。**

---

## 2026-12-11 | v1.1 批次 A · 第 0 步 → ③ → ⑤（L3）

- **同步**：public 双表原样进入 `research/`；personal 双表仅在 Git 忽略的 `research/_local_v1_1/` 校验。public **22 卡 / 37 人**、personal **27 卡 / 69 人**，全部载入，零误拒、零样卡回退。云端地点脚本原样独立引入，PCK 清单仅增加这一项依赖。
- **③**：`events_report(doc)` 返回好卡和 `rejected`（序号、受限 ID、原因）。生产主文件入口已逐卡隔离；全坏保留空池，仅文档或 defaults 损坏才整表回退。`load_event_packs(doc, packs_dir)` 按文件名升序叠加，后包有效同 ID 卡原位覆写，坏卡不抹掉前包好卡。卡面 `time_slots` 同步给 `when.time_slots`，两者并存取交集；`variants` 保留给④。
- **⑤ → ②**：按生产入口的 `World.sample(gs).merged(World.social(gs, db, rules))` 核对。`time_slot`、`scene_type`、`room_owner_id` 均为字符串；`roaming_here` 为 `cid → true`；`bath_same_gender` 为布尔；`present_npc_genders` 为 `Array[String]`，洗浴只数在场 NPC，不数玩家。`people[cid]` 的 `enabled / gender / close_to / bind_node / is_lover / known / affection / memos / tags / agenda` 十项实测通过。另验 `indoor_state` 三态、五类场景、15 间有主私室、动态收卡/恢复，以及 `daily_roam_plan` 浮点分钟的左闭右开边界。
- **先红后绿**：施工前，③初版复现 15 项中 9 项失败，⑤初版复现 68 项中 61 项失败。`phase2.gd` 旧断言要求一张坏卡整表回退，与当前 `SPEC.md` §3.3 相反；现分别断言“文档损坏仍回退”和“每张坏卡被拒、同表好卡保留”，重复 ID、非法条件与角色表回退仍有断言。
- **实测**：Godot **4.7.2**，8 套均退出 `0`，**24,863 项通过，0 失败**：③ 84、⑤ 86、Phase 1 398、Phase 2 186、Phase 3 后端 324、UI 77、千回合模拟 23,691、隔离 PCK 冒烟 17。Python 打包回归另计 2/2。测试 PCK 读回 8 份运行时脚本，隐私命中 0、额外条目 0；未覆盖发布包。输出见 [无头日志及包清单](build/batch_a/)。

  ```powershell
  # $G 为本机 Godot 4.7.2 控制台。内容套件末尾参数启用本地 personal 双表验收。
  & $G --headless --path . --script tests/batch_a_content.gd -- --personal
  foreach ($s in 'batch_a_world','phase1','phase2','phase3_backend','phase3_ui','sim_1000') { & $G --headless --path . --script "tests/$s.gd" }
  & $G --headless --path build/batch_a/pck-34648/sandbox/hosts/game --script res://tests/pck_smoke.gd
  python -B -m unittest discover -s tests -p test_pack_pck.py
  ```

- **④①接手**：④在 PB 用当回合的 `indoor_state`，仅室内来访加轻提示；依条件应用变体、独立省略空占位并守备注预算。①把 `Store.content(EVENTS)` 接到 `load_event_packs`，缓存纳入目录增删改，再将 `rejected` 安全写入轮转日志；当前游戏只自动读取主表。①同时移除 PB、GS 的旧房间硬拦截，保留亲密红线，接退场后空闲冷却。②算法与拟合不在本次验收范围。

**改动范围（`git diff --name-only`）**：

```text
LOG.md
SPEC.md
mods/gensokyo_director/director_content.gd
mods/gensokyo_director/world.gd
tests/phase2.gd
tools/pack_pck.py
```

`SPEC.md` 是开工前已有差异，非本批修改。下列为 `git status --short` 补列的本批新增文件，未暂存：

```text
mods/gensokyo_director/indoor_spots_v1_1.gd
research/gensokyo_director_characters_v1.1_public.json
research/gensokyo_director_events_v1.1_public.json
tests/batch_a_content.gd
tests/batch_a_world.gd
```

**本人批准：批次 A 已验收。** 本批未提交。

---

## 2026-12-10 | v1.0 内容补全与 v1.1 前置探针（L1 内容/文档）

- **交付**：更新 `user://mods/gensokyo_director_characters.json`（19 名角色标签，保留原有倍率与文文「正事」）与 `gensokyo_director_events.json`（原 4 张保底卡 + 4 张专属卡，共 8 张）；修正 `README.md` 的 `need_met` 语义与隐藏开关说明；新增 `research/v1_1_preflight.md` 四项探针报告。
- **角色核对**：以游戏内嵌 `CardDB` 实测 37 张角色卡，原生卡均无 `tags` 字段；`char_reimu_th06` / `char_marisa_th06` / `char_suika_th075` / `char_eirin_th08` / `char_aya_th09` / `char_cirno_th06` 均与 `CardDB.characters` 对上。未发现 `char_kahureimu_th06`。
- **无头校验**：Godot 4.7.2 无头直接调用 `director_content.gd` 的 `events()` / `characters()`，两份 JSON 均非空，`cards.size() == 8`，19 名角色全部通过，退出 `0`；无回退样卡。另用 `director_engine.gd` 的 `build_pool()` 跑合成局面：8 张卡全部进入候选，宴会卡只落在 `爱热闹` 标签角色，永琳/萃香/魔理沙卡各自只落在对应 `cid`。再用 `notes.gd` 实合成 4 张新卡：宴会/再战各 1 条自动记账提醒，永琳/魔理沙 0 条；永琳的 `money_delta = 150` / `stamina_delta = -15` / `stat_exp_gains` / 「玩家点头后」「拒绝或犹豫」「不改任何数值」全部保留，未被 500 字预算截断。
- **探针结论**：`spawn_rumor` / `set_temp_mood` 原生结算实测生效，未清空日程覆盖表与记忆钩子；异变 MOD 阶段 0/1/2/3 与 `get_incident_data()` 引用语义已实测；`memory_hooks` 日期样本 28 条「明日(第N天)」、0 条裸「第N天」、22 条过去式「第N日」、241 条无日期；逐卡拒收与卡包合并给出最小改动方案。
- **边界**：未修改任何 `.gd` 运行时脚本、`.pck` 或 `SPEC.md`；未提交。

### 改动范围（`git diff --name-only`）

```text
LOG.md
README.md
```

`git status --short` 另列本单新增未跟踪的 `research/v1_1_preflight.md`；另有一个本单前已存在的未跟踪文档，未触碰。

- **本人批准**：待本人核验。

---

## 2026-12-10 | Phase 3 · 盲审 5 项修复与成品 PCK（L3，模板 B）

- **交付**：针对 `commit:e2f2cb8` 盲审的 5 项发现，按 `SPEC.md v1.1` 修复；[完整 Diff](build/phase3/phase3-audit-fix.patch) 与[成品 PCK](dist/gensokyo_director.pck) 随附。本人批准：**待本人核验**。
- **修复**：紧急清场只撤导演归属，保留同行／玩家角色的立绘、不报离场；暂停只停回合，已初始化账本仍清理地图／读档变化并重试写盘，F12 禁用不处理、暂停冷启动不写盘。脱树或已释放的 RightPanel 回退重挂，失效舞台行不刷新。日夜色板兼容 HTML 色串，宿主重涂后同快照只恢复标签字色；原布局、文案和日夜色值不变。打包先在同目录暂存并核验，成功才原子替换旧包。
- **先红后绿**：修复前，后端 **324 项、15 失败**，UI **77 项、8 失败**，Python 打包回归 **2 项、2 失败**；修复后同用例全部通过。原始输出：`build/phase3/audit-red-*.log`、`build/phase3/audit-green-*.log`。
- **Godot 4.7.2 无头真测：6 套、24692 项、0 失败**，均退出 `0`。引擎启动有 Windows 根证书库读取提示，套件无运行脚本错误。Python 打包回归另计 **2 项、0 失败**，覆盖已有成品保护与首次拒绝后无残留。

  ```text
  Phase 1: 10 groups, 398 checks, 0 failures
  Phase 2: 7 groups, 185 checks, 0 failures
  Phase 3 backend: 9 groups, 324 checks, 0 failures
  Phase 3 UI: 5 groups, 77 checks, 0 failures
  Simulation: 3 x 1000 turns, 23691 checks, 0 failures
  PCK smoke: 17 checks, 0 failures
  ```

- **成品与隐私**：PCK v4／`flags=2`，7 份运行时脚本，**100756 字节**，`privacy_hits=0`，`extra_entries=0`。成品在无 `mods/` 源码的隔离工程实挂。打包与交付隐私结果见 [`audit-pack.log`](build/phase3/audit-pack.log) 和 [`audit-privacy.log`](build/phase3/audit-privacy.log)。
- **SHA256**：`0425f12faded11259dbf11b2e2cc89787c97a47ab9465292fe1be789d6678990`
- **待验收**：本候选的独立复审和第 2 轮游戏实机未跑；未提交，未写入游戏目录。

### 改动范围（`git diff --name-only e2f2cb8`）

```text
LOG.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/director_ui.gd
tests/phase3_backend.gd
tests/phase3_ui.gd
tools/pack_pck.py
```

新增未跟踪的 `tests/test_pack_pck.py` 也已纳入完整 Diff，无须暂存。

---

## 2026-12-10 | Phase 3 · 前端接线、全量真测与成品 PCK（L3，模板 B）

- **基线与候选**：起点 `eb34fee`，按已批准的 `SPEC.md v1.1` 接入；本次未改规格、回合规则或配置格式。交付 [完整 Diff](build/phase3/phase3-full.patch)、[云端交互预览](build/phase3/frontend_preview/ui_preview.html) 和 [最终 PCK](dist/gensokyo_director.pck)。本人批准：**待本人核验**。
- **接线与兼容修复**：总线就绪后挂载，档位、总开关与清场即时刷新，F12 隐藏回调立即生效，暂停仍可清场，退出拆卸卡片。按本次真测要求，无头与游戏走同一接线路径。`director_ui.gd` 兼容修复 **0 处**，与云端交付逐字节一致。旧测试仅适配按钮定位、云端卡片的 28px 按钮边界与公开清场入口；保留真实鼠标命中和所有清场、立绘、状态断言。
- **离线真测：通过**。官方 Godot `4.7.2` 便携控制台版以 `--headless --script` 实跑，6 套共 **24614 项，0 失败**，均退出 `0`。引擎启动有 Windows 根证书库读取提示，离线测试无解析或运行脚本错误。下列为实测摘要；完整输出在 `build/phase3/final-*.log`。

  ```text
  Phase 1: 10 groups, 398 checks, 0 failures
  Phase 2: 7 groups, 185 checks, 0 failures
  Phase 3 backend: 6 groups, 257 checks, 0 failures
  Phase 3 UI: 3 groups, 66 checks, 0 failures
  Simulation: 3 x 1000 turns, 23691 checks, 0 failures
  PCK smoke: pack-only UI mount, bus, GS arrival, PB note, move cleanup, JSON and unload; 17 checks, 0 failures
  ```

  UI 套件用真实鼠标事件覆盖四控件，验证 210px 窄栏、折叠、24 次不重建轮询、换场景及卸载。千回合模拟三档分别触发 12／24／36 次。成品冒烟从 `build/phase3/pck_host/` 启动；隔离工程只复制 `project.godot`、`tests/host.gd` 和 `tests/pck_smoke.gd`，挂包前不存在入口或前端源码，挂包后实际运行包内面板。
- **成品与隐私**：`python tools/pack_pck.py` 产出并读回核验 PCK v4 / Godot 4.7.2 / `flags=2`，**99791 字节，7 份运行时脚本**，`.remap`、测试、研究及其他多余条目均为 **0**。扫描 10 个 Git 改动文件、审阅补丁、本次验证日志和 PCK：本机绝对路径、用户名、凭据、个人存档名 `privacy_hits=0`。原始打包和扫描输出见 `build/phase3/final-pack.log`、`build/phase3/final-privacy.log`。
  **SHA256**：`fc0a3a0163c9ecad8aa99a81097ca4edb235b53a085bd61f90596c60f990aa4f`
- **待验收**：独立盲审与第 2 轮游戏实机未跑；由本人安排盲审，PASS 后进游戏核验。未提交、未安装到游戏目录。

### 改动范围（`git diff --name-only`）

```text
LOG.md
SPEC.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/store.gd
tests/pck_smoke.gd
tests/phase1.gd
tools/pack_pck.py
```

`git ls-files --others --exclude-standard` 另列 `mods/gensokyo_director/director_ui.gd`、`tests/phase3_backend.gd`、`tests/phase3_ui.gd`，均已纳入完整 Diff，无须暂存。

---

## 2026-12-10 | Phase 3 · 后端接口与紧急清场（L3，模板 B）

- **基线与候选**：起点 `eb34fee`，`SPEC.md v1.0 → v1.1`。候选为以下工作区 Diff；本人批准：**待本人核验**。
- **已交付**：用原版 `GameState` 符号和名单锁核对立绘字典，用绘卷主场景包装、现有立绘 MOD 核对 `_last_portraits` 与 `_update_vn_stage()`。手动清场只撤导演带来且未被他方接管的角色；常规回合不改立绘。冻结 UI API 已实现：只读快照、开关与档位持久化及紧急清场回执。用户暂停时原有按钮仍可用；F12 禁用时隐藏并阻止操作。
- **复现与规格变更**：原代码用真实按钮输入复现两处立绘残留、舞台未刷新（`repro-phase3_backend.log`，23 项、4 失败；另两项是 API 缺失及测试未全部进入）。Phase 1 原先把总开关和 F12 的按钮行为合并断言；现保留两者「钩子无副作用」的检查，按 v1.1 分别验证按钮拒绝与允许清场。
- **Godot 4.7.2 无头真测**：用仓库内的 `Godot_v4.7.2-stable_win64_console.exe --headless --script` 真跑，四套均退出 `0`。启动时有 Windows 根证书库读取提示；各套离线断言通过，无脚本错误。原始输出见 `build/phase3/`。

  ```text
  Phase 1: 10 groups, 398 checks, 0 failures
  Phase 2: 7 groups, 185 checks, 0 failures
  Phase 3 backend: 6 groups, 257 checks, 0 failures
  Simulation: 3 x 1000 turns, 23691 checks, 0 failures
  ```

  模拟涵盖 12 个游戏日，低／中／高三档分别触发 12／24／36 次。新增后端套件含同名接管、无效舞台、跨档、暂停重挂只读额度、配置与账本写失败后的恢复，以及退场提示只出现一次。
- **隐私与剩余验收**：改动文件扫描本机绝对路径、用户名、凭据和个人存档文件名均为 `0`。未改前端或打包，未暂存或提交；合并前端后再进行成品验证、独立盲审和第 2 轮实机验收。

### 改动范围（`git diff --name-only`）

```text
LOG.md
SPEC.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/store.gd
tests/phase1.gd
```

`git status --short` 另列未跟踪的新测试 `tests/phase3_backend.gd`；[完整审阅 Diff](build/phase3/phase3-backend.patch) 已包含它。

---

## 2026-12-10 | 第 1 轮实机回归 · 到场与读档边界（L3，模板 B）

- **基线与候选**：`SPEC.md v1.0`，起点 `89135cc`；候选为下列 Diff 和已挂载验证的 `dist/gensokyo_director_phase12_test.pck`。本人批准：**待本人核验**。
- **到场确认**：旧实现只查 `ScheduleManager` 表。`CastSyncFixPatch.gd:367–372,397–404` 读取 SM 表、使用同样的 `Array[String]` 调用且不依赖返回值；`ScheduleDateGuardUI.gd:346–355` 读取 `GameState` 表，存档只读样本也证实有同名顶层字典。小帮手 `features/summon.gd:168–198,281–329` 用自己的名册、离场冷却和立绘流程，`features/peek.gd:134–149` 只读立绘及同行；传送会清历史和整张覆盖表（`features/teleport.gd:1072–1079`）。未发现可用于导演的额外到场前置条件、返回契约或合规替代接口，不采用这些写法。
- **精准清场与诊断**：排除两侧既有覆盖；一次原生调用后查双表，共用同表只绑一次。清理仅 `erase` 账本归属且对象身份与签名均相符的条目。新账本按来源保存签名，读档只在重建表上按账本核验后恢复绑定；旧账本仍只认 SM。`trigger` 和 `arrival_unconfirmed` 记录卡 ID、角色 ID、回执类型或布尔值、两表存在/命中/条数及是否同表；不记录返回正文或条目内容。两次旧包实机未命中的宿主写入位置，留待用新字段核对。
- **移动与读档**：旧实现先按缩短的历史裁剪，再看移动；轮询还会把已处理的读档原因传给新回合。换世界或时间倒退优先按读档处理；地点变化或本回合 AI 移动信号走 `R7 moved`，不裁历史、不换代。同地点回退按双轴裁剪并换代，过期结算由 `_turn_epoch` 拦截，读档稳定后的正常回合不继承跳过原因。
- **偏离申报**：无规格或配置变更；不写原版存档或立绘，不改名单锁和正史守护，不触碰游戏目录。未更新 README 或同步云盘。
- **复现与离线真测**：先在旧运行时代码上跑首版新增用例，Phase 1 为 **384 项、41 失败**，复现漏认 GS 到场、移动误裁及读档首回合误跳过。修复后使用官方便携 Godot `4.7.2`，四组 `--headless --script` 均退出 `0`。启动时有 Windows 根证书库读取提示，不影响离线测试，无脚本错误。

  | 入口 | 实测 | 原始日志（`build/phase2/`） |
  | :--- | :--- | :--- |
  | `tests/phase1.gd` | 10 组，396 项，0 失败（含双表接管、重启及写盘失败回滚） | `phase12-fix-phase1.log` |
  | `tests/phase2.gd` | 7 组，185 项，0 失败 | `phase12-fix-phase2.log` |
  | `tests/sim_1000.gd` | 3 × 1000 回合，23691 项，0 失败；低/中/高分别触发 12/24/36 次 | `phase12-fix-sim_1000.log` |
  | `tests/pck_smoke.gd` | 10 项，0 失败；隔离工程只从实包装载，验证 GS 单侧到场、换区、诊断及卸载 | `phase12-fix-pck_smoke.log` |

- **成品与隐私**：`python tools/pack_pck.py` 重打并读回校验 6 份运行时脚本，`53888 bytes`，`privacy_hits=0`（`build/phase2/phase12-fix-pack.log`）。SHA256：`b11bccccbd3a4049b0e0cc07a518979f6a0a86f5454f2196979876eb3368fc00`。7 个 Git 改动文件和 6 份验证日志扫描无路径、用户名或凭据命中。PCK 按仓库约定保留在 `dist/`，不入 Git。
- **独立盲审**：Gemini 3.5 Flash，第 1 轮，`PASS（findings: []）`，绑定上述 PCK SHA256 及相对 `89135cc` 的运行时和测试 Diff。完整游戏复测待本人。
- **本地提交**：Git 写权限的审批请求未成功，回执所列改动尚未提交；开放本仓 `.git` 写权限后提交，不影响使用测试包复测。

### 改动范围（`git diff --name-only`，相对 `89135cc`）

```text
LOG.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/store.gd
mods/gensokyo_director/world.gd
tests/host.gd
tests/pck_smoke.gd
tests/phase1.gd
```

---

## 2026-12-10 | Phase 2 · 单池引擎、双 JSON、千回合模拟与测试 PCK（L3，模板 B）

- **目标与边界**：基于本机真实存档只读样本标定熟悉度与 `memory_hooks` 匹配规则；实现零引擎依赖纯函数模块 `director_engine.gd`（单池统一加权、`stranger_cap` 等比封顶、`idle_share` 留白防除零、连续熟悉度、三档备注措辞、防霸屏衰减与连庄惩罚、线性告辞含除零保护）；接入外置双 JSON（`gensokyo_director_events.json` / `gensokyo_director_characters.json`）与内置 4 张保底示例卡；升级轮转排查日志；产出 `tools/pack_pck.py` 及供第 1 轮实机验收用的 `dist/gensokyo_director_phase12_test.pck`。未做 Phase 3 完整 4 控件面板精修、独立盲审与 `README.md` 更新。
- **基线与候选**：`SPEC.md v1.0`，起点 `662bd8d`；候选为本阶段工作区 Diff。本人批准：**待本人核验**。
- **偏离申报**：无规格变更；严格按 `SPEC.md v1.0` 第 3 节与第 4.1 节落地。
- **真实存档只读标定结论（纯统计，不含任何原文/路径）**：
  - 3 份近期真实存档样本共含 `429` 条有效备忘（单角色 `1–14` 条）；`char_deep_events` 在实档中为数值计数而非数组，且与备忘高度重叠，暂不叠加，仅用于备注三档语气分流；好感不参与熟悉度。选定 Michaelis-Menten 双曲线 `F(x) = x / (x + 5.0)`（`5` 条半饱和 `0.50`，`14` 条 `0.737`，相比指数曲线 `0.856` 给老熟人保留更大区分度）。
  - `memory_hooks` 共 `41` 条均为字符串；只读查末 `16` 条，仅认同句唯一全名或带边界原生 ID，严禁单字名裸子串匹配，过滤已完成项并去重，每条 `+4`、单角封顶 `+8`。
- **离线真测：通过**。官方便携 Godot `4.7.2.stable.official.ed1daf0bf` 无头真跑全部 4 套测试，最后一次源码改动为 `00:18:51`（`notes.gd`），其后连续跑完全部验收均 **0 失败**：
  1. `tests/phase2.gd`（`build/phase2/phase2.log`，`00:18:56`）：**7 groups, 185 checks, 0 failures**。
  2. `tools/pack_pck.py`（`build/phase2/pck.log`，`00:24:42`）：产出 `dist/gensokyo_director_phase12_test.pck`（`PCK v4, Godot 4.7.2, flags=2, file_base=112`，仅含 `6` 份 `mods/` 运行时脚本，`50573 bytes`，`privacy_hits=0`，`SHA256 22fd4c3880230c0dd2eec11a80f1837f927f2c9b192bfc8b1bc368c0b90dca2d`）。
  3. `tests/phase1.gd` 回归（`build/phase2/phase1.log`，`00:24:55`）：**8 groups, 261 checks, 0 failures**。
  4. `tests/sim_1000.gd` 离线模拟（`build/phase2/sim_1000.log`，`00:25:30`）：**3 x 1000 turns, 23691 checks, 0 failures**（8 熟人含 `-14` + 30 生面孔，5–30 分钟/回合）：
     - `low`：`avg/day = 1.000`（`legal_draws=15`: known `60.00%` / stranger `20.00%` / idle `20.00%` / offstage `0.00%`）
     - `medium`：`avg/day = 2.000`（`legal_draws=28`: known `67.86%` / stranger `10.71%` / idle `14.29%` / offstage `7.14%`）
     - `high`：`avg/day = 3.000`（`legal_draws=44`: known `59.09%` / stranger `13.64%` / idle `18.18%` / offstage `9.09%`）
  5. `tests/pck_smoke.gd` 实包挂载冒烟（`build/phase2/pck-smoke-final.log`，`00:25:47`）：**PCK smoke: pack-only mount, bus, arrival, PB note, move cleanup, JSON and unload; 0 failures**。
- **实机与边界**：第 1 轮实机 7 项验收待本人进游戏核验；Phase 3 完整 4 控件 UI 与跨模型去叙事独立盲审未跑。
- **隐私与交付**：`dist/gensokyo_director_phase12_test.pck` 静态扫描 `privacy_hits=0`；仓库改动范围受 `.git/hooks/pre-commit` 隐私门禁保护；`research/_local_save_samples/` 与 `dist/` 均在 `.gitignore` 内绝不入库。

### 改动范围清单（相对基线 `662bd8d`）

```text
M  LOG.md
M  mods/autoloads/GensokyoDirector.gd
M  mods/gensokyo_director/notes.gd
M  mods/gensokyo_director/store.gd
M  mods/gensokyo_director/world.gd
M  tests/host.gd
M  tests/phase1.gd
A  mods/gensokyo_director/director_content.gd
A  mods/gensokyo_director/director_engine.gd
A  tests/pck_smoke.gd
A  tests/phase2.gd
A  tests/sim_1000.gd
A  tools/pack_pck.py
```

### Phase 2 原始关键输出摘录（来自 `build/phase2/*.log`）

```text
Phase 1: 8 groups, 261 checks, 0 failures
Phase 2: 7 groups, 185 checks, 0 failures
Simulation: 3 x 1000 turns, 23691 checks, 0 failures
PCK smoke: pack-only mount, bus, arrival, PB note, move cleanup, JSON and unload; 0 failures
dist/gensokyo_director_phase12_test.pck: PCK v4, Godot 4.7.2, flags=2, file_base=112
Verified: 6 runtime scripts, 50573 bytes, privacy_hits=0
SHA256 22fd4c3880230c0dd2eec11a80f1837f927f2c9b192bfc8b1bc368c0b90dca2d
```

---

## 2026-12-09 | Phase 1 · 最小安全底盘（L3，模板 B）

- **目标与边界**：只做模式 A 的两条回合钩子、独立账本、两张内置样卡和 RightPanel 紧急清场。未做 Phase 2 算法、外置卡包或 Phase 3 面板与打包。
- **基线与候选**：`SPEC.md v1.0`，起点 `23364e9`；候选为未提交的工作区 Diff。本人批准：**待本人核验**。
- **偏离申报**：无规格变更；按本次指令停在 Phase 1。`research/.gdignore` 让 Godot 忽略只读研究资料目录；只有 `mods/` 下的 4 份脚本属于运行时代码。
- **离线真测：通过**。官方 Godot `4.7.2.stable.official.ed1daf0bf` 直接加载生产 `.gd`；测试仅替代总线、GameState 与 ScheduleManager 宿主，使用隔离文件和真实的节点、鼠标事件与文件读写。8 组、261 项检查，0 失败，原始退出码 **0**。同令牌二入不多拉人、不多记账；同分钟回档只裁未来记录；F12 与总开关关闭时不注入、不拉人、不改账本。另测了同 ID 的他方覆盖、跨午夜冷却、坏文件重建、写入失败回滚，以及实际点击紧急按钮后的单回合退场提示。
- **运行与复现**：在仓库根目录运行下方命令。若需指定样卡，在 `user://mods/gensokyo_director_config.json` 的 `options` 中设 `debug_force_next: true`，`debug_card_id` 取 `aya_interview` 或 `market_bell`（留空则不限）；非法时段保留开关，合法触发后自动复位。该开关不在界面里。
- **实机与边界**：完整游戏、名单锁立绘联调未跑；独立盲审未跑（成品阶段），PCK 不适用。原版参考中未见可读的唯一世界 ID；身份分槽采用原生姓名、扮演角色和小传的摘要。不同世界若三项完全相同，会共用历史槽。原版读档替换在场表时，仍可识别重载并按时刻和历史长度清理。
- **环境记录**：首次沙盒启动报 `Could not create directory: 'user://logs'.` 和 `Failed to open log file for writing: user://logs/godot.log`。测试工程关闭桌面默认文件日志，将标准输出和错误原样收进 `build/phase1/godot-raw.log`；不需改便携目录权限。最终运行仍有下列 Windows 根证书库读取错误；本组不联网，未出现 `Parse Error` 或 `SCRIPT ERROR`。
- **隐私与交付**：新增源码、测试、回执、导演排查日志及最终引擎输出已扫本机路径、常见凭据与私钥模式，无命中。测试使用合成身份，未读取玩家存档。未提交、未发布，README 与云盘未更新。

### 改动范围与完整 Diff

`git status --short`（真实工作区）：

```text
?? LOG.md
?? mods/
?? project.godot
?? research/.gdignore
?? tests/
```

9 个文件全是新增，默认索引下的 `git diff --name-only` 无输出。沙盒未获写真实索引许可，故在忽略目录 `build/phase1/` 内使用以同一 HEAD 建立的独立审阅索引，只给新增路径做意向标记。该索引的 `git diff --name-only` 原始输出如下；[完整 Diff](build/phase1/phase1.patch) 含本回执，可直接审阅，不需要暂存或提交。

```text
LOG.md
mods/autoloads/GensokyoDirector.gd
mods/gensokyo_director/notes.gd
mods/gensokyo_director/store.gd
mods/gensokyo_director/world.gd
project.godot
research/.gdignore
tests/host.gd
tests/phase1.gd
```

### 原始命令与输出

```powershell
& 'research/_local_refs/godot-portable/Godot_v4.7.2-stable_win64_console.exe' --headless --script tests/phase1.gd *> build/phase1/godot-raw.log
$LASTEXITCODE
```

退出码：`0`。

<details><summary>Godot 原始输出（含启动诊断与所有挂载行）</summary>

```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

ERROR: Failed to read the root certificate store.
   at: get_system_ca_certificates (platform/windows/os_windows.cpp:2582)
【幻想乡动势】已接入绘卷总线 2.0
PASS 总线、两帧挂载、RightPanel 和卸载
【幻想乡动势】已接入绘卷总线 2.0
PASS 同令牌幂等、双卡、提示字数、自然退场和强制复位
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 八条退让红线、硬排除与移动先清场
【幻想乡动势】已接入绘卷总线 2.0
PASS 同分钟 SL、双轴裁剪、跨档与建角换代
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS F12 与总开关零副作用、紧急按钮
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 文件自愈、重启恢复、日志轮转与拉人失败
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 低中高三档绝对分钟冷却与每日上限
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 读档恢复、同名归属保护、写失败回滚与原生种子
Phase 1: 8 groups, 261 checks, 0 failures
```

</details>
