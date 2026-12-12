"""只做协议转换：用交货模拟器的慢速路径计算 Godot 发来的合成快照。"""
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import gensokyo_director_card_tester as rules


def evaluate(data):
    cases = []
    for snap in data["snapshots"]:
        here = rules.roaming_here(data["plan"], snap["location"], snap["mins"])
        pool = rules.build_pool(dict(snap, roaming_here=here), data["ledger"], data["events"])
        rows = {r["card"]["id"] + "/" + r["cid"]:
                {k: r[k] for k in ("weight", "pre_scene", "scene_mult", "budget", "relation", "roam",
                                   "world_mult", "remote", "explore", "cluster")}
                for r in pool["rows"]}
        cases.append(dict(rows=rows, here=here, skipped=pool["skipped"], floor=pool["floor"],
                          p_roll=pool["p_roll"], total=pool["total"],
                          **{k: pool[k] for k in ("early_bonus",) if k in pool}))
    clock = []
    idle = 0
    for kind in data["turns"]:
        idle = rules.idle_next(idle, kind)
        clock.append([idle, *(rules.pace_block(idle, 0, f) for f in ("low", "medium", "high"))])
    return {"cases": cases, "clock": clock}


if __name__ == "__main__":
    fixture = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    print(json.dumps(evaluate(fixture), ensure_ascii=True, allow_nan=False))
