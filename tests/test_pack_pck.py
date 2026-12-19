"""正式包只可由通过检查的候选包替换，并验证 full / lite 双变体清单隔离。"""
from contextlib import redirect_stdout
from importlib.util import module_from_spec, spec_from_file_location
from io import StringIO
import json
from pathlib import Path
import struct
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

spec = spec_from_file_location("pack_pck", Path(__file__).resolve().parents[1] / "tools/pack_pck.py")
pack_pck = module_from_spec(spec)
spec.loader.exec_module(pack_pck)


def _list_pck_paths(raw: bytes) -> list[str]:
    _, _, _, _, _, _, _, directory = pack_pck.HEADER.unpack_from(raw)
    pos = directory
    count, = struct.unpack_from("<I", raw, pos)
    pos += 4
    paths: list[str] = []
    for _ in range(count):
        length, = struct.unpack_from("<I", raw, pos)
        pos += 4
        paths.append(raw[pos:pos + length].rstrip(b"\x00").decode("utf-8"))
        pos += length + 36
    return paths


class PackPckTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.enterContext(patch.object(pack_pck, "ROOT", self.root))
        self.enterContext(patch.object(sys, "argv", ["pack_pck.py"]))
        self.enterContext(redirect_stdout(StringIO()))
        self.out = self.root / pack_pck.OUTPUT
        self.out_lite = self.root / pack_pck.OUTPUT_LITE
        for name in pack_pck.FILES:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            if name == "modmeta/mod.json":
                path.write_text(json.dumps({"id": "GensokyoDirector", "version": "1.2.2", "description": "desc"}), encoding="utf-8")
            elif name == pack_pck.TEMPLATE_FILE:
                path.write_text(json.dumps({"header": "【模板】", "tones": {"熟人": "示例"}}, ensure_ascii=False), encoding="utf-8")
            elif name == "mods/gensokyo_director/defaults/taste_fallback_db.json":
                path.write_text(json.dumps({"schema_version": "1", "archetype_defaults": {}, "id_alias_map": {}, "profiles": {}}), encoding="utf-8")
            elif name == "mods/gensokyo_director/defaults/indoor_spots.json":
                path.write_text(json.dumps({"INDOOR_NODES": {}, "PRIVATE_KEYWORDS": []}), encoding="utf-8")
            elif name in ("mods/gensokyo_director/defaults/node_overrides.json", "mods/gensokyo_director/defaults/room_owners.json"):
                path.write_text(json.dumps({"hakurei_shrine": {}}), encoding="utf-8")
            else:
                path.write_bytes(b"extends Node\n")
        chars_src = self.root / pack_pck.DEFAULT_PACK_FILES["mods/gensokyo_director/defaults/gensokyo_director_characters.json"]
        chars_src.parent.mkdir(parents=True, exist_ok=True)
        chars_src.write_text(json.dumps({"characters": {f"char_{i}": {} for i in range(37)}}), encoding="utf-8")
        events_src = self.root / pack_pck.DEFAULT_PACK_FILES["mods/gensokyo_director/defaults/gensokyo_director_events.json"]
        events_src.write_text(json.dumps({"cards": [{"id": f"card_{i}"} for i in range(22)]}), encoding="utf-8")

    def reject_private_payload(self):
        source = self.root / pack_pck.FILES[0]
        # 合成命中样本，只生成在隔离临时目录，不回显匹配内容。
        source.write_bytes(b"extends Node\n# " + b"auth" + b".json\n")
        with self.assertRaisesRegex(ValueError, "隐私检测命中"):
            pack_pck.main()

    def test_rejected_input_preserves_existing_output(self):
        pack_pck.main()
        previous = self.out.read_bytes()
        previous_mtime = self.out.stat().st_mtime_ns
        self.reject_private_payload()
        self.assertTrue(self.out.read_bytes() == previous, "隐私拒绝后正式包字节改变")
        self.assertEqual(self.out.stat().st_mtime_ns, previous_mtime)
        self.assertEqual([entry.name for entry in self.out.parent.iterdir()], [self.out.name])

    def test_rejected_input_leaves_no_first_output(self):
        self.reject_private_payload()
        self.assertEqual([entry.name for entry in self.out.parent.iterdir()], [], "隐私拒绝后不留下正式包或暂存包")

    def test_all_variants_contents(self):
        with patch.object(sys, "argv", ["pack_pck.py", "--variant", "all"]):
            pack_pck.main()
        full_paths = _list_pck_paths(self.out.read_bytes())
        lite_paths = _list_pck_paths(self.out_lite.read_bytes())
        self.assertEqual(len(full_paths), len(pack_pck.FILES) + 2)
        self.assertIn("mods/gensokyo_director/defaults/gensokyo_director_characters.json", full_paths)
        self.assertIn("mods/gensokyo_director/defaults/gensokyo_director_events.json", full_paths)
        self.assertEqual(len(lite_paths), len(pack_pck.FILES))
        self.assertIn(pack_pck.TEMPLATE_FILE, lite_paths, "轻量版仍须携带叙事模板")
        self.assertFalse(any(p.startswith(pack_pck.DEFAULTS_PREFIX) and p not in pack_pck.RUNTIME_DEFAULT_FILES for p in lite_paths))
