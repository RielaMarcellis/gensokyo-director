status: DONE
git commit:ce9b1c7
git diff --name-only (相对 82eaab5):
LOG.md
mods/gensokyo_director/defaults/gensokyo_director_characters.json
mods/gensokyo_director/director_content.gd
mods/gensokyo_director/director_engine.gd
mods/gensokyo_director/store.gd
mods/gensokyo_director/world.gd
research/gensokyo_director_characters_v1.1_public.json
tests/v1_3_r1_r9.gd
tools/gensokyo_director_card_tester.py

## Godot 4.7.2 --headless 全套回归原始输出（14 套 + batch_a_content --personal + pytest）
=== batch_a_content ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS 主文件逐卡隔离和恢复
PASS 新字段、文档级错误与安全报告
PASS 真实目录排序、覆写、坏包隔离与移除
PASS public 云端双表
Batch A content: 4 groups, 60 checks, 0 failures
EXIT=0
=== batch_a_world ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS 三态、五种场景与房主
PASS 五时段、只读日程及读档浮点
PASS 动态在册、十项人物契约与洗浴在场性别
Batch A world: 3 groups, 106 checks, 0 failures
EXIT=0
=== phase1 ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

WARNING: 【更真实的幻想乡：主动社交生态】未检测到绘卷总线 2.0（missing_root），MOD 已自动静默停用。
   at: push_warning (core/variant/variant_utility.cpp:1033)
   GDScript backtrace (most recent call first):
       [0] _notify_missing_framework (res://mods/autoloads/GensokyoDirector.gd:99)
       [1] _ready (res://mods/autoloads/GensokyoDirector.gd:67)
WARNING: 【更真实的幻想乡：主动社交生态】未检测到绘卷总线 2.0（bad_bus_version），MOD 已自动静默停用。
   at: push_warning (core/variant/variant_utility.cpp:1033)
   GDScript backtrace (most recent call first):
       [0] _notify_missing_framework (res://mods/autoloads/GensokyoDirector.gd:99)
       [1] _ready (res://mods/autoloads/GensokyoDirector.gd:73)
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
PASS F12 与总开关停回合，用户暂停仍可紧急清场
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
PASS 三档空闲回合、单卡分钟边界与每日上限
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
PASS SM/GS 双源到场、日志脱敏、精准退场与双表恢复
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 跨区历史清空、同地回档、轮询交接与在途令牌
Phase 1: 10 groups, 406 checks, 0 failures
EXIT=0
=== phase2 ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS 连续熟悉度、句内唯一约定、三档措辞与线性保护区
PASS 单池总权、等比封顶、独立留白与 CK3 顺序修正
PASS 显式门控、绝对冷却、衰减、显著性与原生种子
PASS 双包结构、继承、坏输入与实际 JSON 提示预算
【幻想乡动势】已接入绘卷总线 2.0
PASS 外置双包自愈与热改、原生宿主读取、负好感提示和排查日志
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 跨 PB/GS 自然告辞、双结算、换图与同 ID 所有权
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 同分钟双轴裁剪、旧槽兼容及关键字段退让
Phase 2: 7 groups, 196 checks, 0 failures
EXIT=0
=== phase3_backend ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 紧急按钮回归与正常回合立绘边界
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 精确只读快照、跨日冷却与日额度
【幻想乡动势】已接入绘卷总线 2.0
PASS 用户暂停、外部隐藏、F12 与紧急清场的独立性
PASS 频率校验、配置写入回滚与重挂恢复
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 同名归属保护与不可用舞台安全退让
【幻想乡动势】已接入绘卷总线 2.0
PASS 紧急清场写盘失败、重试与脱敏日志
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 紧急清场保留同行与玩家扮演角色
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 暂停只停结算，继续换地图与读档清理；F12 与冷启动边界
【幻想乡动势】已接入绘卷总线 2.0
PASS 暂停时脏账本自动恢复，F12 禁用不写
Phase 3 backend: 9 groups, 376 checks, 0 failures
EXIT=0
=== phase3_ui ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

【幻想乡动势】已接入绘卷总线 2.0
PASS 右侧挂载、就绪、置灰按钮与低中高频率
PASS 来访、冷却、日上限、暂停、独立隐藏与精准清场
PASS 窄栏、折叠、Diff 守卫、换场景与完整释放
【幻想乡动势】已接入绘卷总线 2.0
PASS 日夜色板与宿主重涂后的标签对比
PASS 同场景 RightPanel 脱树、移走及释放后的重挂
Phase 3 UI: 5 groups, 83 checks, 0 failures
EXIT=0
=== sim_1000 ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Roster: 8 known (including -14), 30 strangers; 5..30 game minutes/turn. Shares use legal draws; offstage and pace skips are separate.
【幻想乡动势】已接入绘卷总线 2.0
low: turns=1000 days=12 triggers=12 avg/day=1.000 legal_draws=66 pace_skips=934
  legal_draws: known=0, stranger=0, gate=52, floor=2, offstage=12, empty=0
PASS low：成对分钟与实际总线结算
【幻想乡动势】已接入绘卷总线 2.0
medium: turns=1000 days=12 triggers=24 avg/day=2.000 legal_draws=106 pace_skips=894
  legal_draws: known=1, stranger=0, gate=74, floor=7, offstage=23, empty=1
PASS medium：成对分钟与实际总线结算
【幻想乡动势】已接入绘卷总线 2.0
high: turns=1000 days=12 triggers=36 avg/day=3.000 legal_draws=169 pace_skips=831
  legal_draws: known=3, stranger=1, gate=105, floor=12, offstage=32, empty=16
PASS high：成对分钟与实际总线结算
Simulation: 3 x 1000 turns, 10515 checks, 0 failures
EXIT=0
=== v1_2_ux_fix ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS P0-2 void_pending 账本复原
PASS P0-2 void_pending 保护已送达与已离场
PASS P0-2 _release 撤销与紧急清场区分
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS P0-1 方案 A：受阻回合空闲推进（单元+集成）
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS P0-1 方案 B：arrival_draw 双态（单元+集成）
PASS P1-2 拥挤剔除主角与同行 + 总上限 6
PASS P1-1 三档外门系数 gate_mult
WARNING: 【更真实的幻想乡：主动社交生态】未检测到绘卷总线 2.0（bad_bus_version），MOD 已自动静默停用。
   at: push_warning (core/variant/variant_utility.cpp:1033)
   GDScript backtrace (most recent call first):
       [0] _notify_missing_framework (res://mods/autoloads/GensokyoDirector.gd:99)
       [1] _ready (res://mods/autoloads/GensokyoDirector.gd:73)
WARNING: 【更真实的幻想乡：主动社交生态】未检测到绘卷总线 2.0（missing_root），MOD 已自动静默停用。
   at: push_warning (core/variant/variant_utility.cpp:1033)
   GDScript backtrace (most recent call first):
       [0] _notify_missing_framework (res://mods/autoloads/GensokyoDirector.gd:99)
       [1] _ready (res://mods/autoloads/GensokyoDirector.gd:67)
PASS v1.2.1 缺绘卷总线静默停用（无头单测）
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS P1-3 presented 送达日志（集成）
【幻想乡动势】已接入绘卷总线 2.0
PASS P1-4 面板原因后缀（单元+集成）
【幻想乡动势】已接入绘卷总线 2.0
PASS P2 饮食标签自然化与日志拆分（单元+集成）
【幻想乡动势】已接入绘卷总线 2.0
PASS 配置单一真相源（单元+集成）
v1.2 UX Fix: 12 groups, 155 checks, 0 failures
EXIT=0
=== v1_2_phase3 ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS item 1 季节常量
PASS items 2-3 异变三接口
【幻想乡动势】已接入绘卷总线 2.0
PASS item 4 流言疲劳、饮食冷却与回滚
PASS item 5 外部饮食库缺失降级
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS item 6 正式赴约保护
PASS item 7 650 字预算与便签
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS items 9-10 拥挤分档与 SOFT_CAST
v1.2 Phase 3: 7 groups, 63 checks, 0 failures
EXIT=0
=== v1_2_2_oneclick ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

WARNING: 【更真实的幻想乡：主动社交生态】默认配置释放失败，将直接从内置只读模板加载：gensokyo_director_characters.json
   at: push_warning (core/variant/variant_utility.cpp:1033)
   GDScript backtrace (most recent call first):
       [0] content (res://mods/gensokyo_director/store.gd:317)
       [1] test_d_readonly_fallback (res://tests/v1_2_2_oneclick.gd:111)
       [2] run (res://tests/v1_2_2_oneclick.gd:124)
WARNING: 【更真实的幻想乡：主动社交生态】默认配置释放失败，将直接从内置只读模板加载：gensokyo_director_events.json
   at: push_warning (core/variant/variant_utility.cpp:1033)
   GDScript backtrace (most recent call first):
       [0] content (res://mods/gensokyo_director/store.gd:317)
       [1] test_d_readonly_fallback (res://tests/v1_2_2_oneclick.gd:112)
       [2] run (res://tests/v1_2_2_oneclick.gd:124)
v1.2.2 OneClick: 28 checks, 0 failures
EXIT=0
=== module7 ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS 五场景同快照跨语言对拍
PASS 固定空签与三种轮空原因
Parity: 12 snapshots, 125 candidate pairs, max_abs_error=0.0000000000000284
Module 7: 1190 checks, 0 failures
EXIT=0
=== batch_b_notes ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS 650 字符的实际 PB 增量与整句边界
PASS 四类变体及三态室内提示
PASS 分句省略、独立防复读、约定与日程去重
Batch B notes: 42 checks, 0 failures
EXIT=0
=== batch_b_state ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 真实总线优先级、池内去重与重试上限
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 真实重试的私汤空签与原生种子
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
PASS 待开场丢签静默释放与恢复
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 跨午夜告辞、空闲进度持久化和回撤
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 存档样本真实 JSON 时钟回归
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 三档空闲回合、跨日、持久化与双轴裁剪
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 新日解封、首签前持久化与跨频率累计
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
【幻想乡动势】已接入绘卷总线 2.0
PASS 落盘失败恢复与旧字段迁移回滚
【幻想乡动势】已接入绘卷总线 2.0
PASS PB/GS 私室放行、保留安全红线与真实上下文
【幻想乡动势】已接入绘卷总线 2.0
PASS 卡包独立增删改与拒收日志
Batch B state: 221 checks, 0 failures
EXIT=0
=== v1_3_r1_r9 ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS R1 实机 Bug 1 复现
PASS R2 实机 Bug 2 复现
PASS R3 本地人不误杀与 T3 拦截
PASS R4 熟人圈与防同行穿透
PASS R5 开放同城互认、客房歇息与夜行
PASS R6 古明地恋与文文特例
PASS R7 场外卡防出戏
PASS R8 未知第三方地图与 pending 兜底
PASS R9 私宅双节点、房主卧室与 owner_circle
PASS R10 浸入感总开关、pending 档位、歇息误判与 cluster 兼容
PASS R11 r4 节点倍率/封顶/白名单、exempt_nodes 与 local 豁免
v1.3 R1-R11: 11 groups, 115 checks, 0 failures
EXIT=0
=== batch_a_content ===
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

PASS 主文件逐卡隔离和恢复
PASS 新字段、文档级错误与安全报告
PASS 真实目录排序、覆写、坏包隔离与移除
PASS public 云端双表
PASS personal 云端双表
Batch A content: 5 groups, 90 checks, 0 failures
EXIT=0
=== pytest ===
============================= test session starts =============================
platform win32 -- Python 3.14.5, pytest-9.1.0, pluggy-1.6.0
rootdir: gensokyo-director
plugins: anyio-4.14.2, asyncio-1.4.0
asyncio: mode=Mode.STRICT, debug=False, asyncio_default_fixture_loop_scope=None, asyncio_default_test_loop_scope=function
collected 6 items

tests\test_sim_turns.py ...                                              [ 50%]
tests\test_pack_pck.py ...                                               [100%]

============================== 6 passed in 0.17s ==============================
EXIT=0


## gensokyo_director_card_tester.py --engine --store --selftest --taste-db 完整原始输出
==============================================================================
gensokyo-director v1.2-ux 校验与拟合 | gensokyo_director_events_v1.1_public.json + gensokyo_director_characters_v1.1_public.json
==============================================================================
[通过] 与 director_engine.gd 常量逐项一致（PACE/SCENES/W_FLOOR/ROAM_MULT/STREAK_DECAY/DELTA/…）
[通过] 与 store.gd OPTION_DEFAULTS 逐项一致（拥挤度 / 亲密开关 / remote 全部常数与理由池）
[加载] 角色 37/37 名有效；事件卡 22/22 张有效
  ! motive_passing_by.variants[0]: [反白噪音] 缺具体物件（如「带着一件…」「一壶…」），AI 易写成空泛寒暄
[通过] 白名单 / 650 字预算 / 空占位符残句 全部通过

[内置自测]
  [OK] 快速路径与权威路径逐项一致（375 组随机状态，最大误差 0.00e+00）
  [OK] night 时段不出现限定 morning~evening 的卡
  [OK] roaming_here：float 分钟兼容、start 含、end 不含、忽略其他键
  [OK] idle_next：idle+1 / triggered 归零 / new_day 解封至 NEW_DAY_IDLE / visitor,redline 不变
  [OK] pace_block：medium 需 5 空闲回合、日上限 2
  [OK] 大众浴池：在场女 NPC → 霖之助被过滤
  [OK] 大众浴池：在场仅男 NPC → 女性访客全部过滤（只剩场外动静）
  [OK] 大众浴池：场上只有主角 → 不设限（霖之助在池）
  [OK] 非洗浴场景不做性别过滤
  [OK] 未知 scene_type 安全回退 public
  [OK] force=true 跳过外门与空签（1000 次全部出签）
  [OK] 外门×空签 蒙特卡洛与解析一致（8.51% vs 8.61%）
  [OK] idle_share=1 → idle_only 直接留白
  [OK] 房主社交圈 = 仅房主双向 close_to（3 人）
  [OK] immersion.enabled=false：夜间 T5 不再判 night_blocked
  [OK] immersion.enabled=false：夜间 T5 可进池；开启时被拦
  [OK] immersion.enabled=false：忽略 resting_elsewhere 但仍认 roaming_elsewhere
  [OK] immersion.enabled=false：跳过 outdoor_only 与 secluded traveler 门控
  [OK] 空 sub_spot + 歇息原因归 resting_elsewhere（不再给 roaming_here ×2.0）
  [OK] pending_power_tier=3 生效且越界钳到 5
  [OK] 坏卡隔离：其余 22 张好卡照常加载，精准报出 ['bad_unknown_key', 'bad_slot', 'bad_embed']
  [OK] 残句检测：逗号后硬嵌占位符被识别
  [OK] 残句检测：句末独立占位符不误报
  [OK] 650 字预算越界被识别
  [OK] 熟人全冷却时生面孔总权 ≤ stranger_cap × W_floor
  [OK] early_bonus：只数 known 且 enabled，线性衰减，仅 public
  [OK] early 公共区生面孔总权 ≤ (cap+加成)×max(熟人, W_floor)（153.85 ≤ 153.84）
  [OK] P1-1 分档外门：low 0.85 < medium 1 < high 1.25；未知档位 / 非字符串按 1.0；结果钳到 [0, 1]
  [OK] P1-1 快速路径与权威路径的分档 p_roll 一致（最大误差 0.0e+00）
  [OK] P0-2 void_pending：拉人后未出场被撤销 → today / idle_count / char_until / card_until / recent_cast 全部回到拉人前；已送达的不撤
  [OK] P1-2 拥挤：剔除主角与同行只数其他 NPC（公共 5）；总立绘 ≥ 6 硬拦
  [OK] P1-4 面板原因后缀：余 N 回合 / 就绪才加；访客在场 / 已暂停 / 今日已满 / 空原因 / 未知原因不加（旧文案逐字不变）

[硬指标 1]
  PASS | medium 日均触发 1.70~2.00 | 1.988
  PASS | medium 零事件天 < 3% | 0.00%
  PASS | medium 第 1 次平均回合 3~6 | 3.67
  PASS | medium 第 2 次平均回合 15~20 | 16.44
  PASS | low 退场后 ≥8 有效空闲回合才来下一位（违例数 0） | 违例 0，触发时最少空闲 8，退场→下一位最短 None 回合
  PASS | medium 退场后 ≥5 有效空闲回合才来下一位（违例数 0） | 违例 0，触发时最少空闲 5，退场→下一位最短 6 回合
  PASS | high 退场后 ≥3 有效空闲回合才来下一位（违例数 0） | 违例 0，触发时最少空闲 3，退场→下一位最短 4 回合
  PASS | low 日均 0.95~1.00 | 1.000
  PASS | low 第 1 次平均回合 6~10 | 7.89
  PASS | high 日均 2.60~2.95 | 2.916
  PASS | high 退场→下一位平均间隔 6~8 回合 | 6.46
[硬指标 2]
  PASS | 梯度 公共区 > 大众浴池 ≥ 私室 > 贷切私汤（mid） | public=32.01% > public_bath=18.54% > other_private=14.87% > private_bath=8.61%
  PASS | 梯度保持（early） | 29.40% / 12.57% / 12.36% / 4.38%
  PASS | 梯度保持（mid） | 32.01% / 18.54% / 14.87% / 8.61%
  PASS | 梯度保持（late） | 32.24% / 18.94% / 15.49% / 9.29%
  PASS | public 单抽有效触发率 27~33%（mid） | 32.01%
  PASS | public_bath 单抽有效触发率 16.2~19.8%（mid） | 18.54%
  PASS | other_private 单抽有效触发率 13.5~16.5%（mid） | 14.87%
  PASS | private_bath 单抽有效触发率 8.1~9.9%（mid） | 8.61%
[硬指标 3]
  PASS | 极端空池 other_private（early）轮空 > 85% 且硬塞生面孔 < 15% | 轮空 98.52% / 生面孔 1.48%（v1.0 封顶对照 30.1%）
  PASS | 极端空池+场外动静可用 other_private（early）硬塞生面孔 < 15% | 生面孔 1.48% / 场外 0.00% / 轮空 98.52%
  PASS | 极端空池 private_bath（early）轮空 > 85% 且硬塞生面孔 < 15% | 轮空 99.40% / 生面孔 0.60%（v1.0 封顶对照 16.6%）
  PASS | 极端空池+场外动静可用 private_bath（early）硬塞生面孔 < 15% | 生面孔 0.60% / 场外 0.00% / 轮空 99.40%
  PASS | 极端空池 other_private（mid）轮空 > 85% 且硬塞生面孔 < 15% | 轮空 98.52% / 生面孔 1.48%（v1.0 封顶对照 19.1%）
  PASS | 极端空池+场外动静可用 other_private（mid）硬塞生面孔 < 15% | 生面孔 1.48% / 场外 0.00% / 轮空 98.52%
  PASS | 极端空池 private_bath（mid）轮空 > 85% 且硬塞生面孔 < 15% | 轮空 99.40% / 生面孔 0.60%（v1.0 封顶对照 8.8%）
  PASS | 极端空池+场外动静可用 private_bath（mid）硬塞生面孔 < 15% | 生面孔 0.60% / 场外 0.00% / 轮空 99.40%
  PASS | 极端空池 other_private（late）轮空 > 85% 且硬塞生面孔 < 15% | 轮空 98.52% / 生面孔 1.48%（v1.0 封顶对照 12.6%）
  PASS | 极端空池+场外动静可用 other_private（late）硬塞生面孔 < 15% | 生面孔 1.48% / 场外 0.00% / 轮空 98.52%
  PASS | 极端空池 private_bath（late）轮空 > 85% 且硬塞生面孔 < 15% | 轮空 99.40% / 生面孔 0.60%（v1.0 封顶对照 5.4%）
  PASS | 极端空池+场外动静可用 private_bath（late）硬塞生面孔 < 15% | 生面孔 0.60% / 场外 0.00% / 轮空 99.40%
  PASS | 熟人齐备公共区 W_floor 稀释 < 5%（mid） | 2.99%
  PASS | 熟人齐备公共区 W_floor 稀释 < 5%（late） | 2.32%
[硬指标 4]
  PASS | 他人私室 房主+close_to+同节点+伴侣 > 85%（early） | 97.44%
  PASS | 他人私室 外地熟人+生面孔 < 10%（early） | 2.56%
  PASS | 他人私室 房主+close_to+同节点+伴侣 > 85%（mid） | 91.74%
  PASS | 他人私室 外地熟人+生面孔 < 10%（mid） | 8.26%
  PASS | 他人私室 房主+close_to+同节点+伴侣 > 85%（late） | 93.91%
  PASS | 他人私室 外地熟人+生面孔 < 10%（late） | 6.09%
  PASS | 自家主卧（late）伴侣+高好感(≥60)熟人占主导 ≥ 50% | 61.97%
  PASS | 自家主卧 生面孔 < 5%（early） | 3.61%
  PASS | 自家主卧 生面孔 < 5%（mid） | 3.61%
  PASS | 自家主卧 生面孔 < 5%（late） | 0.97%
  PASS | public_bath（early）在场有女性 NPC 时男性 NPC 概率 = 0.00% | 解析 0.0000% / 20 万次抽签命中 0
  PASS | public_bath（early）仅主角时不做性别过滤（与无过滤池逐项一致） | 男性 NPC 概率 18.140%
  PASS | private_bath（early）在场有女性 NPC 时男性 NPC 概率 = 0.00% | 解析 0.0000% / 20 万次抽签命中 0
  PASS | private_bath（early）仅主角时不做性别过滤（与无过滤池逐项一致） | 男性 NPC 概率 13.854%
  PASS | public_bath（mid）在场有女性 NPC 时男性 NPC 概率 = 0.00% | 解析 0.0000% / 20 万次抽签命中 0
  PASS | public_bath（mid）仅主角时不做性别过滤（与无过滤池逐项一致） | 男性 NPC 概率 4.695%
  PASS | private_bath（mid）在场有女性 NPC 时男性 NPC 概率 = 0.00% | 解析 0.0000% / 20 万次抽签命中 0
  PASS | private_bath（mid）仅主角时不做性别过滤（与无过滤池逐项一致） | 男性 NPC 概率 4.774%
  PASS | public_bath（late）在场有女性 NPC 时男性 NPC 概率 = 0.00% | 解析 0.0000% / 20 万次抽签命中 0
  PASS | public_bath（late）仅主角时不做性别过滤（与无过滤池逐项一致） | 男性 NPC 概率 4.229%
  PASS | private_bath（late）在场有女性 NPC 时男性 NPC 概率 = 0.00% | 解析 0.0000% / 20 万次抽签命中 0
  PASS | private_bath（late）仅主角时不做性别过滤（与无过滤池逐项一致） | 男性 NPC 概率 2.993%
  PASS | other_private offstage 占比 < 15%（early） | 0.00%
  PASS | private_bath offstage 占比 < 15%（early） | 0.00%
  PASS | other_private offstage 占比 < 15%（mid） | 0.00%
  PASS | private_bath offstage 占比 < 15%（mid） | 0.00%
  PASS | other_private offstage 占比 < 15%（late） | 0.00%
  PASS | private_bath offstage 占比 < 15%（late） | 0.00%
[硬指标 5]
  PASS | 顺路命中集合 = 预设中在册且时间吻合者（独立计算，基准包应为 3 人） | 2 人：char_keine_th06, char_youmu_th07
  PASS | 顺路 3 人合计抽出占比提升 1.8×~2.5× | 7.33% → 13.38%（×1.826）
  PASS | 生面孔总权 ≤ stranger_cap × max(熟人总权, W_floor) | 0.3000 ≤ 0.30
  PASS | 非顺路高好感(≥50)熟人保留 ≥ 75% 原占比（不压成死卡） | char_reimu_th06×0.913, char_suika_th075×0.913
[硬指标 6]
  PASS | early 公共区加成 = 1.2×(1-3/12) | 0.9000
  PASS | 私室 / 主卧 / 浴池 / 私汤加成严格为 0（early） | other_private=0 / home_bedroom=0 / public_bath=0 / private_bath=0
  PASS | 熟人 ≥ 12 时加成归零（mid，16 人） | 0
  PASS | early 公共区 1000 日：场外动静占事件 < 40% | 32.3%（日均 1.970）
  PASS | early 公共区：同一人连续来访 < 10% | 6.9%（生面孔 718/1333 位访客）
[硬指标 7]
  PASS | 本角色表没有偏远区角色：M2 零影响（远客权重 0、无远客行） | 0 行
[硬指标 8]
  PASS | 无异变 / 无流言 / 无季节偏好卡：全部候选 M_world = 1.0（零回归） | 232 行
  PASS | 季节公式 SEASONS[int((day-1)/30) % 4]：第 1/30/31/61/91/121 天 | 盛夏 / 盛夏 / 深秋 / 寒冬 / 早春 / 盛夏
  PASS | SEASONS 只作为脚本常量（且在热挂子类的基类上）时仍能读到；常量表也没有时为 pending | 深秋
  PASS | when.seasons 硬门控：寒冬限定卡在盛夏 / 季节未知时 0 行，寒冬时放行（并吃反季 ×season_off） | 盛夏 0 / 未知 0 / 寒冬 36 行
  PASS | 异变映射：stage 走方法、related_nodes = clues[].node ∪ culprit_node 去重、age = day - start_day；未装 MOD 时 available=false | related=['human_village', 'old_hell_street', 'chireiden'] age=1
  PASS | M2 接入：related_clusters 经 remote.regions 映射、crisis = crisis_by_stage[stage] | {'crisis': 1.6, 'incident_active': True, 'related_clusters': ['underworld']}
  PASS | 异变黑幕锁定：活跃时黑幕（紫）全卡剔除；卡面 allow_culprit=true 时放行 | 剔除 16 行
  PASS | 异变热度：带正事/猎奇/调查标签的卡 ×incident_boost，其余卡 ×1.0 | 加权 49 行
  PASS | 热度衰减窗：0~3 日满额，3~6 日线性回落，≥6 日为 1.0 | [1.3, 1.3, 1.15, 1.0, 1.0]
  PASS | M_world 钳制在 [m_min, m_max] | m_max=1.5
  PASS | 流言：只读 active_rumors、组合键去重、超龄（>5 天）淘汰、按 day 降序取前 3 | 5|山|妖怪之山最近起了大雾！据说三天没散。 | 4|人里|听说香霖堂进了一批外界的旧货。 | 3|人里|第四条
  PASS | 流言淡化：同一组合键注入满 2 次退出活跃池（记录随读档 trim 回滚） | 
  PASS | M_rumor：持有 / 议论过活跃流言的角色 ×rumor_holder_mult | 9 行
  PASS | {world_hook} 按补句号后的实际长度判断：69 字无标点条目补成 70 字放行，70 字无标点条目（补后 71）跳过 | 70 字
  PASS | {world_hook}：持有者优先、只取首句、≤70 字；无持有时异变期改用氛围句 | 「若聊得顺，可顺口提起近来的传闻：妖怪之山最近起了大雾！」/「最近幻想乡不太平，路上不少人在小声议论异变的事。」
  PASS | 可用性门控：生病（字段 / 方法）、刚离场、积怨（只收字符串元素）、弹幕对手、赴约保护窗 | alice_th07=player_date, cirno_th06=grudge, eirin_th08=sick, mokou_th06=departed, reisen_th08=sick, suika_th075=danmaku
  PASS | 赴约：保护窗外（早于 start-guard）不拦魔理沙；玩家进入约定地点 + 时间窗 → date_window；已赴约 / 非今天的不算 | 14:20 date_window=True
  PASS | 不可用角色在池中 0 行 | 剔除 96 行
  PASS | {pending_promise} 升级：今日未赴约正式约定 → 时间 + 显示名；已赴约 / 他人返回空 | 今天14:00在人间之里与玩家有约
  PASS | 非中性世界快照（异变 + 流言 + 不可用）下快速路径与权威路径逐项一致 | 185 行
  PASS | 异变 stage 2 持续期 medium 日均仍在 1.70~2.00（世界乘子只改谁来，不改节奏） | 1.985
[硬指标 9]
  PASS | 外部库缺失 → fallback_only，有效角色 100% 有档案（内置库或原型） | 内置 67 人 / 有效 37 人
  PASS | 内置库只含口味与酒水喜好列（无酒水厌恶列） | 别名 74
  PASS | 外部 card_tastes.json：中文显示名经别名表映射；只读 likes/dislikes/drinks；空列不覆盖；坏条 / 未知名跳过 | mapped=1 skipped=3
  PASS | 初始化日志拆分 skipped：not_in_roster（别名命中但本局无此人）/ unmatched（别名漏配）/ invalid（坏条或三列全空），三者之和 = skipped | roster 缺爱丽丝时 not_in_roster=1 unmatched=2 invalid=1
  PASS | pick_social_treat：傍晚 / 夜里优先酒水，其余时段吃食；跳过「流行喜爱 / 流行厌恶」元标签 | 夜 {'kind': 'drink', 'tag': '高酒精', 'phrase': '烈酒'} / 早 {'kind': 'food', 'tag': '肉', 'phrase': '肉菜'}
  PASS | 饮食引子只用自然口味短语：夜雀机制 / 玩法标签（高酒精直出、适合拍照、力量涌现、饱腹、大份、招牌…）0 泄漏；最长引子 ≤ hook_max | 泄漏 []；有自然口味可用 37/37 人；最长 39/70 字（最长名）
  PASS | 自然短语表的键全是夜雀食堂官方标签；与 taste_bridge.gd 逐项一致（同目录存在时） | 食物 25 / 酒水 18 条
  PASS | 原型兜底只用夜雀食堂官方标准标签（T1-1 修复终版） | 5 个原型
  PASS | 饮食冷却：cooldown_visits=0 关闭冷却；=1 只看上一次；=2 看最近两次 | 
  PASS | find_shared_tastes：两人共同的口味 + 酒水 | ['下酒', '和风', '力量涌现', '高酒精']
  PASS | 危机 / 情绪压制：异变 stage ≥ 2 或负好感时饮食卡 ×0.5，其余卡不受影响 | 
[硬指标 10]
  FAIL | 探索型（移动 50% · 拥挤 10%） high 已出场遭遇/天 2~2.8 | 1.781（现状 0.749）
  PASS | 探索型（移动 50% · 拥挤 10%） low 零遭遇天显著下降（≤ 现状×0.5 或 < 3%） | 62.70% → 25.20%
  PASS | 探索型（移动 50% · 拥挤 10%） medium 零遭遇天显著下降（≤ 现状×0.5 或 < 3%） | 44.90% → 10.90%
  PASS | 探索型（移动 50% · 拥挤 10%） high 零遭遇天显著下降（≤ 现状×0.5 或 < 3%） | 41.70% → 5.40%
  PASS | 探索型（移动 50% · 拥挤 10%） 三档梯度 medium−low ≥ 0.4 且 high−medium ≥ 0.4 | low 0.748 / medium 1.329 / high 1.781
  FAIL | 探索型（移动 50% · 拥挤 15%） high 已出场遭遇/天 2~2.8 | 1.725（现状 0.698）
  PASS | 探索型（移动 50% · 拥挤 15%） low 零遭遇天显著下降（≤ 现状×0.5 或 < 3%） | 61.20% → 25.00%
  PASS | 探索型（移动 50% · 拥挤 15%） medium 零遭遇天显著下降（≤ 现状×0.5 或 < 3%） | 48.80% → 13.30%
  PASS | 探索型（移动 50% · 拥挤 15%） high 零遭遇天显著下降（≤ 现状×0.5 或 < 3%） | 43.50% → 7.60%
  PASS | 探索型（移动 50% · 拥挤 15%） 三档梯度 medium−low ≥ 0.4 且 high−medium ≥ 0.4 | low 0.750 / medium 1.284 / high 1.725
  PASS | 停留型 low 受日上限 1 硬兜底（单日记账与已出场均不超上限） | 日均 0.884，单日最多 1
  PASS | 停留型 medium 受日上限 2 硬兜底（单日记账与已出场均不超上限） | 日均 1.697，单日最多 2
  PASS | 停留型 high 受日上限 3 硬兜底（单日记账与已出场均不超上限） | 日均 2.273，单日最多 3
  PASS | 停留型三档单调递增 | 0.884 / 1.697 / 2.273
  PASS | 撤销记账生效：修补后 记账 = 已出场 + 被丢的场外动静签（带角色的丢签一条不剩） | 撤销 2220 次 / 场外动静签被丢 152 次
  PASS | 对照：现状存在幽灵记账（记账 > 已出场），证明模型能复现 P0-2 | 记账 1.719 vs 见到 0.756

[真实玩家行为流 · 双画像]（mid 预设，1000 日 / 每格；见到 = 已出场带角色遭遇，记账 = 当日计数）
  ── 探索型（移动 50% · 拥挤 10%）
    现状（Phase 3）              | low 见到 0.37/天 零天 62.70% 记账 0.92 | medium 见到 0.63/天 零天 44.90% 记账 1.47 | high 见到 0.75/天 零天 41.70% 记账 1.82
    A + C                    | low —（只在 high 档拆解）                 | medium —（只在 high 档拆解）              | high 见到 1.00/天 零天 30.80% 记账 1.15
    A + B + C                | low —（只在 high 档拆解）                 | medium —（只在 high 档拆解）              | high 见到 1.62/天 零天  8.20% 记账 1.84
    UX 修补全量（A+B+C+分档外门）      | low 见到 0.75/天 零天 25.20% 记账 0.89 | medium 见到 1.33/天 零天 10.90% 记账 1.51 | high 见到 1.78/天 零天  5.40% 记账 2.05
  ── 探索型（移动 50% · 拥挤 15%）
    现状（Phase 3）              | low 见到 0.39/天 零天 61.20% 记账 0.91 | medium 见到 0.58/天 零天 48.80% 记账 1.41 | high 见到 0.70/天 零天 43.50% 记账 1.72
    A + C                    | low —（只在 high 档拆解）                 | medium —（只在 high 档拆解）              | high 见到 0.94/天 零天 31.30% 记账 1.10
    A + B + C                | low —（只在 high 档拆解）                 | medium —（只在 high 档拆解）              | high 见到 1.50/天 零天 11.60% 记账 1.75
    UX 修补全量（A+B+C+分档外门）      | low 见到 0.75/天 零天 25.00% 记账 0.87 | medium 见到 1.28/天 零天 13.30% 记账 1.47 | high 见到 1.73/天 零天  7.60% 记账 2.00
  ── 停留型（移动 20% · 拥挤 10%）
    现状（Phase 3）              | low 见到 0.66/天 零天 34.10% 记账 0.98 | medium 见到 1.25/天 零天 12.50% 记账 1.86 | high 见到 1.57/天 零天  9.80% 记账 2.34
    A + C                    | low —（只在 high 档拆解）                 | medium —（只在 high 档拆解）              | high 见到 1.84/天 零天  5.40% 记账 2.01
    A + B + C                | low —（只在 high 档拆解）                 | medium —（只在 high 档拆解）              | high 见到 2.06/天 零天  2.90% 记账 2.25
    UX 修补全量（A+B+C+分档外门）      | low 见到 0.88/天 零天 11.60% 记账 0.97 | medium 见到 1.70/天 零天  2.10% 记账 1.81 | high 见到 2.27/天 零天  1.10% 记账 2.47

[卡面占比明细]（mid，公共区，按时段：morning / afternoon / night）
  有事相求（motive_ask_help）                   12.58%  11.19%  13.18%  偏高频
  来讨或还人情（motive_favor）                    12.58%  11.19%  13.18%  偏高频
  顺路聊新鲜事（motive_share_news）               12.58%  11.19%  13.18%  偏高频
  路过打个照面（motive_passing_by）               12.58%  11.19%  13.18%  偏高频
  拉人凑热闹（motive_hangout）                    7.00%   6.23%   7.36%  正常
  拎壶小酌（motive_drink）                       0.00%   3.66%   4.28%  正常
  顺手分点吃食（motive_food）                      4.03%   3.59%   4.21%  正常
  打听与考据（motive_inquire）                    8.18%   7.28%   8.60%  正常
  缺件趁手材料（motive_craft）                     2.28%   2.02%   2.47%  正常
  找茬或拌嘴（motive_complain）                   6.98%   6.21%   7.37%  正常
  风里的突发取材（aya_scoop_visit）                 2.22%   1.96%   0.00%  正常
  神社的顺路化缘（reimu_shrine_funds）              3.46%   3.06%   0.00%  正常
  顺手借点稀罕玩意（marisa_borrow_item）             2.93%   2.60%   3.21%  正常
  酒葫芦的再战书（suika_rematch）                   0.00%   2.65%   3.28%  正常
  试制新药的委托（eirin_trial）                     3.04%   2.70%   0.00%  正常
  夜雀摊的新烤串（mystia_stall）                    0.00%   0.00%   2.69%  正常
  翘班的闲话（komachi_slack）                     0.00%   1.73%   0.00%  正常
  人偶工坊的缺件（alice_doll）                      2.41%   2.13%   0.00%  正常
  兔子的幸运买卖（tewi_charm）                      1.70%   1.50%   0.00%  正常
  香霖堂的古怪来货（rinnosuke_antique）              2.00%   1.77%   0.00%  正常
  隔街收摊铃（offstage_market_bell）              0.00%   3.08%   0.00%  正常
  风里飘来的传闻（offstage_distant_rumor）          3.47%   3.08%   3.80%  正常

结论：存在 FAIL（117/119）

[真实混合路线参考]（mid 预设：主卧4+大街18+私室5+浴池3，1000 日）
  low    | 日均 0.993 | 零事件天 0.70% | 第1次 7.82 | 第2次 nan
  medium | 日均 1.906 | 零事件天 0.10% | 第1次 4.90 | 第2次 17.47
  high   | 日均 2.723 | 零事件天 0.00% | 第1次 4.18 | 第2次 14.30
EXIT=2


## python tools/v1_3_stats.py 完整原始输出
roster=67 nodes=48 events=27
{
  "roster": 67,
  "nodes": 48,
  "events": 27,
  "seeds": [
    42,
    2026,
    7777
  ],
  "draws_per_seed": 2000,
  "multi": {
    "bamboo": {
      "candidates": 103,
      "rate": 27.950000000000003,
      "baseline": 31.8,
      "drop_pp": 3.849999999999998,
      "local_known_pct": 96.69669669669669,
      "shares": {
        "local": 60.43543543543544,
        "invited": 15.090090090090092,
        "traveler": 24.474474474474476,
        "inaccessible": 0.0,
        "known_total": 76.95195195195194
      },
      "top": [
        [
          "char_mokou_th06",
          542
        ],
        [
          "char_kagerou_th14",
          263
        ],
        [
          "char_keine_th06",
          177
        ]
      ]
    },
    "eientei": {
      "candidates": 95,
      "rate": 31.266666666666666,
      "baseline": 31.9,
      "drop_pp": 0.6333333333333329,
      "local_known_pct": 97.89173789173789,
      "shares": {
        "local": 80.51282051282051,
        "invited": 5.527065527065527,
        "traveler": 13.96011396011396,
        "inaccessible": 0.0,
        "known_total": 93.84615384615384
      },
      "top": [
        [
          "char_eirin_th08",
          777
        ],
        [
          "char_tewi_th08",
          349
        ],
        [
          "char_reisen_th08",
          216
        ]
      ]
    },
    "scarlet": {
      "candidates": 67,
      "rate": 27.583333333333332,
      "baseline": 31.8,
      "drop_pp": 4.216666666666669,
      "local_known_pct": 92.14501510574019,
      "shares": {
        "local": 56.374622356495465,
        "invited": 22.114803625377643,
        "traveler": 21.51057401812689,
        "inaccessible": 0.0,
        "known_total": 58.30815709969789
      },
      "top": [
        [
          "char_sakuya_th06",
          373
        ],
        [
          "char_marisa_th06",
          236
        ],
        [
          "char_remilia_th06",
          208
        ]
      ]
    },
    "hakugyokurou": {
      "candidates": 102,
      "rate": 28.616666666666667,
      "baseline": 31.8,
      "drop_pp": 3.1833333333333336,
      "local_known_pct": 90.25928521373511,
      "shares": {
        "local": 57.11282410651717,
        "invited": 27.890679747722498,
        "traveler": 14.996496145760336,
        "inaccessible": 0.0,
        "known_total": 67.41415557112825
      },
      "top": [
        [
          "char_youmu_th07",
          489
        ],
        [
          "char_yuyuko_th07",
          326
        ],
        [
          "char_mystia_th08",
          175
        ]
      ]
    },
    "chireiden": {
      "candidates": 53,
      "rate": 28.849999999999998,
      "baseline": 31.8,
      "drop_pp": 2.950000000000003,
      "local_known_pct": 94.85094850948511,
      "shares": {
        "local": 80.01355013550136,
        "invited": 5.149051490514905,
        "traveler": 14.83739837398374,
        "inaccessible": 0.0,
        "known_total": 14.83739837398374
      },
      "top": [
        [
          "char_koishi_th11",
          466
        ],
        [
          "char_rin_th11",
          264
        ],
        [
          "char_utsuho_th11",
          246
        ]
      ]
    },
    "kasen": {
      "candidates": 27,
      "rate": 28.583333333333332,
      "baseline": 31.8,
      "drop_pp": 3.2166666666666686,
      "local_known_pct": 92.32394366197182,
      "shares": {
        "local": 65.49295774647888,
        "invited": 28.23943661971831,
        "traveler": 0.0,
        "inaccessible": 6.267605633802817,
        "known_total": 92.32394366197182
      },
      "top": [
        [
          "char_kasen",
          930
        ],
        [
          "char_reimu_th06",
          180
        ],
        [
          "char_suika_th075",
          115
        ]
      ]
    }
  },
  "single": {
    "hieda": {
      "candidates": 107,
      "picks": 1655,
      "owner": "char_akyuu",
      "top": [
        [
          "char_akyuu",
          641
        ],
        [
          "char_kosuzu",
          197
        ],
        [
          "char_keine_th06",
          97
        ]
      ],
      "local_top": [
        [
          "char_akyuu",
          641
        ]
      ],
      "owner_first": true
    },
    "aqshouse": {
      "candidates": 107,
      "picks": 1655,
      "owner": "char_akyuu",
      "top": [
        [
          "char_akyuu",
          641
        ],
        [
          "char_kosuzu",
          197
        ],
        [
          "char_keine_th06",
          97
        ]
      ],
      "local_top": [
        [
          "char_akyuu",
          641
        ]
      ],
      "owner_first": true
    },
    "kasen": {
      "candidates": 27,
      "picks": 1715,
      "owner": "char_kasen",
      "top": [
        [
          "char_kasen",
          930
        ],
        [
          "char_reimu_th06",
          180
        ],
        [
          "char_suika_th075",
          115
        ]
      ],
      "local_top": [
        [
          "char_kasen",
          930
        ]
      ],
      "owner_first": true
    }
  },
  "other": {
    "village_day": {
      "candidates": 413,
      "picks": 1929,
      "rate": 32.15
    },
    "shrine_day": {
      "candidates": 412,
      "picks": 1928,
      "rate": 32.13333333333333
    },
    "village_night": {
      "candidates": 419,
      "picks": 1925,
      "rate": 32.083333333333336
    },
    "eientei_night": {
      "candidates": 95,
      "picks": 1842,
      "rate": 30.7
    },
    "yuyuko_room": {
      "candidates": 97,
      "picks": 232,
      "rate": 3.8666666666666667
    },
    "hieda_bedroom": {
      "candidates": 101,
      "picks": 227,
      "rate": 3.783333333333333
    },
    "suzunaan_bedroom": {
      "candidates": 286,
      "picks": 518,
      "rate": 8.633333333333333
    }
  },
  "reachability": {
    "reachable": 66,
    "eligible": 66,
    "missing": []
  },
  "streak": {
    "bamboo": {
      "picks": 373,
      "max_consecutive_same": 1
    },
    "eientei": {
      "picks": 523,
      "max_consecutive_same": 1
    },
    "scarlet": {
      "picks": 388,
      "max_consecutive_same": 1
    },
    "hakugyokurou": {
      "picks": 387,
      "max_consecutive_same": 1
    },
    "chireiden": {
      "picks": 466,
      "max_consecutive_same": 1
    },
    "kasen": {
      "picks": 369,
      "max_consecutive_same": 1
    }
  }
}
STATS_FAILED=[]
EXIT=0
