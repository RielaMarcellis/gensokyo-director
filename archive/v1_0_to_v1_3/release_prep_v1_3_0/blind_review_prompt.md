# 任务：只读盲审 gensokyo-director v1.3-unified-r4 增量改动（L3）

## 输入清单
上传的单个 zip 内含 6 个文件：
- `SPEC_v1_3.md`：设计规格，版本 v1.3-unified-r4，唯一准绳。
- `r4_delta.diff`：待审增量 diff（git diff 82eaab5..ce9b1c7）。
- `r4_delta_name_only.txt`：上述 diff 的 `git diff --name-only` 清单。
- `regression_raw.txt`：Godot 4.7.2 --headless 全套回归与 pytest 原始输出。
- `card_tester_raw.txt`：Python 校验器 `--engine --store --selftest --taste-db` 原始输出。
- `v1_3_stats_raw.txt`：统计脚本原始输出。

## 可用环境
- 仅可读上述 zip 内文件。无网络访问、无法运行 Godot/Python、无仓库其余源码。

## 明确缺失
- 看不到 diff 之外的完整源码与作者的设计解释；不得推测 diff 之外的代码行为。

## 禁止事项
- 不得编造文件、行号、测试输出；不得要求补充材料后再审（缺信息的结论一律标注“无法判定”）。
- 不得改写或重新设计规格；规格与 diff 不一致才算缺陷，规格本身的取舍不在审查范围。
- 不得创建替代环境或模拟运行结果。

## 快速失败
动手前先确认 zip 内 6 个文件齐全且 SPEC 版本为 v1.3-unified-r4；任一缺失或版本不符，立即在 `out/DONE.json` 写 `{"status":"BLOCKED","missing":[...]}`，`out/REPORT.md` 写明缺口，停止。

## 审查范围与信任边界
- 威胁模型：单机离线 MOD，玩家是唯一用户，读写自己的存档与本地配置；无网络、无多租户。
- 审查目标：diff 是否逐项符合 SPEC r4 的规则（节点倍率、分桶封顶、白名单、exempt_nodes 与 local 豁免、迁移与回退的数值与条件）；是否存在会导致实机行为偏离 SPEC 的逻辑错误、边界错误、类型/空值错误、读档与默认值回退错误；测试与原始日志是否真实覆盖这些规则（断言是否被放宽、被绕过或与 SPEC 数值不符）。
- Explicit Non-Goals：不审代码风格、命名、注释、性能微优化；不要求新增防御性校验、日志、重试，除非有真实触发步骤；不做安全加固类建议；不评价 v1.2 基线中的 2 项已知探索型 high 档 FAIL（既有基线口径 117/119，已由用户批准）。
- 预算：最多报 5 条发现，按严重度排序；`findings` 为空是合格结果。

## 输出要求（每条发现必须含）
1. 严重度：Blocker / Major / Minor。
2. 对应 SPEC 条款与 diff 的文件名及行号。
3. 真实触发步骤或输入（能在 diff 逻辑中推演出来）。
4. 预计修复行数与修复方向（一两句）。
没有可验证触发步骤的推测，不要报。

## 交付
- `out/REPORT.md`：纯文本，不超过 800 字，先给结论（PASS / 有发现），再列发现；末尾附你审查所用的文件清单。禁止创建 Google Doc。
- `out/DONE.json`：非空，含 `status`（DONE 或 BLOCKED）、`verdict`（PASS 或 FINDINGS）、`findings_count`。
- `out/deliverables.zip`：如无其他产物，放一个仅含 REPORT.md 副本的 zip。
