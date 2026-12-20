"""三变体打包与回读：personal / public / lite 清单隔离、公开清洗与版本三方对齐。"""
from contextlib import redirect_stdout
from importlib.util import module_from_spec, spec_from_file_location
from io import StringIO
import json
from pathlib import Path
import shutil
import struct
import sys
import unittest
from unittest.mock import patch
import uuid

spec = spec_from_file_location("pack_pck", Path(__file__).resolve().parents[1] / "tools/pack_pck.py")
pack_pck = module_from_spec(spec)
spec.loader.exec_module(pack_pck)


def _list_pck_paths(raw: bytes) -> list[str]:
    return list(_pck_entries(raw))


def _pck_entries(raw: bytes) -> dict[str, bytes]:
    _, _, _, _, _, _, _, directory = pack_pck.HEADER.unpack_from(raw)
    pos = directory
    count, = struct.unpack_from("<I", raw, pos)
    pos += 4
    entries: dict[str, bytes] = {}
    for _ in range(count):
        length, = struct.unpack_from("<I", raw, pos)
        pos += 4
        name = raw[pos:pos + length].rstrip(b"\x00").decode("utf-8")
        pos += length
        offset, size, _md5, _flags = struct.unpack_from("<QQ16sI", raw, pos)
        pos += 36
        entries[name] = raw[pack_pck.BASE + offset:pack_pck.BASE + offset + size]
    return entries


def _card(card_id: str, ids: list[str], note: str = "{char_name}带着一件具体的事找来。") -> dict:
    return {"id": card_id, "title": card_id, "when": {"ids": ids}, "director_note": note}


TEST_TMP_ROOT = Path(__file__).resolve().parents[1] / "build" / "_test_pack_pck"


class PackPckTest(unittest.TestCase):
    def setUp(self):
        TEST_TMP_ROOT.mkdir(parents=True, exist_ok=True)
        self.root = TEST_TMP_ROOT / uuid.uuid4().hex
        self.root.mkdir()
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)
        self.enterContext(patch.object(pack_pck, "ROOT", self.root))
        self.enterContext(redirect_stdout(StringIO()))
        self._make_sources()
        self.out = self.root / pack_pck.output_path("personal")
        self.out_public = self.root / pack_pck.output_path("public")
        self.out_lite = self.root / pack_pck.output_path("lite")

    def _run(self, *args: str) -> None:
        with patch.object(sys, "argv", ["pack_pck.py", *args]):
            pack_pck.main()

    def _write_json(self, rel: str, doc: object) -> None:
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")

    def _write_pack(self, name: str, cards: list[dict]) -> None:
        self._write_json(f"packs/{name}", {"schema_version": "1", "pack_id": name, "cards": cards})

    def _write_public_runtime_fixtures(self) -> None:
        """给 3 张运行时 JSON 注入原版/非原版混排样本，用于回归 public 内存隔离。"""
        self._write_json(
            "mods/gensokyo_director/defaults/taste_fallback_db.json",
            {
                "schema_version": "1.2",
                "archetype_defaults": {"default": {"likes_food": ["家常"]}},
                "id_alias_map": {
                    "文": "char_v01",
                    "舞": "char_th16_mai",
                    "灵梦": "char_v02",
                },
                "profiles": {
                    "char_v00": {"likes_food": ["肉"]},
                    "char_th16_mai": {"likes_food": ["甜"]},
                    "char_v10": {"likes_food": ["鱼"]},
                },
            },
        )
        self._write_json(
            "mods/gensokyo_director/defaults/room_owners.json",
            {"屋主甲": "char_v00", "屋主乙": "char_th16_mai", "屋主丙": "char_v05"},
        )
        self._write_json(
            "mods/gensokyo_director/defaults/node_overrides.json",
            {
                "human_village": {"access": "open", "residents": ["char_v00", "char_th16_mai"]},
                "deep": {"visitor_mode": "whitelist", "allowed_visitors": ["char_v03", "char_th16_okina"]},
            },
        )

    def _make_sources(self) -> None:
        for name in pack_pck.FILES:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            if name == pack_pck.VERSION_FILE:
                path.write_text(
                    json.dumps({"id": "GensokyoDirector", "version": "1.5.0", "description": "desc"}),
                    encoding="utf-8",
                )
            elif name == pack_pck.VERSION_SCRIPT:
                path.write_text(
                    'extends Node\nconst DIRECTOR_VERSION: String = "1.5.0"\n', encoding="utf-8"
                )
            elif name == pack_pck.TEMPLATE_FILE:
                path.write_text(json.dumps({"header": "【模板】", "tones": {"熟人": "示例"}}, ensure_ascii=False), encoding="utf-8")
            elif name == "mods/gensokyo_director/defaults/taste_fallback_db.json":
                path.write_text(
                    json.dumps({"schema_version": "1", "archetype_defaults": {}, "id_alias_map": {}, "profiles": {}}),
                    encoding="utf-8",
                )
            elif name == "mods/gensokyo_director/defaults/indoor_spots.json":
                doc = {
                    "INDOOR_NODES": {"kourindou": True},
                    "PRIVATE_ROOMS": {"私宅主卧": True},
                    "PRIVATE_KEYWORDS": ["私室"],
                    "BATH_SPOTS_PUBLIC": {"村中汤屋": True},
                    "BATH_SPOTS_PRIVATE": {"贷切私汤": True},
                    "BATH_SPOTS_INDOOR": {"私宅汤池": True},
                    "LODGING_INDOOR_SPOTS": {"客室": True},
                    "PUBLIC_INDOOR_SPOTS": {"香霖堂店内": True},
                    "OUTDOOR_EXPLICIT_SPOTS": {"私宅院落": True},
                    "INDOOR_LIGHT_HINT": "室内",
                }
                path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
            elif name in (
                "mods/gensokyo_director/defaults/node_overrides.json",
                "mods/gensokyo_director/defaults/room_owners.json",
            ):
                path.write_text(json.dumps({"hakurei_shrine": {}}), encoding="utf-8")
            else:
                path.write_bytes(b"extends Node\n")
        whitelist = [f"char_v{i:02d}" for i in range(pack_pck.PUBLIC_CHARACTER_COUNT)]
        self._write_json(
            pack_pck.PUBLIC_CHARACTERS_SOURCE,
            {"schema_version": "1", "characters": {cid: {} for cid in whitelist}},
        )
        self._write_json(
            pack_pck.PUBLIC_EVENTS_SOURCE,
            {
                "schema_version": "1",
                "defaults": {},
                "cards": [_card(f"base_{i:02d}", []) for i in range(pack_pck.PUBLIC_EVENT_COUNT)],
            },
        )
        self._write_pack(
            "pack_a.json",
            [
                _card("char_v00_c001", ["char_v00"]),
                _card("char_v01_c002", ["char_v01", "char_villain_x1"]),
                _card("char_v02_c003", ["char_v02"], "char_v02 在桥上停了一步。"),
            ],
        )
        self._write_pack("pack_b.json", [_card("char_villain_x1_c001", ["char_villain_x1"])])
        self._write_pack("pack_c.json", [_card("ambient_ok", [])])

    def _entries(self, path: Path) -> dict[str, bytes]:
        return _pck_entries(path.read_bytes())

    def _reject_private_payload(self) -> None:
        source = self.root / pack_pck.FILES[0]
        # 合成命中样本，只生成在隔离临时目录，不回显匹配内容。
        source.write_bytes(b"extends Node\n# " + b"auth" + b".json\n")
        with self.assertRaisesRegex(ValueError, "隐私检测命中"):
            self._run("--variant", "personal")

    def test_all_variants_build_and_verify(self):
        self._run("--variant", "all")
        personal = self._entries(self.out)
        public = self._entries(self.out_public)
        lite = self._entries(self.out_lite)

        self.assertEqual(len(personal), len(pack_pck.FILES) + 2 + 3)
        self.assertEqual(len(public), len(pack_pck.FILES) + 2 + 2)
        self.assertEqual(len(lite), len(pack_pck.FILES))
        self.assertEqual(
            sorted(name for name in personal if name.startswith(pack_pck.BUILTIN_PACKS_PREFIX)),
            sorted(pack_pck.BUILTIN_PACKS_PREFIX + name for name in ("pack_a.json", "pack_b.json", "pack_c.json")),
        )
        self.assertNotIn(pack_pck.BUILTIN_PACKS_PREFIX + "pack_b.json", public)
        self.assertIn(pack_pck.BUILTIN_PACKS_PREFIX + "pack_a.json", public)
        self.assertIn(pack_pck.BUILTIN_PACKS_PREFIX + "pack_c.json", public)
        for path in (self.out, self.out_public, self.out_lite):
            self.assertRegex(path.name, r"_v1\.5\.0\.pck$")

        self._run("--variant", "all", "--verify-only")
        self.assertEqual(pack_pck.verify_package(self.out, "personal")["packs"], 3)
        self.assertEqual(pack_pck.verify_package(self.out_public, "public")["cards"], 3)
        self.assertEqual(pack_pck.verify_package(self.out_lite, "lite")["packs"], 0)

    def test_personal_keeps_all_raw_packs(self):
        self._run("--variant", "personal")
        entries = self._entries(self.out)
        for name in ("pack_a.json", "pack_b.json", "pack_c.json"):
            self.assertEqual(
                entries[pack_pck.BUILTIN_PACKS_PREFIX + name],
                (self.root / "packs" / name).read_bytes(),
            )
        self.assertEqual(len([name for name in entries if name.startswith(pack_pck.BUILTIN_PACKS_PREFIX)]), 3)
        self.assertIn("mods/gensokyo_director/defaults/gensokyo_director_characters.json", entries)
        self.assertEqual(
            len(json.loads(entries["mods/gensokyo_director/defaults/gensokyo_director_characters.json"])["characters"]),
            37,
        )

    def test_public_variant_filters_non_vanilla_cards(self):
        self._run("--variant", "public")
        entries = self._entries(self.out_public)
        whitelist = pack_pck.public_whitelist()
        self.assertEqual(whitelist, {f"char_v{i:02d}" for i in range(37)})

        pack_a = json.loads(entries[pack_pck.BUILTIN_PACKS_PREFIX + "pack_a.json"])
        self.assertEqual([card["id"] for card in pack_a["cards"]], ["char_v00_c001", "char_v02_c003"])
        self.assertNotIn(pack_pck.BUILTIN_PACKS_PREFIX + "pack_b.json", entries)
        for name, data in entries.items():
            if name.startswith(pack_pck.BUILTIN_PACKS_PREFIX):
                self.assertEqual(pack_pck.non_whitelist_refs(data.decode("utf-8"), whitelist), set(), name)
        self.assertEqual(
            len(json.loads(entries["mods/gensokyo_director/defaults/gensokyo_director_characters.json"])["characters"]),
            37,
        )
        self.assertEqual(
            len(json.loads(entries["mods/gensokyo_director/defaults/gensokyo_director_events.json"])["cards"]),
            22,
        )

    def test_public_runtime_json_strips_non_vanilla(self):
        self._write_public_runtime_fixtures()
        disk_paths = [self.root / rel for rel in pack_pck.PUBLIC_ISOLATED_RUNTIME_JSON]
        disk_before = {p: p.read_bytes() for p in disk_paths}
        self._run("--variant", "public")
        entries = self._entries(self.out_public)
        whitelist = pack_pck.public_whitelist()

        taste = json.loads(entries[pack_pck.TASTE_FALLBACK_FILE])
        self.assertEqual(taste["schema_version"], "1.2")
        self.assertEqual(set(taste["archetype_defaults"]), {"default"})
        self.assertEqual(set(taste["profiles"]), {"char_v00", "char_v10"})
        self.assertEqual(set(taste["id_alias_map"].values()), {"char_v01", "char_v02"})

        owners = json.loads(entries[pack_pck.ROOM_OWNERS_FILE])
        self.assertEqual(owners, {"屋主甲": "char_v00", "屋主丙": "char_v05"})

        overrides = json.loads(entries[pack_pck.NODE_OVERRIDES_FILE])
        self.assertEqual(overrides["human_village"]["residents"], ["char_v00"])
        self.assertEqual(overrides["deep"]["allowed_visitors"], ["char_v03"])

        for rel in pack_pck.PUBLIC_ISOLATED_RUNTIME_JSON:
            text = entries[rel].decode("utf-8")
            self.assertEqual(pack_pck.non_whitelist_refs(text, whitelist), set(), rel)

        # 裁剪只发生在内存，磁盘源文件字节必须保持原样。
        for path in disk_paths:
            self.assertEqual(path.read_bytes(), disk_before[path], path.name)

    def test_lite_has_no_builtin_packs_or_public_tables(self):
        self._run("--variant", "lite")
        entries = self._entries(self.out_lite)
        for name in entries:
            if name.startswith(pack_pck.DEFAULTS_PREFIX):
                self.assertIn(name, pack_pck.RUNTIME_DEFAULT_FILES)
        self.assertFalse(any(name.startswith(pack_pck.BUILTIN_PACKS_PREFIX) for name in entries))
        self.assertNotIn("mods/gensokyo_director/defaults/gensokyo_director_characters.json", entries)
        self.assertNotIn("mods/gensokyo_director/defaults/gensokyo_director_events.json", entries)

    def test_version_mismatch_between_meta_and_script_raises(self):
        script = self.root / pack_pck.VERSION_SCRIPT
        script.write_text('extends Node\nconst DIRECTOR_VERSION: String = "1.5.1"\n', encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "版本号三方对齐失败"):
            self._run("--variant", "personal")

    def test_output_filename_version_mismatch_raises(self):
        self._run("--variant", "personal")
        wrong = self.out.with_name(self.out.name.replace("_v1.5.0.pck", "_v9.9.9.pck"))
        wrong.write_bytes(self.out.read_bytes())
        with self.assertRaisesRegex(ValueError, "文件名"):
            pack_pck.verify_package(wrong, "personal")
        raw = self.out.read_bytes()
        with self.assertRaisesRegex(ValueError, "版本号三方对齐失败"):
            pack_pck.assert_three_way_alignment(self.out, raw, "9.9.9")

    def test_rejected_input_preserves_existing_output(self):
        self._run("--variant", "all")
        previous = self.out.read_bytes()
        previous_mtime = self.out.stat().st_mtime_ns
        self._reject_private_payload()
        self.assertEqual(self.out.read_bytes(), previous, "隐私拒绝后正式包字节改变")
        self.assertEqual(self.out.stat().st_mtime_ns, previous_mtime)
        self.assertEqual([entry.name for entry in self.out.parent.iterdir() if entry.suffix == ".tmp"], [])

    def test_rejected_input_leaves_no_first_output(self):
        self._reject_private_payload()
        self.assertEqual([entry.name for entry in self.out.parent.iterdir()], [], "隐私拒绝后不留下正式包或暂存包")

    def test_indoor_spots_requires_all_keys(self):
        path = self.root / "mods/gensokyo_director/defaults/indoor_spots.json"
        doc = json.loads(path.read_text(encoding="utf-8"))
        doc.pop("OUTDOOR_EXPLICIT_SPOTS")
        path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "indoor_spots.json 顶层键"):
            self._run("--variant", "lite")

    def test_full_alias_maps_to_personal(self):
        self._run("--variant", "full")
        self.assertTrue(self.out.exists())
        self.assertFalse(self.out_lite.exists())
