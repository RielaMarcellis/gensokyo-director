# 交付回执

| 日期 | 里程碑 | 状态 |
| :--- | :--- | :--- |
| 2026-12-09 | Phase 1 · 最小安全底盘 | 已过离线真测（检查点 `662bd8d`） |
| 2026-12-10 | Phase 2 · 单池引擎、双 JSON、千回合模拟与测试 PCK | 待本人核验 |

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
