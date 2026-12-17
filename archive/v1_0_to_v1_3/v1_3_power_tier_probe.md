# v1_3_power_tier_probe.md — Gate 0 (T0-1) 原生实力分档只读探针报告

- 日期：2026-12-13
- 关联规格：`SPEC_v1_3.md`（`v1.3-unified-r2`）
- 方式：Godot 4.7.2 控制台版 `--headless`，独立临时 `user://`（`gsprobe_gate0_20261213`），复制现役合并 MOD 包与导演配置到隔离目录，只读实例化 `CardDB` / `world.gd` / `director_engine.gd` / `indoor_spots_v1_1.gd`；探针脚本为临时 autoload，运行后已从隔离目录删除，原始探针与输出留存于 `research/_local_refs/gate0_probe_20261213/`（供 T3 盲审复核）。
- 基线：指南向仓库现役 `mods/gensokyo_director/` 与 `tools/gensokyo_director_card_tester.py`（commit `c3d6f8b`）。
- 隐私：本报告只含结构、字段名、类型、计数与代码行号；不含本机绝对路径、存档正文、玩家存档名或剧情原文。

## 0. 结论总表

| 探项 | 状态 | 一句话结论 |
| :--- | :--- | :--- |
| 1. 原生 power_tier 字段 | **已实锤** | `CardDB.characters[cid].power_tier` 存在，`String`，运行期 67/67 覆盖；值形如 `T{0..5}_称号（说明）`，档位前缀 `^T(\d+)` 可稳定提取 |
| 2. 69 角色核对 | **已验** | 配置 69 = 运行时 67 + 2 张 `enabled=false`（`char_8ais86`、`char_u4xul0`），缺的 2 张均带 `禁足` 且被禁用，非探针漏读 |
| 3. 权重相乘链 | **已验** | `SCENES` 乘子在 `build_pool` 内单一乘法（`director_engine.gd:589`），无分支互相覆盖；`other_private` 房主 ×3.0 / 伴侣 ×1.5 / 熟人圈 ×1.0 / 普通外地熟人 ×0.05 作用对象为 `relation_of()` 输出档位 |
| 4. 私密空间路径 | **已验（两处）** | 白玉楼·幽幽子的本殿私室 = `indoor` / `other_private` / `room_owner_id=char_yuyuko_th07`；`thwiki_aqshouse` 主区域 = `outdoor` / `public` / 无房主（现役未含房主机制）；`char_akyuu` 运行期 `bind_node=hieda_residence` |
| 5. card_tester 状态机 | **已验（真推进）** | `--selftest` 含 1000 日 × 24 格行为流矩阵与 `simulate_days`，`char_until` 随回合计推进、`idle_next` 生命周期、P0-2 撤销记账回滚到拉人前状态，非无状态重复抽签 |

## 1. 探项 1：原生 power_tier（核心）

### 1.1 字段名与类型（运行时逐键核对）

- 键名：`CardDB.characters[cid]["power_tier"]`。
- 类型：**`String`**，67/67 张运行期角色卡全部为 String，无缺值、无数字/数组形态。
- 覆盖：运行期 67 张角色卡 `has("power_tier")` 全部为 true，缺字段 0 张。
- 候选键检索：对 `power_tier / power / tier / power_tiers / rating / rank / strength / power_rank / combat_power / danger_level / threat_level / power_level / level / combat / power_class` 逐卡探测，**仅 `power_tier` 命中**，无第二候选键。

### 1.2 值域与格式

- 值形态：`T{0..5}` + 分隔符 + 称号（括号内为说明文字）。实测分隔符不唯一：`T4_上位`、`T1_顶尖人类魔法使`、`T5_普通人（第九代稗田，体弱…）`、`T0·…` 均出现（`·` / `_` / 空格）。
- 档位提取规则：正则 `^T\s*(\d{1,2})` 取首位数字即可，与 `SPEC_v1_3.md` 的 `char_tier`（`0 = T0 最强，5 = T5 普通人`）天然对齐，`max_tier` 比较可直接用该整数。
- 未发现 `T6+`、负值或非数字后缀档位；档位字符串长度 14~48 不等，称号/说明为设定文本（本报告不摘录）。

### 1.3 运行期 67 人档位分布（纯计数）

| T 档 | 数量 | 说明 |
| :---: | ---: | :--- |
| T0 | 10 | 规格外（阎魔 / 吸血鬼 / 月之贤者 / 最高裁判长等） |
| T1 | 12 | 顶尖（人类魔法使 / 鸦天狗 / 蓬莱人 / 月之公主等） |
| T2 | 11 | 上位（仙人 / 死神 / 月兔 / 半白泽等） |
| T3 | 21 | 中坚（妖精 / 妖怪 / 夜雀 / 使魔等） |
| T4 | 9 | 上位偏弱 / 非战斗上位 |
| T5 | 4 | 普通人 / 非战斗型 |
| 合计 | 67 | 与运行期 CardDB 角色数一致 |

### 1.4 与静态参考的交叉核对

- 本地静态导出（`research/mod_characters_full.json` 32 张 + `vanilla_characters_full.json` 37 张）逐张含 `power_tier`，格式与运行期一致。
- 运行期 67 ≠ 配置 69 的原因：`gensokyo_director_characters.json` 中 `char_8ais86` 与 `char_u4xul0` 均为 `"enabled": false` 且 `tags` 含 `禁足`，未被 `CardDB` 装载（与 `v1_1_location_and_roster_probe.md` §2.3 的 TH16/扩展角色收录规则一致）。**不是字段缺失**。

## 2. 探项 2：69 角色核对

- 配置 `gensokyo_director_characters.json` 69 个 `char_id`（`enabled` 统计：67 true / 2 false）。
- 运行期 `CardDB.characters` 67 个：配置有的运行时全有（67 交集），配置禁用 2 人不在运行期，无多余运行时角色。
- `bind_node` 运行期分布（计数）：youkai_mountain 8、misty_lake 7、scarlet_devil_mansion_interior 5、chireiden 4、eientei 4、mayohiga 3、magic_forest 3、human_village 3、hakurei_shrine 3、th16_backdoor 3、sanzu_river 2、bamboo_forest_of_the_lost 2、beast_path 2、kourindou 2、sunflower_field 2、hakugyokurou 2、underground_cave 2、old_hell_street 2，其余节点各 1（nameless_hill / scarlet_devil_mansion_gate / kasen_palace / suzunaan / **hieda_residence** / moriya_shrine / moriya_sando / moriya_ex）。
- `CardDB.characters` 本身**无** `tags` / `enabled` 字段（这两个键在导演配置 JSON 中）；运行期角色卡顶层键并集 56 个，`power_tier / bind_node / card_type / appearance / name / persona_rules / likes_dislikes_and_habits` 等 67/67，`affection_stage_caps / affection_attitude_tiers / spellcard_and_combat_rules` 66/67（`char_rinnosuke_th06` 缺战斗块，与 `carddb_characters_dump.md` 一致）。
- `char_akyuu` 运行期 `bind_node = hieda_residence`（suzunaan MOD 的真地点卡，PCK 内含 `mods/suzunaan/locations/loc_hieda_residence.json`）；`char_kosuzu = suzunaan`。→ 印证 `SPEC_v1_3.md` §3.1 对 `thwiki_aqshouse` 显式 `residents: ["char_akyuu"]` 的设计成立：阿求原生绑定不住在 `thwiki_aqshouse`，没有该表项就无法判 local。

## 3. 探项 3：现役权重相乘链核查

### 3.1 SCENES 常量（director_engine.gd:54-60，运行期原样导出一致）

| 场景 | quiet | owner | lover | circle | known | stranger | offstage |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| public | 1.0 | 1.0 | 1.0 | 1.0 | 1.0 | 1.0 | 1.0 |
| **other_private** | **0.5** | **3.0** | **1.5** | **1.0** | **0.05** | **0.05** | **0.5** |
| home_bedroom | 0.5 | 0.4 | 1.5 | 0.4 | 0.4 | 0.05 | 0.5 |
| public_bath | 0.6 | 0.8 | 1.0 | 0.8 | 0.8 | 0.3 | 0.6 |
| private_bath | 0.3 | 0.4 | 1.5 | 0.4 | 0.4 | 0.02 | 0.3 |

### 3.2 乘法链（无分支覆盖）

- 档位归属：`relation_of()`（director_engine.gd:299-308）单次把角色归入 `owner / lover / circle / known / stranger / offstage` 六档之一。
- 乘子生效：`build_pool` 内 `"scene_mult": float(mults[rel])`（:563）→ `row.weight *= row.scene_mult`（:589）。**单一乘法**，后续远端/生面孔封顶（:582-606）只缩放 `row.weight`，不回写 `scene_mult`，也不覆盖既有乘子。
- 完整权重链（:546-555）：`base_weight → familiarity → affection → modified_weight(+hooks, modifiers) → STREAK_DECAY 连庄 → ROAM_MULT → far.mult（未探索偏远区）→ world_mult（季节/异变/流言）→ taste_suppress → scene_mult`，全部为连乘，无 if/else 分支覆盖路径。
- v1.3 `traveler ×0.25`（`immersion.secluded_traveler_mult`）接入点：在该连乘链内增一个独立系数即可与 `scene_mult` 相乘，不会互相覆盖（`traveler` 档在 `presence_of` 分流后映射到 known/stranger 对应倍率，`×0.25` 作为密封额外因子叠加，不改写 `mults[rel]`）。

## 4. 探项 4：私密空间路径核查

现役判定函数（运行期实测）：`world.gd::_scene_type`（:16-25）、`indoor_spots_v1_1.gd::classify_indoor_state`（:110-121）、`world.gd::ROOM_OWNERS`（:7-14）。

| 场景 | indoor_state | scene_type | room_owner_id | 说明 |
| :--- | :--- | :--- | :--- | :--- |
| 白玉楼 · 幽幽子的本殿私室 | **indoor** | **other_private** | **char_yuyuko_th07** | 命中 `PRIVATE_ROOMS`，`ROOM_OWNERS` 值匹配 `char_yuyuko_th07` |
| `thwiki_aqshouse` 主区域 | **outdoor** | **public** | `""` | 不在 `INDOOR_NODES`，主区域无子地点归属，现役无房主/居民机制 |
| `suzunaan` 主区域 | outdoor | public | `""` | 同上 |
| `human_village` 旅笼客房 | **indoor** | public | `""` | 非私室场景，但命中 `rest_spot_keywords` 的「客房」关键词口径 |

结论：

1. 幽幽子私室私室现役三态判定与 `SPEC_v1_3.md` §3.1/§3.2 一致：`room_owner_id` 非空 → v1.3 的 `invited` 锚点收口（只认房主本人，`R9` 场景）自然成立。
2. `thwiki_aqshouse` 现役**无**房主/居民/同城互认机制（主区域 = outdoor + public + 无房主）；v1.3 需通过新增 `nodes` 表 `residents: ["char_akyuu"]` + `access: "secluded"` 落位。运行期 `char_akyuu.bind_node = hieda_residence`，印证必须靠 `residents` 显式补，不能靠 `bind_node`。

## 5. 探项 5：card_tester.py 状态机核查

### 5.1 结论：不是无状态重复抽签

- `--selftest`（tools/gensokyo_director_card_tester.py，commit `c3d6f8b`）除路径等价外，跑两组真实状态推进：
  1. `simulate_days`（:1294）：逐日 × 30 回合推进，`b["char_until"][cid] = total + CHAR_COOLDOWN`（:1318/1363/1369）、`idle_next` 生命周期（new_day/triggered/visitor/redline）、`recent_cast` 尾 10 连庄、`card_until` 冷却、`roam_here` 逐回合重算。`char_cooldown` 通过 `_blocked` / `FastPool` 的 `char_until` 门控（:996/1197/1201）作用于每一次抽签。
  2. `run_flow_suite` → `simulate_player_flow`（:2710）：PB→GS 两段状态机，含 `pending` 待出场签、`voided` 撤销记账（回滚 today/idle/char_until/card_until/recent_cast 到拉人前，:2736-2754）、`presented` 送达、离开概率、移动/拥挤/红线分支；`flow_days_max = 1000`（:318），24 格（3 画像 × 4 配置 × 三档）各 1000 日。
- 撤销记账单测：`P0-2 void_pending`（:2616-2636）直接断言「拉人后未出场被撤销 → today / idle_count / char_until / card_until / recent_cast 全部回到拉人前；已送达的不撤」通过。

### 5.2 实测（1000 日跑通）

`python tools/gensokyo_director_card_tester.py --events research/gensokyo_director_events_v1.1_public.json --chars research/gensokyo_director_characters_v1.1_public.json --engine mods/gensokyo_director/director_engine.gd --store mods/gensokyo_director/store.gd --selftest --days 1000`

- 引擎与 store 常量同步：PASS（`director_engine.gd` / `store.gd` 与镜像逐项一致）。
- 内置自测全 PASS，含：375 组随机状态快/慢路径逐项一致（最大误差 0.0）、`void_pending` 撤销回滚、拥挤口径、面板后缀、分档外门、浴池性别过滤、坏卡隔离、占位符残句。
- 整体 106/109 通过；3 项 FAIL：① 未传 `--taste-db`（跑法缺参，非逻辑）；②③ 探索型 high 档「已出场遭遇/天」实测 1.862 / 1.720，低于验收线 2.0~2.8。
- 与状态机推进无关的结论：`zero_pct` 大幅下降（high 39.5%→4.5%）、三档梯度（low 0.79→medium 1.34→high 1.86）、停留型日上限（0.91/1.70/2.34 均 ≤ cap）、撤销记账生效（2295 次撤销、账实相符）全部 PASS —— 证明 1000 日仿真确实推进 `char_until` / idle / 记账状态，且撤销回滚正确。
- 附：同命令以 `--days 3000` 的既有默认档（medium/low/high 日均 1.0/1.9/2.8 区间、roam_ratio、场景梯度）此前在 v1.2 全绿（见 `v1_2_phase3_codex_report.md`）；本次 1000 日口径下 2 项探索型 high 越线属验收线标定问题，v1.3 需在 §4 多随机种子底线中复核该阈值。

## 6. 进入重构判定

**READY。** 五项核验全部完成：

- 原生 `power_tier` 字段**已实锤**（键名/类型/值域/67 人分布完整，见 §1），`world.gd` 读取逻辑可据此直接落地，无需猜字段名；
- 69 角色核对完成（配置 69 = 运行 67 + 2 禁用），`enabled`/`禁足` 现状明确；
- 权重相乘链确认单点乘法、无分支覆盖，`secluded_traveler_mult` 可安全接入；
- 两处私密空间判定现役结论明确（幽幽子私室 = indoor / other_private / 房主 `char_yuyuko_th07`；`thwiki_aqshouse` = outdoor / public / 无房主，需 `residents` 补位），并捕捉到 `char_akyuu.bind_node = hieda_residence` 这一 v1.3 关键事实；
- `card_tester.py --selftest` 的 1000 日仿真确为状态推进（`char_until` / idle / 记账 / 撤销回滚），非无状态重复抽签；2 项探索型 high 越线为验收线标定项，非状态机缺陷。

未发现任何现役 `power_tier` 字段缺口，`SPEC_v1_3.md` 的 `T0-1` 前置条件满足，可进入 v1.3 重构（先写 R1/R2 失败复现单测）。

## 7. Gate 0.1 补查（2026-12-14）

- 方式：Godot 4.7.2 控制台版 `--headless`，游戏 EXE V1.2.4 + 现役合并 MOD 包；独立临时 `user://`，只读取 `CardDB` / `GameState` / `world.gd` / `indoor_spots_v1_1.gd` / `SuzunaanUI.gd`；未修改任何游戏/MOD 源码，未读写真实存档。
- 证据：`research/_local_refs/gate01_probe_20261214/`（`gate01_probe.gd`、`gate01_probe.json`、`engine_probe.gd`、`engine_probe_result.txt`、`card_tester_selftest.log`）。

### 7.1 第 48 号节点 `hieda_residence` 实机探测

`CardDB.locations` 运行时存在 `hieda_residence`：`card_id = loc_hieda_residence`、`card_type = location`、`connected_nodes = ["human_village"]`、`display_name = 稗田邸`。

运行时 `GameState.get_valid_sub_spots_for_node("hieda_residence")` 的**完整返回为 `["主区域"]`（仅 1 项）**。场地卡 `sub_areas_and_routing` 里另有 2 个卡面标签（`main_hall` → `正堂书阁与庭院`，`akyuu_bedroom` → `稗田邸·阿求的卧室`），但它们没有进入 `valid_sub_spots`。`SuzunaanUI` 的 `ROOM_AKYUU` 常量确实指向 `稗田邸·阿求的卧室`，且 `valid_sub_spots_has_room = false`；实际进入卧室由 `SuzunaanUI._suzu_enter_sub_spot()` 直接 `gs.set("current_sub_spot", ROOM_AKYUU)`（`SuzunaanUI.gd:1450`），并在 `apply_turn_result` 前对 `update_sub_spot_to` 做同义字符串拦截（`SuzunaanUI.gd:1260-1261`）。

现役 `world.gd` / `indoor_spots_v1_1.gd` 实测（`world.sample()` 与直接静态函数结果一致）：

| 子地点 | 运行时来源 | `indoor_state` | `scene_type` | `room_owner_id` |
| :--- | :--- | :---: | :---: | :---: |
| `主区域`（以及 `current_sub_spot = ""` 的等价主区域） | `valid_sub_spots` / 换图后空串 | **outdoor** | **public** | `""` |
| `正堂书阁与庭院` | `sub_areas_and_routing.main_hall` 卡面标签；不在 `valid_sub_spots` | **unknown** | **public** | `""` |
| `稗田邸·阿求的卧室` | `sub_areas_and_routing.akyuu_bedroom` / `SuzunaanUI.ROOM_AKYUU`；UI 直接 `set("current_sub_spot")` | **indoor** | **other_private** | `""` |

关键点：`world.gd:7-14` 的 `ROOM_OWNERS` 没有 `稗田邸·阿求的卧室` 这个键，故该卧室虽被 `PRIVATE_KEYWORDS` 的“卧室”命中为 `other_private`，但 `room_owner_id` 仍为空；v1.3 若只凭 `s.room_owner_id` 识别“房主私室”，这间卧室不会进入 owner 锚点分支。

`char_akyuu` 的运行时绑定不是固定值：

- `CardDB.characters["char_akyuu"].bind_nodes = ["hieda_residence", "suzunaan"]`，`sub_location = "稗田邸 / 铃奈庵"`。
- `SuzunaanUI._suzu_sync_akyuu_bind_node()`（`SuzunaanUI.gd:777-797`）按 `time_mins` 动态同步：`540/600/720/1080`（09:00/10:00/12:00/18:00）→ `suzunaan`；`0/480/1081/1320`（00:00/08:00/18:01/22:00）→ `hieda_residence`。因此 Gate 0 §2 记录的 `char_akyuu.bind_node = hieda_residence` 只对应非白昼时段快照，不能当作固定绑定。

`thwiki_aqshouse` 对照：运行时同样存在，`card_id = thwiki_atlas_loc_aqshouse`，`valid_sub_spots = ["主区域"]`，无 `sub_areas_and_routing`；`display_name` 与 `hieda_residence` 同为 `稗田邸`。但两者是不同 CardDB 卡（`loc_hieda_residence` vs `thwiki_atlas_loc_aqshouse`），`char_akyuu` 的 `bind_node`/`bind_nodes` 从未指向 `thwiki_aqshouse`；`SuzunaanUI.gd` 无 `thwiki_aqshouse` 引用；THWikiAtlas `atlas.json` 的 `pins.aqshouse.node` 与对应卡片只引用 `thwiki_aqshouse`，不引用 `hieda_residence`。结论：**无地图跳转/别名关联**；两者只是显示名相同的并列节点，且各自 `connected_nodes = ["human_village"]`。

### 7.2 `owner_circle` 与 v1.3 私室锚点接缝

现役代码位于 `mods/gensokyo_director/director_engine.gd`：

- `owner_circle()`：`271-296`。注释（:271）明确是「房主 close_to 名单 ∪ close_to 名单里有房主的人 ∪ 与房主同 bind_node 的居民」。其中：
  - `281-284`：房主单向 `close_to` 直接入圈；
  - `291-292`：角色单向 `close_to` 含房主也入圈；
  - `293-294`：`if not node.is_empty() and _s(p.get("bind_node")) == node: out[pid] = true`，同 `bind_node` 居民无条件是圈内人。
- `relation_of()`：`299-308`，`circle` 优先于 `known`（`306-307`）。
- `build_pool()`：`513` 调 `owner_circle`，`:560` 调 `relation_of`，`:563` 取 `scene_mult = float(mults[rel])`，`:589` 执行 `row.weight *= row.scene_mult`。
- `SCENES["other_private"]`（`:56`）：`circle = 1.0`，`known = 0.05`。

```gdscript
# director_engine.gd:271-296（节选）
for f: Variant in _list(op.get("close_to")):
    var fid := _s(f)
    if not fid.is_empty():
        out[fid] = true
var node := _s(op.get("bind_node"))
for key: Variant in people:
    var p := _dict(people[key])
    var pid := _s(key)
    if pid.is_empty():
        continue
    if owner in _list(p.get("close_to")):
        out[pid] = true
    if not node.is_empty() and _s(p.get("bind_node")) == node:
        out[pid] = true
out.erase(owner)
return out

# director_engine.gd:299-308（节选）
if circle.has(cid):
    return "circle"
return "known" if p.get("known", false) == true else "stranger"
```

`world.gd:233-236` 的 `people[cid].bind_node` 直接取自 `CardDB.characters[cid].bind_node`，因此红魔馆/白玉楼同馆居民与房主同 `bind_node` 是运行时事实，不是测试构造。

因此，现役 `other_private` 场景下，只要角色与 `room_owner_id` 同处一个 `bind_node`（例如红魔馆的 `char_koakuma_th06`、白玉楼的其他居民），即使不是房主双向 `close_to`，也会落 **`circle` → ×1.0**，而不是 `known` → ×0.05。Godot 实跑补充断言：`char_koakuma_th06`（同 `bind_node`、非双向）→ `circle` / 1.0；`char_reimu_th06`（异节点、`known=true`）→ `known` / 0.05（见 `engine_probe_result.txt`）。

**结论：Step 2 需要把 `owner_circle` 一并收口。** 只要现役 `build_pool` 仍通过 `owner_circle`/`relation_of` 计算 `scene_mult`，就应把 `owner_circle` 改成「仅 `room_owner_id` 与角色双向 `close_to`」的交集，并删除 `293-294` 的同 `bind_node` 分支；否则旧 `circle` 会把同宅居民和单向 `close_to` 继续按 ×1.0 放进私室，和 `known` 的 ×0.05 相差 20 倍，v1.3 的“仅认房主本人”锚点会在权重层被绕开。同步需要更新 `tools/gensokyo_director_card_tester.py:843-864` 的 `owner_circle` 镜像及 `:2525-2532` 的 selftest 期望，否则测试会把旧的“双向 ∪ 同 bind_node”口径锁死。若 Step 2 废弃 `owner_circle` 改用新的 `presence_of` 权重表，此项才可另论。

### 7.3 `card_tester.py --selftest` 带真实 `--taste-db` 重跑

实际命令（工作目录为项目根，路径均为相对路径，已脱敏）：

```text
python tools/gensokyo_director_card_tester.py \
  --events research/gensokyo_director_events_v1.1_public.json \
  --chars research/gensokyo_director_characters_v1.1_public.json \
  --engine mods/gensokyo_director/director_engine.gd \
  --store mods/gensokyo_director/store.gd \
  --taste-db mods/gensokyo_director/taste_fallback_db.gd \
  --selftest --days 1000
```

完整 PASS/FAIL 汇总（原始输出见 `research/_local_refs/gate01_probe_20261214/card_tester_selftest.log`）：

- 运行级前置：`[通过]` 3 项（`director_engine.gd` 常量一致、`store.gd` 常量一致、白名单/650 字预算/空占位符残句通过）；角色 37/37、事件卡 22/22；内置自测 `[OK]` 26/26。
- 硬指标 1–10 合计：**117 PASS / 2 FAIL（119 项）**。

| 检查块 | PASS | FAIL |
| :--- | ---: | ---: |
| 硬指标 1 | 11 | 0 |
| 硬指标 2 | 8 | 0 |
| 硬指标 3 | 14 | 0 |
| 硬指标 4 | 28 | 0 |
| 硬指标 5 | 4 | 0 |
| 硬指标 6 | 5 | 0 |
| 硬指标 7 | 1 | 0 |
| 硬指标 8 | 21 | 0 |
| 硬指标 9（口味桥接） | 11 | 0 |
| 硬指标 10 | 14 | **2** |
| **合计** | **117** | **2** |

真实 FAIL 列表（仅 2 项，均为探索型 high 档验收线）：

1. `探索型（移动 50% · 拥挤 10%） high 已出场遭遇/天 2~2.8` → `1.862（现状 0.766）`
2. `探索型（移动 50% · 拥挤 15%） high 已出场遭遇/天 2~2.8` → `1.720（现状 0.729）`

与 Gate 0 §5.2 的 106/109（3 FAIL）对照：补齐 `--taste-db` 后第 9 组由“缺参 FAIL”变为 11 项全 PASS，检查总数 109→119，**假红消失**；剩余 2 项即现役基线的真实 FAIL 列表，和 Gate 0 已记录的两项探索型 high 越线完全相同，无新增 FAIL，状态机与记账类断言仍全 PASS。

### 7.4 三项补查结论

1. `hieda_residence` 运行时 `valid_sub_spots` 只有 `主区域`；卡面声明的 `正堂书阁与庭院` 为 `unknown/public/""`，`稗田邸·阿求的卧室` 为 `indoor/other_private/""`（`ROOM_OWNERS` 未收录，故无房主）；卧室只能靠 `SuzunaanUI` 直接设置 `current_sub_spot` 进入。`char_akyuu.bind_node` 在 `suzunaan` / `hieda_residence` 间按 09:00–18:00 动态切换，`thwiki_aqshouse` 与两者无跳转/别名关联。
2. 现役 `owner_circle` 对同 `bind_node` 且非双向 `close_to` 的角色判 `circle` ×1.0（`director_engine.gd:293-294` + `:56`）；Step 2 若继续使用该权重链，需要把 `owner_circle` 收口为仅房主双向 `close_to`，否则会放宽私室通道。
3. 带真实 `--taste-db` 重跑为 117/119 PASS，真实 FAIL 仅 2 项探索型 high 验收线（1.862 / 1.720），缺参假红已消除。