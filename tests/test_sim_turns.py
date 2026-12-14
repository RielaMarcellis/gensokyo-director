"""用固定宿主时间和一道红线验证模拟器，与随机拟合结果独立。"""
from unittest import TestCase
from unittest.mock import patch
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import gensokyo_director_card_tester as sim


class SimulationTurns(TestCase):
    def test_arrival_clock_redline_and_farewell(self):
        class Clock:
            turn = 0

            def randint(self, lo, hi):
                self.turn += 1
                return 30

            def random(self):
                return 0.0 if self.turn == 6 else 0.9

        class Pool:
            def build(self, total, slot, ledger, roam, frequency="", roam_else=None, resting=None):
                observed.append((clock.turn, total, ledger["char_until"].get("guest")))
                return {}

        clock, observed = Clock(), []
        visit = {"cid":"guest", "group":"known", "budget":2, "card":{"id":"v", "cooldown_mins":30}}
        with patch.object(sim.random, "Random", return_value=clock), patch.dict(sim.SIM_ENV, turns_per_day=10), \
                patch.object(sim, "draw", side_effect=lambda *_: {"pick":visit} if clock.turn == 1 else {"reason":"floor"}):
            result = sim.simulate_days({"public":Pool()}, {}, [], "high", 1, 1)
        # 1 到场，2 红线，随后对话到告辞；退场后第 3 个空闲回合起恢复尝试。
        self.assertEqual([t for t, _, _ in observed], [1, 9, 10])
        self.assertGreaterEqual(observed[-1][2], observed[0][1] + 180)
        self.assertEqual(result["stats"]["redline"], 1)

    def test_time_slots(self):
        bounds = [(0,"night"),(359,"night"),(360,"morning"),(659,"morning"),(660,"noon"),
                  (839,"noon"),(840,"afternoon"),(1019,"afternoon"),(1020,"evening"),
                  (1259,"evening"),(1260,"night"),(1439,"night")]
        self.assertEqual([sim.slot_of(t) for t, _ in bounds], [v for _, v in bounds])

    def test_bind_nodes(self):
        groups = {"suzunaan":["char_kosuzu"], "hieda_residence":["char_akyuu"],
                  "scarlet_devil_mansion_interior":["char_sakuya_th06","char_remilia_th06","char_patchouli_th06"],
                  "scarlet_devil_mansion_gate":["char_meiling_th06"], "magic_forest":["char_marisa_th06","char_alice_th07"]}
        for node, ids in groups.items():
            for cid in ids:
                self.assertEqual(sim.SIM_ENV["bind_nodes"][cid], node)
