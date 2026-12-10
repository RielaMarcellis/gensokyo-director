#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
《更真实的幻想乡：主动社交生态（Gensokyo Heartbeat）》
事件卡一键校验 + 模拟环境概率测试工具 v1.0（零第三方依赖，Python 3 直接运行）

功能合一：
1. 严格复刻 director_content.gd 源码白名单，检查 JSON 结构、字段名、类型、ID 合法性、禁足防线与角色存在性。
2. 复刻 notes.gd 500 字符上限检查，提前预警导演备注被截断的风险。
3. 复刻 director_engine.gd 精确抽签公式，逐张计算每张卡在真实环境中的抽出概率、预计隔几天触发一次。
4. 模拟 2000 个真实游戏日，检查一天触发几次、第几回合来人，并自动标出死卡/刷屏卡/幽灵卡。

用法示例：
  python3 gensokyo_director_card_tester.py \
      --events gensokyo_director_events_personal_v1.0.json \
      --chars gensokyo_director_characters_personal_v1.0.json \
      --preset mid --location human_village --pace medium
"""

import argparse
import json
import math
import os
import random
import re
import sys

# ==============================================================================
# 【模拟环境配置区】制卡前把这里的默认环境填好，改完保存即可直接重测
# ==============================================================================
SIM_ENV = {
    # 1. 游玩节奏与时间推进
    "wake_start_mins": 7 * 60,        # 清醒开始时间：07:00
    "wake_end_mins": 23 * 60,         # 就寝结束时间：23:00（全天 16 小时 = 960 分钟）
    "turns_per_day": 32,              # 真实一天平均聊天回合数
    "mins_per_turn_range": (20, 35),  # 每回合推进的游戏内分钟数区间
    "redline_block_prob": 0.25,       # 处于私室/战斗/3人拥挤被红线跳过的比例
    "sim_days": 2000,                 # 蒙特卡洛模拟天数（越大越稳）
    "rng_seed": 20261211,             # 固定随机种子，方便调参前后对比

    # 2. 导演全局频率档位（与 director_engine.gd 一致：[冷却分钟, 每日上限]）
    "pace_table": {
        "low": (360, 1),
        "medium": (180, 2),
        "high": (90, 3),
    },

    # 3. 存档人际预设（可按自己真实存档增删：char_id -> (好感度, 动态备忘条数)）
    "presets": {
        "early": {
            "desc": "开局第1天（3熟人，0约定）",
            "known": {
                "char_reimu_th06": (25.0, 3),
                "char_cirno_th06": (5.0, 1),
                "char_rinnosuke_th06": (10.0, 1),
            },
            "hooks": {},
        },
        "mid": {
            "desc": "中期第5天（原版14熟人 / 自用含MOD共17熟人，2条约定）",
            "known": {
                "char_reimu_th06": (60.0, 8),
                "char_eirin_th08": (50.0, 7),
                "char_suika_th075": (55.0, 6),
                "char_mystia_th08": (45.0, 5),
                "char_alice_th07": (40.0, 5),
                "char_aya_th09": (30.0, 3),
                "char_komachi_th09": (20.0, 2),
                "char_tewi_th08": (15.0, 2),
                "char_rinnosuke_th06": (25.0, 3),
                "char_cirno_th06": (20.0, 2),
                "char_sakuya_th06": (15.0, 2),
                "char_youmu_th07": (20.0, 2),
                "char_keine_th06": (25.0, 3),
                "char_mokou_th06": (15.0, 2),
                # 以下 3 位仅当角色表里存在时自动生效（自用版）
                "char_nitori_th09": (25.0, 3),
                "char_sanae_x1": (20.0, 2),
                "char_kasen": (25.0, 3),
            },
            "hooks": {
                "char_eirin_th08": 4,
                "char_suika_th075": 4,
            },
        },
    },

    # 4. 自动体检预警阈值
    "warn_over_dominant_pct": 12.0,   # 单卡触发占比超过此值提示“偏刷屏”
    "warn_ghost_egg_pct": 0.50,       # 熟人彩蛋卡低于此值提示“过于稀薄”
    "notes_char_budget": 460,         # notes.gd 500 字符上限留 40 字安全余量
}

# ==============================================================================
# 第一部分：严格复刻 director_content.gd 白名单校验 + notes.gd 预算校验
# ==============================================================================
POOL_KEYS = {"stranger_cap", "idle_share", "familiarity_half", "familiarity_floor"}
CARD_KEYS = {
    "type", "enabled", "base_weight", "salience", "cooldown_mins",
    "base_turns", "when", "weight_modifiers", "appointment"
}
WHEN_KEYS = {"need_met", "ids", "any_tags", "exclude_tags", "locations"}
DEFAULT_POOL = {
    "stranger_cap": 0.30,
    "idle_share": 0.15,
    "familiarity_half": 5.0,
    "familiarity_floor": 0.30,
}
DEFAULT_CARD = {
    "type": "visitor_arrival",
    "enabled": True,
    "base_weight": 24.0,
    "salience": 10,
    "cooldown_mins": 90,
    "base_turns": 5.0,
    "when": {},
    "weight_modifiers": [],
    "appointment": False,
}


def is_finite(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(float(v))


def is_ident(v):
    return isinstance(v, str) and 0 < len(v) <= 64 and bool(re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", v))


def check_strings(v, check_id=False):
    if not isinstance(v, list):
        return False
    for x in v:
        if not isinstance(x, str) or not x.strip():
            return False
        if check_id and not is_ident(x):
            return False
    return True


def validate_characters(char_doc):
    errors = []
    if not isinstance(char_doc, dict) or not isinstance(char_doc.get("characters"), dict):
        return ["角色文件缺少顶层 characters 对象"]
    if not isinstance(char_doc.get("trait_multipliers", {}), dict):
        errors.append("trait_multipliers 必须是对象")
    for cid, ex in char_doc["characters"].items():
        if not is_ident(cid):
            errors.append(f"非法角色 ID: {cid}")
        if not isinstance(ex, dict):
            errors.append(f"角色 {cid} 配置必须是对象")
            continue
        extra = set(ex.keys()) - {"tags", "trait_stay_mult"}
        if extra:
            errors.append(f"角色 {cid} 含白名单外字段: {sorted(extra)}")
        if not check_strings(ex.get("tags", [])):
            errors.append(f"角色 {cid} 的 tags 必须是非空字符串数组")
        mult = ex.get("trait_stay_mult", 1.0)
        if not is_finite(mult) or mult <= 0 or mult > 1000:
            errors.append(f"角色 {cid} 的 trait_stay_mult 非法: {mult}")
    return errors


def validate_and_resolve_events(ev_doc, char_doc):
    errors = []
    warnings = []
    if not isinstance(ev_doc, dict) or not isinstance(ev_doc.get("cards"), list):
        return ["事件文件缺少顶层 cards 数组"], [], None, []
    supplied = ev_doc.get("defaults", {})
    if not isinstance(supplied, dict):
        return ["defaults 必须是对象"], [], None, []
    bad_def = set(supplied.keys()) - (POOL_KEYS | CARD_KEYS)
    if bad_def:
        errors.append(f"defaults 含白名单外字段: {sorted(bad_def)}")

    pool = dict(DEFAULT_POOL)
    base_card = json.loads(json.dumps(DEFAULT_CARD))
    for k, v in supplied.items():
        if k in pool:
            if not is_finite(v):
                errors.append(f"defaults.{k} 必须是有限数字")
            else:
                pool[k] = float(v)
        else:
            base_card[k] = v

    if pool["familiarity_half"] <= 0 or not (0.0 <= pool["familiarity_floor"] <= 1.0):
        errors.append("defaults 中 familiarity_half 必须 > 0 且 familiarity_floor 在 [0, 1]")

    char_ids = set(char_doc.get("characters", {}).keys())
    resolved = []
    seen_ids = set()
    saliences = []

    for idx, raw in enumerate(ev_doc["cards"]):
        tag = f"cards[{idx}]"
        if not isinstance(raw, dict):
            errors.append(f"{tag} 必须是对象")
            continue
        extra = set(raw.keys()) - (CARD_KEYS | {"id", "title", "director_note"})
        if extra:
            errors.append(f"{tag} ({raw.get('id', '?')}) 含白名单外字段: {sorted(extra)}")
        c = json.loads(json.dumps(base_card))
        c.update(raw)
        w = json.loads(json.dumps(base_card.get("when", {})))
        if isinstance(raw.get("when"), dict):
            w.update(raw["when"])
        elif "when" in raw:
            errors.append(f"{tag} 的 when 必须是对象")
        c["when"] = w

        cid = c.get("id")
        if not is_ident(cid):
            errors.append(f"{tag} 的 id 非法（须为 <=64 ASCII 标识符）: {cid}")
        elif cid in seen_ids:
            errors.append(f"重复的事件卡 id: {cid}")
        else:
            seen_ids.add(cid)

        if c.get("type") not in ("visitor_arrival", "offstage"):
            errors.append(f"{cid}: type 必须是 visitor_arrival 或 offstage")
        if not isinstance(c.get("enabled"), bool) or not isinstance(c.get("appointment"), bool):
            errors.append(f"{cid}: enabled 和 appointment 必须是布尔值")
        note = c.get("director_note")
        if not isinstance(note, str) or not note.strip():
            errors.append(f"{cid}: director_note 不能为空")
        if "title" in c and not isinstance(c["title"], str):
            errors.append(f"{cid}: title 必须是字符串")

        for nk in ("base_weight", "salience", "cooldown_mins", "base_turns"):
            val = c.get(nk)
            if not is_finite(val) or abs(float(val)) > 1_000_000:
                errors.append(f"{cid}: {nk} 必须是合法数值")
        if is_finite(c.get("cooldown_mins")):
            cd = c["cooldown_mins"]
            if cd < 0 or cd != math.floor(cd):
                errors.append(f"{cid}: cooldown_mins 必须是非负整数")
        if is_finite(c.get("base_turns")) and c["base_turns"] < 0:
            errors.append(f"{cid}: base_turns 不能为负")

        bad_when = set(w.keys()) - WHEN_KEYS
        if bad_when:
            errors.append(f"{cid}: when 含白名单外字段: {sorted(bad_when)}")
        if not isinstance(w.get("need_met", False), bool):
            errors.append(f"{cid}: when.need_met 必须是布尔值")
        for wk in ("ids", "any_tags", "exclude_tags", "locations"):
            if wk in w and not check_strings(w[wk], check_id=(wk == "ids")):
                errors.append(f"{cid}: when.{wk} 格式非法")
        if c.get("type") == "visitor_arrival" and "禁足" not in w.get("exclude_tags", []):
            warnings.append(f"{cid}: 访客卡的 exclude_tags 缺少「禁足」，空壳卡或禁足角色可能上门！")
        for target_cid in w.get("ids", []):
            if target_cid not in char_ids:
                errors.append(f"{cid}: when.ids 引用了角色表中不存在的 ID -> {target_cid}")

        mods = c.get("weight_modifiers")
        if not isinstance(mods, list):
            errors.append(f"{cid}: weight_modifiers 必须是数组")
        else:
            for m in mods:
                if not isinstance(m, dict) or set(m.keys()) - {"op", "val", "if_tag"}:
                    errors.append(f"{cid}: weight_modifiers 含非法项 {m}")
                elif m.get("op") not in ("add", "factor") or not is_finite(m.get("val")):
                    errors.append(f"{cid}: weight_modifiers 数值或 op 非法 {m}")

        # notes.gd 500 字符截断预算检查
        if isinstance(note, str):
            sample_body = (
                "【幻想乡动势·仅本回合】射命丸文先开口，把全名和第一句对白放在一处，在 cast_sync_cast 中列出 char_aya_th09。"
                "两人已有交集，可接续已有的话头，不凭空编旧事。"
                + (
                    "若形成了具体约定，请在回复 JSON 的 state_and_memory_updates.add_memory_hooks 中记录一条；随口说说不算约定。"
                    if c.get("appointment") else ""
                )
                + note.replace("{char_name}", "射命丸文")
            )
            jlen = len(json.dumps(sample_body, ensure_ascii=False))
            if jlen > SIM_ENV["notes_char_budget"]:
                warnings.append(f"{cid}: 拼接后指令长度 {jlen} 字符，接近或超过 notes.gd 500 字符上限，建议精简 director_note")

        if c.get("enabled") and is_finite(c.get("salience")):
            saliences.append((cid, float(c["salience"])))
        resolved.append(c)

    if saliences:
        max_sal = max(s for _, s in saliences)
        for cid, s in saliences:
            if s < max_sal - 10.0:
                warnings.append(
                    f"{cid}: salience={s:g} 比最高值 {max_sal:g} 低超过 10 分，只要高分卡不在冷却就会把本卡清出抽签池"
                )

    return errors, warnings, pool, resolved


# ==============================================================================
# 第二部分：精确复刻 director_engine.gd 抽签公式与真实一天节奏模拟
# ==============================================================================
def modified_weight(base_v, mods, tags):
    w = base_v
    for m in mods:
        if "if_tag" in m and m["if_tag"] not in tags:
            continue
        if m["op"] == "add":
            w += m["val"]
        elif m["val"] == 0:
            return 0.0
        else:
            w *= m["val"]
    return max(0.0, min(1000.0, w))


def build_people(char_doc, preset_key):
    preset = SIM_ENV["presets"][preset_key]
    known_map = preset["known"]
    people = {}
    for cid, c in char_doc["characters"].items():
        if cid in known_map:
            aff, memos = known_map[cid]
            people[cid] = {"tags": list(c.get("tags", [])), "known": True, "affection": aff, "memos": memos}
        else:
            people[cid] = {"tags": list(c.get("tags", [])), "known": False, "affection": 0.0, "memos": 0}
    hooks = {k: v for k, v in preset["hooks"].items() if k in people}
    return people, hooks, preset["desc"]


def evaluate_pool(people, hooks, pool_opts, cards, location):
    candidates = []
    highest = -1e9
    for c in cards:
        if not c["enabled"]:
            continue
        cond = c["when"]
        if "locations" in cond and location not in cond["locations"]:
            continue
        targets = [""] if c["type"] == "offstage" else sorted(people.keys())
        for cid in targets:
            p = people.get(cid, {})
            if "ids" in cond and cid not in cond["ids"]:
                continue
            if cond.get("need_met", False) and not p.get("known", False):
                continue
            tags = p.get("tags", [])
            if "any_tags" in cond and not any(t in tags for t in cond["any_tags"]):
                continue
            if any(t in tags for t in cond.get("exclude_tags", [])):
                continue
            memos = p.get("memos", 0)
            f = memos / (memos + pool_opts["familiarity_half"]) if memos > 0 else 0.0
            a = p.get("affection", 0.0)
            met = p.get("known", False)
            group = "offstage" if not cid else ("known" if met else "stranger")
            w = float(c["base_weight"])
            if cid:
                lerp_f = pool_opts["familiarity_floor"] + (1.0 - pool_opts["familiarity_floor"]) * f
                aff_mult = 1.0 + 0.5 * max(-1.0, min(1.0, a / 100.0))
                w *= lerp_f * aff_mult
            w = modified_weight(w + hooks.get(cid, 0), c["weight_modifiers"], tags)
            if w <= 0:
                continue
            highest = max(highest, float(c["salience"]))
            candidates.append({
                "card_id": c["id"], "cid": cid, "group": group,
                "salience": float(c["salience"]), "weight": w
            })
    rows = [r for r in candidates if r["salience"] >= highest - 10.0]
    known_w = sum(r["weight"] for r in rows if r["group"] == "known")
    stranger_w = sum(r["weight"] for r in rows if r["group"] == "stranger")
    scale = (
        min(1.0, pool_opts["stranger_cap"] * known_w / stranger_w)
        if known_w > 0 and stranger_w > 0 else 1.0
    )
    for r in rows:
        if r["group"] == "stranger":
            r["weight"] *= scale
    active = sum(r["weight"] for r in rows)
    share = max(0.0, min(1.0, pool_opts["idle_share"]))
    idle = active * share / (1.0 - share) if share < 1.0 else 0.0
    total = active + idle
    return rows, active, total, scale


def simulate_real_days(pace_key, idle_share):
    rng = random.Random(SIM_ENV["rng_seed"])
    cd_mins, daily_cap = SIM_ENV["pace_table"][pace_key]
    n_days = SIM_ENV["sim_days"]
    daily_counts, first_turns, second_turns = [], [], []
    for _ in range(n_days):
        t = SIM_ENV["wake_start_mins"]
        next_ok = 0
        today = 0
        for turn in range(1, SIM_ENV["turns_per_day"] + 1):
            t += rng.randint(*SIM_ENV["mins_per_turn_range"])
            if t >= SIM_ENV["wake_end_mins"]:
                break
            if rng.random() < SIM_ENV["redline_block_prob"]:
                continue
            if t < next_ok or today >= daily_cap:
                continue
            if rng.random() >= idle_share:
                today += 1
                next_ok = t + cd_mins
                if today == 1:
                    first_turns.append(turn)
                elif today == 2:
                    second_turns.append(turn)
        daily_counts.append(today)
    return {
        "avg_triggers": sum(daily_counts) / n_days,
        "zero_pct": daily_counts.count(0) / n_days * 100.0,
        "cap_pct": sum(1 for x in daily_counts if x >= daily_cap) / n_days * 100.0,
        "avg_first_turn": sum(first_turns) / len(first_turns) if first_turns else 0.0,
        "avg_second_turn": sum(second_turns) / len(second_turns) if second_turns else 0.0,
        "daily_cap": daily_cap,
    }


def main():
    parser = argparse.ArgumentParser(description="幻想乡导演事件卡一键校验与模拟测试工具")
    parser.add_argument("--events", required=True, help="events.json 路径")
    parser.add_argument("--chars", required=True, help="characters.json 路径")
    parser.add_argument("--preset", default="mid", choices=list(SIM_ENV["presets"].keys()), help="存档预设: early 或 mid")
    parser.add_argument("--location", default="human_village", help="测试所在地点节点 ID（默认 human_village）")
    parser.add_argument("--pace", default="medium", choices=["low", "medium", "high"], help="导演频率档位")
    args = parser.parse_args()

    ev_doc = json.load(open(args.events, encoding="utf-8"))
    char_doc = json.load(open(args.chars, encoding="utf-8"))

    print("=========================================================================")
    print(f"事件卡校验与模拟测试报告 | 事件表: {os.path.basename(args.events)}")
    print("=========================================================================")

    c_errs = validate_characters(char_doc)
    e_errs, e_warns, pool_opts, cards = validate_and_resolve_events(ev_doc, char_doc)

    if c_errs or e_errs:
        print("[失败] 发现格式/白名单错误（游戏将拒收此配置）：")
        for err in c_errs + e_errs:
            print("  ✗", err)
        sys.exit(1)

    print(f"[通过] 白名单校验 & notes.gd 预算检查全部通过（共 {len(cards)} 张事件卡，{len(char_doc['characters'])} 名角色）")
    if e_warns:
        print("[提醒]")
        for w in e_warns:
            print("  !", w)

    people, hooks, preset_desc = build_people(char_doc, args.preset)
    active_chars = sum(1 for p in people.values() if "禁足" not in p["tags"])
    known_chars = sum(1 for p in people.values() if p["known"] and "禁足" not in p["tags"])
    print(f"\n[模拟环境] {preset_desc} | 地点={args.location} | 可活动角色={active_chars}（其中熟人={known_chars}）")
    print(f"[全局参数] 留白率(idle_share)={pool_opts['idle_share']:.2f} | 生面孔封顶(stranger_cap)={pool_opts['stranger_cap']:.2f} | 频率档位={args.pace}")

    day_stat = simulate_real_days(args.pace, pool_opts["idle_share"])
    print(
        f"[一天体感] 日均触发 {day_stat['avg_triggers']:.2f} 次（上限 {day_stat['daily_cap']} 次，零事件天 {day_stat['zero_pct']:.1f}%）"
        f" | 第1次平均第 {day_stat['avg_first_turn']:.1f} 回合"
        + (f" | 第2次平均第 {day_stat['avg_second_turn']:.1f} 回合" if day_stat["avg_second_turn"] > 0 else "")
    )

    rows, active, total, scale = evaluate_pool(people, hooks, pool_opts, cards, args.location)
    by_card = {}
    for r in rows:
        by_card[r["card_id"]] = by_card.get(r["card_id"], 0.0) + r["weight"]

    print(f"\n[全卡概率明细]（生面孔压缩系数={scale:.3f}）")
    print(f"{'中文标题（id）':34s} | {'触发占比':>8s} | {'含留白单抽':>9s} | {'预计间隔':>9s} | 状态")
    print("-" * 82)
    cat_sum = {"motive": 0.0, "egg": 0.0, "offstage": 0.0}
    audit_notes = []

    for c in cards:
        cid = c["id"]
        w = by_card.get(cid, 0.0)
        p_cond = (w / active * 100.0) if active > 0 else 0.0
        p_raw = (w / total * 100.0) if total > 0 else 0.0
        exp_days = (1.0 / (day_stat["avg_triggers"] * (w / active))) if (w > 0 and day_stat["avg_triggers"] > 0) else float("inf")
        days_str = f"{exp_days:.1f}天" if w > 0 else "不可触发"

        status = "正常"
        if w == 0:
            status = "锁定/禁足"
        elif p_cond > SIM_ENV["warn_over_dominant_pct"]:
            status = "偏高频"
            audit_notes.append(f"{c.get('title', cid)}({cid}) 占比 {p_cond:.1f}% 偏高")
        elif c["when"].get("ids") and all(people.get(x, {}).get("known", False) for x in c["when"]["ids"]):
            if p_cond < SIM_ENV["warn_ghost_egg_pct"]:
                status = "偏稀薄"
                audit_notes.append(f"{c.get('title', cid)}({cid}) 熟人彩蛋仅 {p_cond:.2f}%，建议提高 base_weight")
        elif c["when"].get("ids"):
            status = "生面孔"

        label = f"{c.get('title', '')}（{cid}）"
        print(f"{label:34s} | {p_cond:7.2f}% | {p_raw:8.2f}% | {days_str:>9s} | {status}")

        if cid.startswith("motive_"):
            cat_sum["motive"] += p_cond
        elif c["type"] == "offstage":
            cat_sum["offstage"] += p_cond
        else:
            cat_sum["egg"] += p_cond

    print("-" * 82)
    print(f"[分类占比] 动机卡={cat_sum['motive']:.1f}% | 彩蛋卡={cat_sum['egg']:.1f}% | 场外动静={cat_sum['offstage']:.1f}%")
    if audit_notes:
        print("[体检提示]")
        for n in audit_notes:
            print("  *", n)
    else:
        print("[体检结论] 全部卡片权重分布均衡，无死卡或刷屏风险。")


if __name__ == "__main__":
    main()
