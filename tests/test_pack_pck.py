"""正式包只可由通过检查的候选包替换。"""
from contextlib import redirect_stdout
from importlib.util import module_from_spec, spec_from_file_location
from io import StringIO
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

spec = spec_from_file_location("pack_pck", Path(__file__).resolve().parents[1] / "tools/pack_pck.py")
pack_pck = module_from_spec(spec)
spec.loader.exec_module(pack_pck)


class PackPckTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.enterContext(patch.object(pack_pck, "ROOT", self.root))
        self.enterContext(patch.object(sys, "argv", ["pack_pck.py"]))
        self.enterContext(redirect_stdout(StringIO()))
        self.out = self.root / pack_pck.OUTPUT
        for name in pack_pck.FILES:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"extends Node\n")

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
