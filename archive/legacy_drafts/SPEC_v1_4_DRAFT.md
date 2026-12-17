# SPEC_v1_4_DRAFT.md（Stage 1.2 行业调研汇总与待拍板决策清单）

> 状态：**草稿（仅作 Stage 1.2 调研沉淀与 Stage 1.3 `grill-me` 拍板底稿，尚未定稿）**  
> 最终定稿将物理拆分为两份独立文档：**`SPEC_v1_4_ENGINE.md`（L3 引擎规则与持久化）** 与 **`SPEC_v1_4_CONTENT_PACK.md`（191 卡内容包 Schema 与文案规范）**。

---

## 一、Stage 1.2 并行行业调研核心结论

### 1. 双轨事件池与节奏控制
- **行业共识**：*Crusader Kings 3*（[Event Modding](https://ck3.paradoxwikis.com/Event_modding)、[Story Cycles](https://ck3.paradoxwikis.com/Story_cycles_modding)）、*RimWorld*（[Storyteller OnOffCycle](https://steamcommunity.com/app/294100/discussions/0/3039354735022759348/)）、*Hades*（[Dialogue Priority Buckets](https://www.christi-kerr.com/post/how-the-dialogue-system-in-hades-rewards-failure)）均将角色专属/长线剧情池与通用日常池**物理分轨**；*Wildermyth*（[Event Wiki](https://wildermyth.com/wiki/Event)）把 Hook 专属任务独立控频，而其未拆分的探索池已出现明显池稀释。
- **单池混抽的 3 个死穴**：191 张卡混入 27 张日常卡单池会引发**池稀释**、**权重通胀**、以及**热点地点专属卡饿死日常卡**。
- **冷却反直觉陷阱**：纯共享 `idle_turns` 会导致日常卡抢走冷却、让窄条件专属卡永远撞不上；纯分轨无全局短间隔又会连发轰炸。成熟解是**分轨独立日配额 + Track B 可穿透日常普通冷却 + 触发后重置全局短缓冲**。
- **限次事件与 `trim()` 裁剪**：日志截断会破坏全量回放（[Event Sourcing & Snapshots](https://firstprinciplesengineering.tech/01-fundamentals/01-concepts/02-architecture/02-event-sourcing-cqrs)）。永久限次（`max_triggers`）必须使用**永不裁剪的持久化计数表 + 已折叠日志水位线（或永久增量表与近期记录解耦）**，不能只靠裁剪后的 `s.records` 反推。

### 2. 多角色同框、引擎/内容包解耦与 Schema 安全
- **主角锁死 + 微场景在场**：*Wildermyth*（[Comic Editor Reference](https://wildermyth.com/wiki/Comic_Editor_Reference)、[Targets & Scoring](https://wildermyth.com/wiki/Targets_and_Scoring_Guide)）先锁主角并自动对配角施加互斥约束防串台；在场校验按精确交互场景收窄防跨房假在场；配角拆为**必选（缺人硬拦截）**与**可选（缺人自动回落单人变体，参考 [Valve GDC 2012](https://cdn.akamai.steamstatic.com/apps/valve/2012/GDC2012_Ruskin_Elan_DynamicDialog.pdf)）**。
- **参数单一真源**：*CK3*（[Script values](https://ck3.paradoxwikis.com/Script_values)）把数值常量全部收口到统一配置表。191 张卡的 JSON **禁用裸 `base_weight` 与 `cooldown_mins`**，只声明语义档位（如 `rarity_tier` / `cadence_tier`），具体数值由引擎侧唯一配置表翻译。
- **防变体绕过与 Fail-Closed**：参考 *Factorio*（[Data Lifecycle](https://lua-api.factorio.com/latest/auxiliary/data-lifecycle.html)）启动期 Schema 白名单剥离——`variants` 只允许覆盖纯表现层字段（文案/提示词），严禁覆盖 `actor`、`co_present`、`max_triggers` 或配额门槛；任何缺失/损坏字段或探针未就绪一律按 `pending` 拒收。

---

## 二、Stage 1.3 待逐条拍板的核心架构决策（共 4 题）

1. **Q1（双轨抽签通道）**：两阶段独立通道（先判 Track B 资格与配额，未中再降级 Track A） vs 单池拉高权重混抽？
2. **Q2（节奏冷却与日上限）**：分轨独立日上限 + Track B 穿透日常普通冷却但保留全局短缓冲 vs 严格共享现有 `idle_turns`？
3. **Q3（永久限次 `max_triggers` 持久化）**：新增永不裁剪的持久化 `card_triggers` 计数表（与 `trim()` 解耦，`void_pending` 时精确扣减） vs 扩大 `s.records` 保留窗口？
4. **Q4（同框校验与参数单一真源）**：`co_present` 强制精确同场景/立绘在场校验 + `variants` 仅限表现层 + 191 卡禁用裸数字改用档位标签统一查配置表？
