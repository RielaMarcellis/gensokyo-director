# gensokyo-director v1.5 Stage 1 本机只读增量探针报告

status: OK

- 输入校验状态：OK（输入清单内仓内文件、参考目录、存档样本与宿主用户数据 `%APPDATA%\Godot\app_userdata\幻想乡沙盒\<save_slot>` 与 `logs\` 全部存在且可读；未触发 BLOCKED）。
- 隐私自查声明：本文件不含盘符绝对路径与本机用户名，不含任何凭据、密钥或令牌，不含任何存档剧情对话原文、新闻正文、事件描述、角色台词或日记原文；长字符串一律以 `len=N` 替代；存档与日志仅给键名、JSON 类型、长度、计数、枚举值、`cid` 与诊断数字/布尔。
- 约束声明：全程未修改任何源码、配置、存档、日志；唯一写出文件为本报告。未启动游戏实机。

## 结论总表

| 探针 | 一句话实锤结论 | 三态标注 |
|---|---|---|
| A `CardDB.locations` / 新地图推断 | `CardDB.locations` 为 `Dictionary`（`node_id → Dictionary`），条目含 `card_id/name/card_type/connected_nodes/sub_areas_and_routing`；参考 MOD 由 `locations.keys()` 动态枚举、无硬编码回退；角色卡存在 `bind_node`（str）与 `bind_nodes`（Array，多节点）；本仓导演只读 `characters` 的 `bind_node`，**不读 `locations`、不读 `known_locations`** | `已验证可用`（locations 类型/读取法/字段）；`未验证`（新地图自动归属推断在无真机下无宿主规则）；`确认不存在`（`CardDB.locations` 在 `game_state.strings.txt` 与 game_state 存档内；本仓对 `CardDB.get("locations")`/`known_locations` 的引用） |
| B `PT-202` 读档静默期 | 代码级根因链闭合：读档识别 → `_adopt_loaded` → `Store.trim`（只裁“晚于”读档时刻的戳）→ 保留账本末条 `idle_base=0` → `idle_count` 低于 `PACE[frequency].idle`（medium=5 / low=8）→ `cooldown`；同地点首回合另触发 `track_b_buffer`；另有两类回档漏清（同刻仅按 `hist_len` 断定未来、换地点读档不计 reload 而不 trim），叠加读档前合法旧冷却（`CHAR_COOLDOWN=180` 分钟） | `已验证可用`（代码路径与行号）；`未验证`（2026-12-16/17 两次实机各命中哪一支，因导演日志不在允许读范围） |
| C 6 组存档字段 Schema | 6 组字段在 4 份真实存档中**全部存在**且类型稳定（无 null）；空容器为 `{}`/`[]`；`daily_roam_plan` **不在 GameState 存档内**（仅运行期 ScheduleManager 字段），同义的 `roam_plan` 在 gs 存档内且有两版行 schema | `已验证可用`（存在性/类型/顶层结构）；`未验证`（G3 两表、G4 全组、`commissions`、`suppressed_news_topics` 在 4 份样本中均为空，元素内层结构未观测到） |
| D `PT-201` 拒收日志 | `logs\` 共 5 个 Godot 日志（1 份 `godot.log` + 4 份轮转），检索 `arrival_unconfirmed`、`sm_has`、`sm_tbl`、`gs_has`、`gs_tbl`、`track_b_buffer`、`cooldown`、`cleanup`、`skip`、`presented` 全部 0 命中；导演诊断日志实际写在 `user://mods/gensokyo_director_debug.log`（允许范围外）→ 2026-12-18 00:00–01:40 的拒收诊断行 `日志已被轮转/未找到`（在允许日志内） | `未验证`（拒收日志特征）；`已验证可用`（允许日志内无诊断行、导演日志路径与写入点）；`确认不存在`（允许 `logs\` 内的导演诊断行） |

---

## §1 探针 A：`CardDB.locations` 动态读取与新地图推断

### 1.1 检索命中总览

- `game_state.strings.txt`：无 `CardDB`；`active_portraits` 在 :3572，`sick_npcs` 在 :3596，`grudge_npcs` 在 :3611，`bind_node` 在 :3808，`scene_presence_overrides` 在 :3483；**无 `locations` / `bind_nodes` / `known_locations` 字段**（`locations` 属 CardDB 节点，不属 GameState，属正常的 `确认不存在于 game_state.strings.txt`）。
- 本仓 `mods/`（排除 json）：`CardDB` 只用于 `/root/CardDB` 的 `characters`/显示名（`GensokyoDirector.gd`:275,652,853；`world.gd`:269 注释；`director_engine.gd:1165` 的 `locations` 是卡面 `when.locations` 条件字段，不是 CardDB）；**`CardDB.get("locations")` 与 `known_locations` 在本仓 0 引用**（`确认不存在`）。
- 参考 MOD：`gm_place.gd`（小帮手）与 `incident_ui.gd`（动态异变录）均动态读 `cd.get("locations")`。

### 1.2 `CardDB.locations` 真实类型与条目结构

| 项目 | 证据 | 结论 |
|---|---|---|
| 容器类型 | `research/_local_refs/mods-src/多用途车万小帮手_v1.3.0_纯净脱钩版/mods/gm/gm_place.gd`:114-116（`cd.get("locations")` 判 `Dictionary`、`has(nid)`、元素判 `Dictionary`） | `Dictionary`：`node_id(str) → Dictionary` |
| 条目字段 | `research/_local_refs/mods-src/创作接口更新_幻想乡动态异变录MOD_v0.4测试版/mods/incident_ui.gd`:938-940 读 `CardDB.locations[nid].name`；`research/_local_refs/gate01_probe_20261214/gate01_probe.gd`:44-60,146-147 真机探针读 `card_id/name/card_type/connected_nodes/sub_areas_and_routing(Dictionary)`；`gm_place.gd`:10-34 还读子场景/路由 | 条目键至少：`card_id(str)`、`name(str)`、`card_type(str)`、`connected_nodes(Array)`、`sub_areas_and_routing(Dictionary)`；`gate01_probe.json` 实测 `hieda_residence`→`card_id=loc_hieda_residence`、`thwiki_aqshouse`→`card_id=thwiki_atlas_loc_aqshouse`，`connected_nodes=['human_village']`（两者 card_id 互异，不能假设 node_id==card_id） |
| 动态读取模式 | `gm_place.gd`:134-147：优先按内置 `NODE_ORDER`（:14 起 17 个 node_id）过滤 `locations` 中存在者；若一个都没命中则回退为 `locations.keys()` 全量；`incident_ui.gd`:938 直接遍历 `CardDB.locations.keys()` | 参考 MOD 采用“CardDB 实际 keys 为准、内置顺序只做排序偏好”的模式；道具/异变卡若限定 17 节点会把第三方新地图整体漏掉（仅在 `NODE_ORDER` 全部失配时才回退） |
| 本仓现状 | `world.gd`:252-299 以 `db.characters` 为全集；无 locations 遍历 | 新地图 node_id 的“识别”可走 `CardDB.locations.keys()`（参考已验证），但导演未接入（`确认不存在`） |

### 1.3 角色卡可用于归属推断的字段

| 字段 | 证据 | 结论 |
|---|---|---|
| `bind_node`（str） | `game_state.strings.txt`:3808（角色卡字段模板块含 `bind_node`）；`gate01_probe.gd`:146 `card.get("bind_node","")`；`world.gd`:288,297 读 `CardDB.characters[cid].bind_node`；`director_engine.gd`:477-488（`bind_node==当前节点` 判 local）；`research/v1_3_power_tiers.json` 的 `bind_nodes` 映射里 67 个 cid 各 1 个 node | `已验证可用`（导演唯一消费的角色归属字段） |
| `bind_nodes`（Array） | `gate01_probe.gd`:147 `card.get("bind_nodes",[])`；`gate01_probe.json` 的 `char_akyuu` 实测 `bind_nodes=['hieda_residence','suzunaan']`，而 `initial_bind_node='hieda_residence'`，`time_tests` 显示昼夜/时段动态切换 | `已验证可用`（字段存在、可多值、与时刻相关）；本仓 0 引用（`确认不存在于本仓消费路径`） |
| 归属推断宿主规则 | 无 `ScheduleManager` 源码（`core-src` 仅 `.gdc`+字符串表）；`CardDB.locations` 的 `sub_areas_and_routing` 内部值结构仅探针转储键名/标签，无路由判定逻辑源码 | `未验证`（用 `bind_nodes`/`locations.connected_nodes`/`sub_areas_and_routing` 自动推断“新地图归属/可到达”的规则在无真机下不可确证；只能做到“枚举新 node_id + 读已存在的 bind_node/bind_nodes”） |

---

## §2 探针 B：`PT-202` 读档静默期根因追踪

### 2.1 完整调用链（精确行号）

1. 每回合世界采样：`world.gd:131-140` 生成时钟戳（`day/mins/total`，`total = day*1440 + mins`）；`world.gd:113-125` `identity()` 生成 `world_key = md5([player_name, played_canon_id, character_bio])`（换主角/小传 → 换账本槽）；`world.gd:142-173` `sample` 带 `hist = recent_history.size()`（按地点）。
2. 读档/换世界/回档识别：`GensokyoDirector.gd:440-484` `_observe`：
   - `:442-457` `world_key` 变更（新档/换主角）→ `_adopt_loaded(..., first and returning)`；
   - `:461-463` `moved = move_signal or s.location != _last.location`；重载判据 = `s.total < _last.total`（绝对时刻倒退）**或** `not moved and (history_discontinuity(_last,s) or _tables_replaced(previous_tables,_bound_tables))`；命中 → `:464-470` 清 `_departure/_offered/_pending_pick`、调 `_adopt_loaded(s, previous_tables, true)`；
   - `:471-474` 否则若 `moved or s.spot != _last.spot` → `_release_all("move")`，**不 trim**；
   - `:475-478` 原地且 presence 表被外部清掉 → `_release(cid,"schedule_ended")`。
3. 读档接管：`GensokyoDirector.gd:319-356` `_adopt_loaded`：`:322-323` 擦除导演自己持有的 presence 覆盖；`:324` `_store.trim(bucket, s.total, s.hist)`；`:325` `_store.migrate_clock(bucket, s, frequency)`；`:334-342` 由未离场且非 pending 记录恢复 visitors/绑定；`:343-352` 对 pending（`:346-348`）与 `_pending_pick` 标 `silent`，随后对每个 visitor 调 `_release(cid,"load", ...)`。
4. 离场/清理：`GensokyoDirector.gd:287-308` `_release`：未在 PB 送达过的访客且 `why != "button"` → `Store.void_pending` 撤销整条（`:294-301`）；否则 `Store.close_visit` 只写 `left`；`:308` 写日志 `cleanup <why>`（`load` 即来自此处）。
5. 账本裁剪：`store.gd:991-1072` `trim`：`_future(stamp,total,hist)` 定义在 `:961-965`：`total_mins > total` 或（`total_mins == total` 且 `hist_len > hist`）；裁掉：`visited_nodes` 未来条目（:994-998）、`opening_ticks` 未来条目（:999-1007）、`records` 中 `_future(r)` 的未来记录（:1010-1020），并对留下的每条记录逐一裁掉 `left/opened/agenda_used/rumor_used/taste_used/migration` 与 `idle_ticks` 中未来戳（:1021-1035）；同步裁 `card_triggers`/`consumed_hooks`（:1037-1056）与 `track_b_miss`（:1057-1067）；有变化即 `_rebuild(s)` + 日志 `trim_future`（:1068-1072）。
6. 账本重建：`store.gd:926-959` `_rebuild`：从剩余 `records` 重算 `card_until/char_until/remote_until`（各取 `max(record.total_mins 或 record.char_until/ remote_until)`，:930-945）、`recent_cast`、`next_eligible_total_mins`，并校验永久账本/`track_b_miss`（:946-959）。
7. 时钟迁移：`store.gd:1177-1187` `migrate_clock`：仅当末条 record 无 `idle_base/idle_turns` 且 `int(r.day)==stamp.day` 时写 `r.idle_base = idle_count(...)`、`r.migration=_stamp(stamp)`；而 `record()`（`:1273-1306`）恒写入 `idle_base=Rules.idle_next(idle,"triggered")`（`director_engine.gd:168-176` → **0**）与 `idle_ticks=[]`，故**新格式记录永远跳过迁移**。
8. 空闲计数：`store.gd:1148-1168` `idle_count`：
   - `records` 空或末条 `day != day`（新的一天）→ `NEW_DAY_IDLE=5` + `opening_ticks[day]` 条数；仅当末条 `left.total_mins/1440 == day` 时 base=0（:1149-1156）；
   - 同一天 → 末条有 `idle_base` 时 = `idle_base + idle_ticks.size()`（:1157-1159）→ 刚触发过的末条为 `0 + N`。
9. 门禁：`director_engine.gd:133-159` `pace_limits/pace_block_cfg`：`idle_turns < lim.idle` → `"cooldown"`；`:150-159` 及 `set_idle`（`store.gd`:1189-1209 类 `tick_idle`）。`store.gd`:17 `PACE={"low":[8,1],"medium":[5,2],"high":[3,3]}`（idle, 每日上限），`:18 NEW_DAY_IDLE=5`，`:19 CHAR_COOLDOWN=180`，`:20 W_FLOOR=40`。
10. B 类（同地点首次）缓冲：`director_engine.gd:1112-1113`：`loc == last_loc and idle + 1 < tb.min_global_idle(默认 2, store.gd:65)` → `reason="track_b_buffer"`（即 `idle==0` 且与末条同地点时封锁；`idle_left` 在抽签后被消费）。

### 2.2 `PT-202` 静默期的确切代码路径

读档（含 SL 回档）后出现“连续 buffer/cooldown”是由下列**叠加**产生：

1. **读档把 `idle` 留在 0/小值**：`_adopt_loaded` 只在放掉未来记录后调用 `migrate_clock`（`GensokyoDirector.gd:324-325`），但 `record()` 写入的 `idle_base=0` 使迁移直接 return（`store.gd:1181`）；`idle_count` 取末条 `idle_base + idle_ticks.size()`（`store.gd:1157-1159`）。若载入的旧档末条刚触发过（常见：自动存/手动存就在事件后），`idle≈0`；`pace_block_cfg` 要求 `idle >= 5`（medium，`store.gd:17`；`director_engine.gd:150-153`）→ **读档后固定吃 5 回合 `cooldown`（low 档 8、high 档 3）**，若载入的是前一天的档则基线为 `NEW_DAY_IDLE=5 + opening_ticks`，同样至少 5 回合。这对应 PT-202“近 15 分钟无事件”（5 回合）。
2. **同地点首回合额外 buffer**：回档到与末条记录同地点时 `idle=0` → `director_engine.gd:1112-1113` 命中 `track_b_buffer`，再浪费一回合概率。
3. **回档裁剪漏清跨档冷却（漏洞 1：同刻仅按 `hist_len` 判未来）**：`_future`（`store.gd:961-965`）在 `total_mins == total` 时只用 `hist_len > hist` 判定；`hist_len` 是按地点各自计数的 `recent_history` 条数（`world.gd:142-173`；`store.gd:964` 注释自认“换地点后会变短，只能在同一分钟内当作回档证据”）。当旧档与当前运行在**同一分钟**、且未来记录位于**另一地点**（其 `hist_len` 不大于读档地点的 `hist`）时，该未来记录不会被裁，其 `char_until/card_until/remote_until` 经 `_rebuild` 保留（`store.gd:935,937,945`），其 `left` 也不清 → 旧档被“未来冷却”污染；反之同一分钟同地点但 `recent_history` 长度相同而内容不同（如删改最后一条）则无法识别，裁剪不生效。`hist_len` 非单调/按地点也意味着记录跨地点后 `hist_len` 比较失去判别力。
4. **回档裁剪漏清跨档冷却（漏洞 2：换地点读档不算 reload）**：`_observe` 的 `:463` 把 `s.total < _last.total` 作为唯一无条件的回档判据；若旧档与当前 `total` 相同或更大且 `location` 不同（`moved=true`），则落入 `:471-474` 的 `move` 分支——`_adopt_loaded/trim` 完全不跑，只有 `_release_all("move")` 关闭在场访客，账本里“未来”的 `char_until/card_until/remote_until/idle` 原样留下 → 跨档冷却残留在下一次 `pick` 生效。
5. **合法的“旧档自身仍在冷却”不是漏洞**：`trim` 只删除 `_future` 的戳，旧档中 `< total` 的触发记录会保留，其 `char_until = r.total_mins + CHAR_COOLDOWN(180)`（`store.gd:1303`，:1289-1294 `card_until`）在 `total` 未到 `char_until` 前仍封锁该角色（`director_engine.gd` 选人处以 `char_until` 过滤；`store.gd:937` 重建 `s.char_until`）。当玩家回档到“刚触发后的 15 分钟前”并且该角色/卡冷却未到点时，`cooldown` 是旧档本身状态；但**距离**能用 `PACE` 的 5 回合 `idle` 门禁叠加放大为长静默。
6. **`track_b_miss` 连击状态**随 `trim` 回退（`store.gd:1057-1067,970-976`）：仅当 miss 戳 `_future` 才清零/恢复 `prev_track_b_miss`；同刻 `hist_len` 相等的漏判同样会让保底连击状态跨档残留（连空后更易 `skip`，进一步拉长静默）。
7. **`world_key` 变则换桶**：`world.gd:113-125` 的 key 含 `player_name/played_canon_id/character_bio`；读档到不同小传（或改名）不是 reload，而是新桶（`GensokyoDirector.gd:442-452`），旧桶冷却不会带入也不会清除（新桶冷启动 → `_adopt_loaded` 无旧记录，`idle_count` 走 `NEW_DAY_IDLE=5`）——这是另一种 5 回合静默来源。

### 2.3 对本仓 `v1.4` 的漏洞定性

- `last_stamp`/`hist_len`/`slots` 回退并非完全缺失：`_observe` 的 `s.total < _last.total` + `trim` 的 `_future` 覆盖了“回档到严格更早时刻”的主路径（`GensokyoDirector.gd:463`、`store.gd:961-965`）。
- 漏洞在边界：**同分钟**（`total_mins == total`）用 `hist_len` 单一 tie-break（按地点/条数，不比较内容、不比较其他键）、**同分钟换地点被当 move 不 trim**、**`idle_base=0` 记录跳过迁移**、以及**合法旧冷却与 5 回合 idle 门禁叠加**。另外 `_observe` 仅凭 `not moved` 才查 `history_discontinuity/tables_replaced`，若读档恰好改变位置（很常见）且时刻未倒退，则完全走 move 分支。
- 实机二次确认需读导演日志 `user://mods/gensokyo_director_debug.log`（`store.gd`:8,287,299；`GensokyoDirector.gd:308` `cleanup load`；`store.gd:1071` `trim_future`；`store.gd:1429-1440` `log_turn` 带 `arrival`）；该路径不在本次可读清单内 → 两次实机各命中哪条支路本次 `未验证`。

---

## §3 探针 C：真实多日存档 6 组原生接口 Schema

样本：`research/_local_save_samples/sample_{latest,mid,earlier}.json` 与 `%APPDATA%\Godot\app_userdata\幻想乡沙盒\<save_slot>`（下称 latest/mid/earlier/live）。4 份均为 154 个顶层键的 GameState 扁平 JSON；下列 6 组字段**全部存在**、**无 null**（除特别标注），以下给“类型/长度/计数”，长字符串不摘录。

### G1 文文新闻

| 字段 | latest | mid | earlier | live | 类型/说明 |
|---|---|---|---|---|---|
| `bunbunmaru_issue_num` | 6 | 6 | 6 | 9 | int |
| `bunbunmaru_last_day` | 3 | 3 | 3 | 6 | int |
| `bunbunmaru_headline` | len=47 | len=47 | len=47 | len=76 | str |
| `bunbunmaru_body` | len=170 | len=170 | len=170 | len=213 | str |
| `bunbunmaru_bounty` | len=45 | len=45 | len=45 | len=51 | str |
| `suppressed_news_topics` | len=0 | len=0 | len=0 | len=0 | Array[str?]（4 份全空，元素类型 `未验证`） |

### G2 告示栏与委托

| 字段 | latest | mid | earlier | live | 类型/说明 |
|---|---|---|---|---|---|
| `village_board_day` | 4 | 4 | 4 | 4 | int |
| `village_board_quests` | len=3 | len=3 | len=3 | len=3 | Array[Dictionary]，元素键固定 5 个：`accepted(bool)`, `hook(str)`, `id(str)`, `reward(str)`, `title(str)`（未输出内容；`title/reward/hook` 的具体值不摘录） |
| `commissions` | {} len=0 | {} len=0 | {} len=0 | {} len=0 | Dictionary（4 份全空，内层 schema `未验证`） |

### G3 宴会倒计时

| 字段 | latest | mid | earlier | live | 类型/说明 |
|---|---|---|---|---|---|
| `next_sdm_banquet_day` | 5 | 5 | 5 | 13 | int |
| `next_shrine_banquet_day` | 8 | 8 | 8 | 8 | int |
| `player_banquet` | {} len=0 | {} len=0 | {} len=0 | {} len=0 | Dictionary（全空，内层 `未验证`） |
| `spouse_banquet_notices` | {} len=0 | {} len=0 | {} len=0 | {} len=0 | Dictionary（全空，内层 `未验证`） |

### G4 爽约/嫉妒/信物

| 字段 | latest | mid | earlier | live | 类型/说明 |
|---|---|---|---|---|---|
| `stood_up_records` | {} len=0 | {} len=0 | {} len=0 | {} len=0 | Dictionary（全空，内层 `未验证`） |
| `jealousy` | {} len=0 | {} len=0 | {} len=0 | {} len=0 | Dictionary（全空，内层 `未验证`） |
| `cheating_suspicion` | 0 | 0 | 0 | 0 | int（全部 0） |
| `char_gifted_keepsakes` | {} len=0 | {} len=0 | {} len=0 | {} len=0 | Dictionary（全空，内层 `未验证`） |

### G5 物品/醉酒/体力

| 字段 | latest | mid | earlier | live | 类型/说明 |
|---|---|---|---|---|---|
| `pocket_items` | len=4 | len=4 | len=4 | len=8 | Dictionary[item_id(str) → number]，值在 JSON 中为 float/int 混合（计数型数值） |
| `key_items` | len=1 | len=1 | len=1 | len=2 | Dictionary[str → number(float/int)] |
| `max_pocket_size` | 5 | 5 | 5 | 15 | int（live 为 15，前 3 份为 5：随进度/升级变化） |
| `drunk_level` | 0 | 0 | 0 | 0 | int（全部 0） |
| `stamina` | 116 | 118 | 128 | 98 | int |

### G6 天气/子地点/到访/巡游

| 字段 | latest | mid | earlier | live | 类型/说明 |
|---|---|---|---|---|---|
| `current_weather` | len=6 | len=6 | len=6 | len=4 | str（枚举值原文不摘录） |
| `current_node` | len=25 | len=25 | len=7 | len=14 | str（node_id） |
| `current_sub_spot` | len=0 | len=0 | len=7 | len=6 | str（可为空串） |
| `node_visit_counts` | len=1 | len=1 | len=0 | len=6 | Dictionary[node_id(str) → number(float/int)]；live 键为 6 个 node_id |
| `daily_roam_plan` | **MISSING** | **MISSING** | **MISSING** | **MISSING** | **确认不存在于 GameState 存档**；它是运行期 ScheduleManager 字段（`world.gd`:106,477 `sm.get("daily_roam_plan")`），需读宿主内存而非存档 |
| `roam_plan` | len=11 | len=12 | len=12 | len=20 | Dictionary[cid(str) → Array[Dictionary]]；旧 3 份与 latest 行键 `start/end/node`（3 键）；live 行键 `concluded/end/mvc_day/node/reason/start/sub_spot/suzu_day`（8 键）→ **两版行 schema 并存**，读取应容忍缺键 |

### C 小结与未验证点

- 6 组全部为 GameState 持久化字段（`daily_roam_plan` 除外，运行期字段）；类型稳定：标量以 int/str 为主，集合以 Dictionary/Array 为主，数值可能 float 序列化。
- `未验证`：`suppressed_news_topics` 元素类型；`commissions/player_banquet/spouse_banquet_notices/stood_up_records/jealousy/char_gifted_keepsakes` 的**内层条目结构**（4 份样本均空）；`daily_roam_plan` 运行时结构（无实机、SourceMap 不在允许范围）。

---

## §4 探针 D：`PT-201` 博丽神社连拒 7 人日志特征与假说

### 4.1 允许日志盘点与检索结果

- `%APPDATA%\Godot\app_userdata\幻想乡沙盒\logs\` 共 5 个文件：`godot.log`(150833 B，mtime 2026-12-18 01:34:55) 与 `godot2026-12-17T13.01.55.log`(53753)、`T15.06.35`(83887)、`T19.31.02`(68203)、`T22.25.29`(27144)；均为 GBK 编码 Godot 引擎日志。
- 检索（GBK 解码）：`arrival_unconfirmed`、`sm_has`、`sm_tbl`、`gs_has`、`gs_tbl`、`track_b_buffer`、`cooldown`、`cleanup`、`skip`、`presented` 命中数均为 **0**；`GensokyoDirector` 仅 `godot.log:74` 出现 1 次（非诊断结构行）。
- 原因（已验证）：导演诊断日志写在 `user://mods/gensokyo_director_debug.log`（`store.gd`:8 `LOGFILE`、`:287` `directory="user://mods"`、`:299-302` 定位），`GensokyoDirector.gd:308` 写 `cleanup`，`store.gd:1429-1440` `log_turn` 写 `arrival`（含 `ret/sm_tbl/sm_has/sm_n/gs_tbl/gs_has/gs_n/same_tbl`，见 `GensokyoDirector.gd:620-626`）。该目录不在本次允许读取的用户数据目标内，且 `logs\` 内无该文件 → 对允许日志的结论是 **`日志已被轮转/未找到`**，拒收 7 人的诊断字段对比 `未验证`。

### 4.2 已知事实（来自 `PLAYTEST_ISSUES.md` 与数据文件，非日志）

- 2026-12-18 凌晨 00:08–00:38 博丽神社连续 7 人被本体拒收（`sm_has=false`）：隐岐奈、蕾米、阿吽、荷取、莉莉白、琪露诺、紫；抽中灵梦返回 `sm_has=true`。另有 2026-12-16 22:01/22:07 在 ev_013/char_keine_th06 与 v14_react_fallback_grudge/char_th16_eternity 复现（`PLAYTEST_ISSUES.md`:16-19）。
- 角色 cid 映射：隐岐奈=`char_th16_okina`、蕾米=`char_remilia_th06`、阿吽=`char_th16_aunn`、荷取=`char_nitori_th09`、莉莉白=`char_lily_th07`、琪露诺=`char_cirno_th06`、紫=`char_yukari_th07`、灵梦=`char_reimu_th06`（`research/v1_3_power_tiers.json`）。
- 归属：灵梦 `bind_node=hakurei_shrine`；阿吽 `bind_node=hakurei_shrine`（7 人中**唯一**同节点者，但同样被拒）；其余 6 人 bind_node 分别为 th16_backdoor / scarlet_devil_mansion_interior / youkai_mountain / youkai_mountain / misty_lake / mayohiga。
- 已知相识态（day 6 live 存档 `met_characters`）：蕾米/琪露诺/紫/灵梦已相识，隐岐奈/阿吽/荷取/莉莉白未相识 → **相识度不是充分条件**（3 名已相识者仍被拒），但未相识仍可能是原因之一。

### 4.3 导演侧当前准入判定（已核对的代码，不作为根因）

- `director_engine.gd:442-507` `presence_of` Stage 1：enabled→played/companions/active_portraits/departed→can_arrive→reserved→char_until→bath_gender→ineligible→roaming/resting elsewhere→（总开关关时直接 local）→`bind_node==location` 或 node.residents 或（access=open 且 home_group 相同且 home_node.home_group==node.home_group）→roaming_here/room_owner→invited/inaccessible→tier/night→visitor_mode whitelist→traveler。**不调用 `get_npc_node(cid)` / 不核对角色当下日程是否真在当前节点**。
- `world.gd:456-494` `availability` 只滤：`sick`（`sm.is_char_sick` 或 `sm.sick_npcs[cid]>0`）、`departed`（`gs.is_recently_departed`）、`grudge`（`sm.grudge_npcs`）、`danmaku`（`gs.danmaku_state.opponent_id`）、`player_date`（`sm.daily_roam_plan` 行）。`sick_npcs` 在存档中是 GameState 字段（`game_state.strings.txt`:3596；样本 latest/mid/earlier 出现键 `char_reimu_th06` 计数>0、live 为空），`grudge_npcs` 在 :3611。
- `world.gd:252-299` `social` 不把 `known` 用于阻断抽签；`director_engine.gd:1309-1316` `is_character_eligible` 只看 `ineligible` 与异变黑幕。

### 4.4 最可疑拒收假说（按可疑度排序，均待 1 回合真机验证）

| # | 假说 | 支持证据 | 反证/弱点 | 状态 |
|---|---|---|---|---|
| H1 | 本体 `try_sync_npc_arrival` 要求角色“此刻日程真在当前节点/在可到场时段”（如夜间休憩、日常行程在别处），而导演 `presence_of` 只按 `bind_node`/access/tier 判 `local/traveler`，未查 `get_npc_node` | 参考小帮手 `meet_pool`（`gm_place.gd`:435-469）明确用 `sm.call("get_npc_node", cid) == nid` 判“谁此刻在目的地”；导演无此调用（`director_engine.gd`:444-507） | 阿吽 bind_node=博丽神社仍被拒 → 说明“同 bind_node”不够，进一步支持“看实际日程/状态”；但不排除阿吽另有状态 | 未验证 |
| H2 | 角色处于“刚离场/刚道别”冷却（本土 `recently_departed_until`），本体拒收 | 参考 `summon.gd`:178-198 明确“先清 `recently_departed_until[cid]` 否则原版当成刚走掉的人”；`world.gd`:460,467 有 `is_recently_departed` 过滤但依赖 `gs.has_method`（无则跳过） | 7 个不同角色连续都“刚道别”概率低；该字段不落盘（4 份存档均无 `recently_departed_until`），读档后通常为空 | 未验证 |
| H3 | 病/仇敌/占用等状态在导演读的宿主侧不可见（`sm.sick_npcs`/`sm.is_char_sick` 缺失或镜像不同），漏过滤后被本体拒 | `sick_npcs` 是 gs 持久化字段（存档存在、:3596）；导演读的是 `sm.get("sick_npcs")` 且 `sm` 无方法时静默放过（`world.gd`:458-466） | 若病患是显式 `sick_npcs[cid]>0` 且 sm 有镜像则会被滤掉；无实机无法确认宿主接口归属 | 未验证 |
| H4 | 相识/初见门槛：未相识者本体不许“到场” | 7 人中 4 人未相识（隐岐奈/阿吽/荷取/莉莉白）；灵梦已相识 | 蕾米/琪露诺/紫已相识仍被拒 → 非充分；仅能解释部分 | 未验证 |
| H5 | 场景立绘/舞台容量或占用（`active_portraits` 已满或同帧重入） | 参考 `summon.gd`:178-192 先算 `STAGE_CAP - occupied` 决定是否 promotion；导演有 crowd 限制但非同一门槛 | 连拒后灵梦仍成功（若灵梦为已驻场/本地可绕过容量则成立）；否则解释力弱 | 未验证 |
| H6 | 可达性/远距离（`connected_nodes` 路程、天气、子地点） | 6 名被拒者的 bind_node 多在远处（后户/红魔馆/妖怪山/雾湖/迷途之家），博丽神社 `connected_nodes=['human_village']` 等 | 阿吽就在博丽神社同节点；远距离假说不能解释阿吽 | 未验证 |

### 4.5 最小 1 回合真机探针实验清单（拆分各假说）

在同一回合并只改一个变量，记录调用前后 `gs.active_portraits`、`sm.scene_presence_overrides`、`gs.scene_presence_overrides`、`gs.sick_npcs`、`sm.sick_npcs`、`sm.grudge_npcs`、`gs.is_recently_departed(cid)`、`sm.daily_roam_plan[cid]`（当前时段行 `node/start/end`）、`sm.get_npc_node(cid)`（若存在）、`CardDB.characters[cid].bind_node/bind_nodes`、`CardDB.locations[current_node].access/visitor_mode/max_tier/allowed_visitors`：

1. **基线调用**：在博丽神社依次对 7 个 cid 调用本体 `try_sync_npc_arrival`（签名为未验证项，以游戏内实际调用/报错日志为准），记 `ret`、`sm_has`、`gs_has`、前后 presence 表 diff、`active_portraits` 是否新增；再对灵梦做对照。目标：复现 `sm_has=false×7 / true×1`。
2. **H1 验证**：不调本体，先读每个 cid 的 `sm.get_npc_node(cid)` / `daily_roam_plan` 当前行；把当前时间依次调到该角色在博丽神社的时间窗（白天）后重跑第 1 步；看 `sm_has` 是否转 true。若 `get_npc_node(cid)!='hakurei_shrine'` 且与 false 一致 → 实锤 H1。
3. **H2 验证**：对每个被拒 cid，先 `gs.set("recently_departed_until", {})` 或清该 cid 键（只动运行态），重跑第 1 步；若转 true → 实锤 H2。
4. **H3 验证**：检查 `sm.has_method("is_char_sick")`、`sm.get("sick_npcs")` 是否返回字典；把 `gs.sick_npcs` 与 `sm.sick_npcs` 同时置 0 后重跑；若转 true → 实锤 H3。
5. **H4 验证**：对未相识的 4 人（隐岐奈/阿吽/荷取/莉莉白）把 cid 加入 `gs.met_characters`（运行态）后重跑；若转 true → 相识门槛成立（与 H1/H2 正交）。
6. **H5 验证**：清空 `gs.active_portraits`（或仅保留主角/同行）后对 7 人重跑；若转 true → 容量/占用成立。
7. **组合验证**：对阿吽（同 bind_node 却被拒）单独做 2/3/4/5 组合，定位它与灵梦的差异项；对已相识的蕾米/琪露诺/紫只做 2/3/6，快速排除。

> 注：H1–H6 都可能被“本体夜间/室内/事件锁”统一解释，第 2 步调时间窗是为排除时刻因素；实验 1 的 7 人+灵梦一次同回合对照都能在 1 回合内完成（仅读+调用本体原函数+记录键名/布尔，不触碰存档文件）。
