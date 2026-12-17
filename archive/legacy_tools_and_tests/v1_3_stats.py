#!/usr/bin/env python3
"""v1.3-unified-r3 真实 67 人 power_tier 的 3 种子 × 2000 抽统计底线。只读。"""
from __future__ import annotations

import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import gensokyo_director_card_tester as t  # noqa: E402

SEEDS = (42, 2026, 7777)
DRAWS = 2000
DAY = 5
MULTI = [
    ("bamboo_forest_of_the_lost", "bamboo", "", "public", "outdoor", 600, 31.8),
    ("eientei", "eientei", "", "public", "outdoor", 600, 31.9),
    ("scarlet_devil_mansion_interior", "scarlet", "", "public", "indoor", 600, 31.8),
    ("hakugyokurou", "hakugyokurou", "", "public", "outdoor", 600, 31.8),
    ("chireiden", "chireiden", "", "public", "outdoor", 600, 31.8),
    ("kasen_palace", "kasen", "", "public", "outdoor", 600, 31.8),
]
SINGLE = [
    ("hieda_residence", "hieda", "", "public", "outdoor", 600, "char_akyuu"),
    ("thwiki_aqshouse", "aqshouse", "", "public", "outdoor", 600, "char_akyuu"),
    ("kasen_palace", "kasen", "", "public", "outdoor", 600, "char_kasen"),
]
OTHER = [
    ("human_village", "village_day", "", "public", "outdoor", 600),
    ("hakurei_shrine", "shrine_day", "", "public", "outdoor", 600),
    ("human_village", "village_night", "", "public", "outdoor", 1350),
    ("eientei", "eientei_night", "", "public", "outdoor", 67),
    ("hakugyokurou", "yuyuko_room", "幽幽子的本殿私室", "other_private", "indoor", 600),
    ("hieda_residence", "hieda_bedroom", "稗田邸·阿求的卧室", "other_private", "indoor", 1320),
    ("suzunaan", "suzunaan_bedroom", "铃奈庵·小铃的卧室", "other_private", "indoor", 1320),
]


def load_inputs():
    chars_doc = json.loads((ROOT / "research/_local_v1_1/gensokyo_director_characters_v1.1_personal.json").read_text(encoding="utf-8"))
    ev_doc = json.loads((ROOT / "research/_local_v1_1/gensokyo_director_events_v1.1_personal.json").read_text(encoding="utf-8"))
    _, _, chars = t.validate_characters(chars_doc)
    chars = {cid: c for cid, c in chars.items() if cid in t.POWER_TIERS}
    fatal, card_err, warns, pool, cards, bad = t.validate_and_resolve_events(ev_doc, set(chars))
    if fatal or card_err:
        raise SystemExit(f"events invalid: fatal={fatal} cards={card_err[:5]} bad={bad[:5]}")
    people, hooks, _plan = t.build_people(chars, "mid")
    return chars, people, hooks, {"pool": pool, "cards": cards}


def snapshot(people, hooks, node, spot, scene_type, indoor, owner, mins):
    total = DAY * 1440 + mins
    return {
        "key": "v13stats", "day": DAY, "mins": mins, "hist": 0, "total": total,
        "time_slot": t.slot_of(mins), "location": node, "spot": spot,
        "scene_type": scene_type, "indoor_state": indoor, "room_owner_id": owner,
        "people": people, "hook_scores": hooks, "played": "", "companions": [], "portraits": {},
        "departed": [], "can_arrive": True, "reserved": {}, "char_until": {},
        "nodes": t.STORE_DEFAULTS["nodes"], "immersion": t.STORE_DEFAULTS["immersion"],
        "roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {},
        "remote": t.remote_snapshot({}), "world": t.world_snapshot(), "ineligible": {},
    }


def draw_rate(people, hooks, events, node, spot, scene_type, indoor, owner, mins):
    s = snapshot(people, hooks, node, spot, scene_type, indoor, owner, mins)
    pool = t.build_pool(s, t.fresh_b(), events)
    picks = []
    for seed in SEEDS:
        rng = random.Random(seed)
        for _ in range(DRAWS):
            res = t.draw(pool, rng)
            if "pick" in res:
                picks.append(res["pick"])
    candidates = [r for r in pool["rows"] if r.get("cid")]
    return pool, candidates, picks


def reachability(people, hooks, events):
    nodes = t.STORE_DEFAULTS["nodes"]
    reachable = set()
    for cid, p in people.items():
        if "禁足" in (p.get("tags") or []):
            continue
        for node in nodes:
            for mins in (600, 1320):
                s = snapshot(people, hooks, node, "", "public", "outdoor", "", mins)
                state = t.presence_of(cid, p, s)
                if state in ("local", "invited", "traveler"):
                    reachable.add(cid)
                    break
            if cid in reachable:
                break
    eligible = {cid for cid, p in people.items() if "禁足" not in (p.get("tags") or [])}
    return len(reachable), len(eligible), sorted(eligible - reachable)


def cooldown_streak(people, hooks, events, node, spot, scene_type, indoor, owner, mins):
    b = t.fresh_b()
    total = DAY * 1440 + mins
    last_cid, run, max_run = "", 0, 0
    picks = 0
    rng = random.Random(SEEDS[0])
    for i in range(DRAWS):
        s = snapshot(people, hooks, node, spot, scene_type, indoor, owner, (mins + i * 30) % 1440)
        s["total"] = total
        pool = t.build_pool(s, b, events)
        res = t.draw(pool, rng)
        if "pick" not in res:
            last_cid = ""
            run = 0
            total += 30
            continue
        row = res["pick"]
        cid = row.get("cid", "")
        picks += 1
        if cid == last_cid and cid:
            run += 1
        else:
            run = 1
            last_cid = cid
        max_run = max(max_run, run)
        if cid:
            b["char_until"][cid] = total + t.ENGINE["CHAR_COOLDOWN"]
            b["recent_cast"].append(cid)
            b["recent_cast"] = b["recent_cast"][-10:]
        b["card_until"][row["card"]["id"]] = total + int(row["card"].get("cooldown_mins", 0))
        total += 30
    return picks, max_run


def main():
    chars, people, hooks, events = load_inputs()
    print(f"roster={len(chars)} nodes={len(t.STORE_DEFAULTS['nodes'])} events={len(events['cards'])}")
    result = {"roster": len(chars), "nodes": len(t.STORE_DEFAULTS["nodes"]), "events": len(events["cards"]),
              "seeds": list(SEEDS), "draws_per_seed": DRAWS, "multi": {}, "single": {}, "other": {},
              "reachability": {}, "streak": {}}

    for node, label, spot, stype, indoor, mins, baseline in MULTI:
        pool, cands, picks = draw_rate(people, hooks, events, node, spot, stype, indoor, "", mins)
        rate = len(picks) / (len(SEEDS) * DRAWS) * 100
        char_picks = [r for r in picks if r.get("cid")]
        local_known = sum(1 for r in char_picks
                          if r.get("presence") == "local" or (people.get(r.get("cid"), {}).get("known") is True))
        shares = {k: sum(1 for r in char_picks if r.get("presence") == k) / len(char_picks) * 100 if char_picks else 0.0
                  for k in ("local", "invited", "traveler", "inaccessible")}
        shares["known_total"] = sum(1 for r in char_picks
                                    if people.get(r.get("cid"), {}).get("known") is True) / len(char_picks) * 100 if char_picks else 0.0
        top = {}
        for r in picks:
            cid = r.get("cid", "")
            if cid:
                top[cid] = top.get(cid, 0) + 1
        result["multi"][label] = {"candidates": len(cands), "rate": rate, "baseline": baseline,
                                  "drop_pp": baseline - rate, "local_known_pct": local_known / len(char_picks) * 100 if char_picks else 0,
                                  "shares": shares, "top": sorted(top.items(), key=lambda kv: -kv[1])[:3]}

    for node, label, spot, stype, indoor, mins, owner in SINGLE:
        pool, cands, picks = draw_rate(people, hooks, events, node, spot, stype, indoor, owner, mins)
        top = {}
        for r in picks:
            cid = r.get("cid", "")
            if cid:
                top[cid] = top.get(cid, 0) + 1
        order = sorted(top.items(), key=lambda kv: -kv[1])
        local_top = {}
        for r in picks:
            if r.get("presence") == "local" and r.get("cid"):
                local_top[r["cid"]] = local_top.get(r["cid"], 0) + 1
        local_order = sorted(local_top.items(), key=lambda kv: -kv[1])
        result["single"][label] = {"candidates": len(cands), "picks": len(picks),
                                   "owner": owner, "top": order[:3],
                                   "local_top": local_order[:3],
                                   "owner_first": bool(local_order and local_order[0][0] == owner)}

    for node, label, spot, stype, indoor, mins in OTHER:
        pool, cands, picks = draw_rate(people, hooks, events, node, spot, stype, indoor, "", mins)
        result["other"][label] = {"candidates": len(cands), "picks": len(picks),
                                  "rate": len(picks) / (len(SEEDS) * DRAWS) * 100}

    reach, eligible, missing = reachability(people, hooks, events)
    result["reachability"] = {"reachable": reach, "eligible": eligible, "missing": missing}

    for node, label, spot, stype, indoor, mins, baseline in MULTI:
        picks, max_run = cooldown_streak(people, hooks, events, node, spot, stype, indoor, "", mins)
        result["streak"][label] = {"picks": picks, "max_consecutive_same": max_run}

    print(json.dumps(result, ensure_ascii=False, indent=2))
    failed = []
    for label, row in result["multi"].items():
        if row["candidates"] <= 0:
            failed.append(f"baseline1 empty {label}")
        if row["drop_pp"] >= 5.0:
            failed.append(f"baseline1 drop {label} {row['drop_pp']:.2f}pp")
        if row["local_known_pct"] < 55.0:
            failed.append(f"baseline3 multi {label} {row['local_known_pct']:.1f}%")
    for label, row in result["single"].items():
        if not row["owner_first"]:
            failed.append(f"baseline3 single {label} owner not first among local")
    if result["reachability"]["reachable"] != result["reachability"]["eligible"]:
        failed.append(f"baseline2 reachability {result['reachability']}")
    for label, row in result["streak"].items():
        if row["max_consecutive_same"] > 1:
            failed.append(f"baseline4 streak {label} {row['max_consecutive_same']}")
    print("STATS_FAILED=" + json.dumps(failed, ensure_ascii=False))
    raise SystemExit(0 if not failed else 1)


if __name__ == "__main__":
    main()
