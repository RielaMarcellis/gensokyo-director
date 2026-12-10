# 交付回执

| 日期 | 里程碑 | 状态 |
| :--- | :--- | :--- |
| 2026-12-10 | v1.0 内容补全与 v1.1 前置探针 | 待本人核验 |
| 2026-12-10 | Phase 3 · 盲审 5 项修复与成品 PCK | 已验收收口（v1.0，`68b5148`） |
| 2026-12-10 | Phase 3 · 前端接线、全量真测与成品 PCK | 待本人核验 |
| 2026-12-10 | Phase 3 · 后端接口与紧急清场 | 待本人核验 |
| 2026-12-10 | 第 1 轮实机回归 · 到场与读档边界 | 待本人核验 |
| 2026-12-09 | Phase 1 · 最小安全底盘 | 已过离线真测（检查点 `662bd8d`） |
| 2026-12-10 | Phase 2 · 单池引擎、双 JSON、千回合模拟与测试 PCK | 待本人核验 |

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
