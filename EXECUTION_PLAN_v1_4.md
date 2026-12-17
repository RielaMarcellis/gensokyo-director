# EXECUTION_PLAN_v1_4.md（gensokyo-director v1.4 双线施工与派单计划 · Stage 2）

- **依据定稿规格**：`SPEC_v1_4_ENGINE.md`（`v1.4-engine-r2`）+ `SPEC_v1_4_CONTENT_PACK.md`（`v1.4-content`）
- **基线版本**：`v1.3-unified-r4`（`commit:ce9b1c7`）
- **风险档位**：**L3 高危改动**（需过独立盲审 5 锁 + L3 五道硬门）
- **并发分工（按指南 v12.3 四档路由矩阵）**：
  - **主线 A（Tier 1A 硬核核心代码 + 无头单测 + `.pck` 打包）** → **本地 Codex**
  - **并行线 B（Tier 2A/2B/3 内容包迁移、191 张专属卡 + 算账/恶作剧包制作、校验与模拟拟合）** → **云端 Gemini**（与主线 A 文件边界物理隔离，合并零冲突）
  - **Stage 3 独立盲审（跨家族）** → **云端独立盲审子代理**（只收 SPEC + 固定快照 diff + 原始测试输出）

---

## 一、主线 A：v1.4 引擎改造切片（本地 Codex）

严格按切片单线程推进，所有参数阈值、枚举值与默认值**一律以 `SPEC_v1_4_ENGINE.md`（`v1.4-engine-r2`）为准**，每步自测绿灯后再进入下一步：

- **Step A1（存储、信箱读取与配置单一真源 · `store.gd`）**
  - 按 `SPEC_v1_4_ENGINE.md` 第 3.1、3.2、3.3 节扩展配置结构（`signature_enabled`、`custom_daily_cap`、`custom_idle_turns`、`reactive`、`track_b`）、`s.records` 可选字段（`track`、`location`、`hook_id`）、永不裁剪的 `card_triggers` 与 `consumed_hooks`，实现 `trim()` / `void_pending()` 原子同步、老存档平滑迁移及损坏字段 `pending` 熔断；新增 `user://mods/gensokyo_director_external_hooks.json` 安全只读解析（`schema_version` / `expires_day` / `hist_len` 校验与静默跳过）。
- **Step A2（内容校验与白名单收紧 · `director_content.gd`）**
  - 按 `SPEC_v1_4_ENGINE.md` 第 3.3 节实现 Track B 强校验、新增 `when.min_affection` / `max_affection` / `has_promise` / `hook_types` 与 `optional_co_present` / `required_co_present` 校验、收窄 `_valid_variants()` 至纯表现层白名单。
- **Step A3（三层漏斗抽签、离地再回刷新与双版本同框 · `director_engine.gd` & `GensokyoDirector.gd`）**
  - 按 `SPEC_v1_4_ENGINE.md` 第 3.1、3.3 节实现 `reactive` → `signature` → `ambient` 三层漏斗、Hook Bus 信号聚合与 `consumed_hooks` 销账、同卡每日 1 次、原地不刷新与离开 N 回合再回重激活、换图清缓冲、可选同框双版本切换与缺字段 `pending` 熔断；保持 `Rules.pace_block` 原签名兼容，严禁调用 `ForcePortraits`。
- **Step A4（Godot 4.7.2 无头黑盒验收 + `.pck` 打包 + `LOG.md` 回执）**
  - 跑通原 v1.3 全部回归用例 + 覆盖 `SPEC_v1_4_ENGINE.md` 第 5 节 **R1–R6** 的黑盒测试（0 失败）；构建未压缩裸 `.pck` 并附 SHA256 与三处隐私扫描结果（`privacy_hits = 0`）；将一页交付回执写入 `LOG.md`（本人批准栏填 `待本人核验`）。

---

## 二、并行线 B：191 张跑图专属卡 + 91 张日常平衡卡对齐（云端 Gemini）

与主线 A 并发推进，明确两条内容包边界，零触碰引擎 `.gd` 文件：
- **日常兜底池（Track A）**：沿用已调平的 91 张平衡日常卡，配合新解锁的 19 张高好感门槛卡与 7 张延迟卡（走 `min_affection` / `has_promise`）。
- **跑图专属池（Track B）与算账/恶作剧卡（Reactive）**：
  - **Step B1（校验模拟器升级 + 灵梦 12 卡基准包迁移）**：升级 `gensokyo_director_card_tester.py` 支持 `v1.4-engine-r2` 三层漏斗、离地 3 回合再回刷新、`optional_co_present` 与外部信箱夹具模拟；迁移 `reimu_track_b_benchmark_v1_4.json`。
  - **Step B2（分势力生成 67 角色 191 卡 + 因果算账/负好感恶作剧包）**：对照 `全67角色191张去重事件卡排列清单_v2_含原著防OOC对话.md` 分批生成并逐批 0 Error / 0 Warning 校验。
  - **Step B3（300 日混合模拟拟合）**：拿全量 191 卡 + 91 卡跑“原地蹲点 + 离开再回 + 多图跑图”三组模拟，输出人类可读明细报表，拟合 `track_b.gate_chance`、`rarity_weights` 与 `revisit_away_turns` 回填定稿。

---

## 三、给本地 Codex 的主线 A 派单书（严格遵循指南 v12.3 四项必填契约）

```markdown
### 1. 输入清单（Input Manifest）
- 项目开工规矩：`AGENTS.md`（引用指南 `v12.3`）
- 引擎定稿规格：`SPEC_v1_4_ENGINE.md`（版本 `v1.4-engine-r2`，唯一参数与规则真源）
- 配套内容包规格（只读参考）：`SPEC_v1_4_CONTENT_PACK.md`（版本 `v1.4-content`）
- 试玩错题本（背景参考）：`PLAYTEST_ISSUES.md`
- 本地代码仓库：`<local_repo>/gensokyo-director`（起点基线 `v1.3-unified-r4` / `commit:ce9b1c7`）

### 2. 可用环境（Available Environment）
- 具备上述本地代码仓库读写权限、Git CLI、以及本机 Godot 4.7.2 便携版 `*_console.exe` 无头运行环境。
- 云盘同步由后台 FreeFileSync / RealTimeSync 自动处理，**无需手动上传云盘**。

### 3. 明确缺口（Explicit Gaps）
- 191 张外部专属卡内容包正由云端并行制作中，本地暂未落盘全量内容包；引擎单测与 R1–R6 黑盒测试须在独立测试脚本中构造符合 `SPEC_v1_4_CONTENT_PACK.md` 与 `v1.4-engine-r2` 的模拟卡夹具及模拟 `gensokyo_director_external_hooks.json` 验证，严禁等全量卡包才开工。
- 本机无跨家族独立盲审权限（Stage 3 盲审由云端异家族模型执行）。

### 4. 禁令与快速失败（Prohibitions + Fail-Fast）
- **严禁手抄或臆造参数**：本任务单不抄录任何阈值/默认值，所有字段名、枚举、权重、冷却与规则**严格以 `SPEC_v1_4_ENGINE.md`（`v1.4-engine-r2`）原文为准**。
- **严禁触碰红线文件与禁用接口**：严禁修改 `director_ui.gd`；严禁调用或依赖 `ForcePortraitsModUI`；严禁把外部专属卡硬编码进内置默认 JSON；严禁修改或放宽 `SPEC_v1_4_ENGINE.md` 第 5 节的 R1–R6 验收标准；严禁用 Python 伪造测试替代 Godot 4.7.2 无头真实测试。
- **快速失败（Fail-Fast）**：动手前先核验上述输入文件、基线 `commit:ce9b1c7` 与 Godot 4.7.2 可执行文件；缺任何前置条件或发现 SPEC 与源码冲突，**立刻停下汇报 `status: BLOCKED` 及具体缺失项**，严禁猜路径或硬跑。

### 执行任务与交付物
按 `SPEC_v1_4_ENGINE.md`（`v1.4-engine-r2`）顺序完成 `store.gd`、`director_content.gd`、`director_engine.gd`、`GensokyoDirector.gd` 改造，保证 v1.3 老存档平滑兼容，在 Godot 4.7.2 无头模式跑通原 v1.3 全量回归 + R1–R6 黑盒测试（输出逐场景具体明细报表，不可只报百分比），打包未压缩裸 `gensokyo_director.pck`（附 SHA256），完成三处隐私扫描（源码/配置、成品包、Git 历史均 `privacy_hits = 0`），并将一页交付回执按 `v12.3` 模板 B 写入 `LOG.md`（本人批准栏标 `待本人核验`）后提交。
```
