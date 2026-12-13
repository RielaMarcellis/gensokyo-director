"""只收运行时源码；读回候选 PCK 核验目录、载荷和隐私后才替换成品。"""
from __future__ import annotations

import argparse
import hashlib
import io
import os
from pathlib import Path
import re
import struct
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = Path("dist/gensokyo_director.pck")
# 显式清单：即使 mods/ 内有临时 .gd，也不能混入成品包。
FILES = (
    "mods/autoloads/GensokyoDirector.gd",
    "mods/gensokyo_director/director_content.gd",
    "mods/gensokyo_director/director_engine.gd",
    "mods/gensokyo_director/director_ui.gd",
    "mods/gensokyo_director/indoor_spots_v1_1.gd",
    "mods/gensokyo_director/notes.gd",
    "mods/gensokyo_director/store.gd",
    "mods/gensokyo_director/taste_bridge.gd",
    "mods/gensokyo_director/taste_fallback_db.gd",
    "mods/gensokyo_director/world.gd",
    "modmeta/mod.json",
)
HEADER = struct.Struct("<4s5IQQ")
BASE = 112
PRIVACY = re.compile(
    rb"(?<![a-z])[a-z]:[\\/](?!/)|(?<!\\)(?:\\{2}|\\{4})[a-z0-9][a-z0-9_.-]*\\{1,2}[a-z0-9_$]|"
    rb"(?<![a-z0-9:/])/(?:home|users|mnt|tmp|var/(?:tmp|log)|private|opt|volumes|downloads|workspaces?)/[^\s/]+|"
    rb"(?:auth|token)[.]json\b|-----BEGIN (?:[A-Z ]+ )?PRIVATE KEY-----|"
    rb"(?:sk-|gh[pousr]_|github_pat_|AKIA|AIza)[a-z0-9_\-]{15,}|"
    rb"(?:api[_-]?key|pass(?:word|wd)|access[_-]?token|secret[_-]?key)\s*[:=]\s*[\"'][^\"'\r\n]{8,}|"
    rb"\b(?:save[_-]?slot|game[_-]?save)[a-z0-9_.-]*[.](?:json|sav|save|dat|bin)\b",
    re.I,
)


def privacy_patterns() -> tuple[re.Pattern[bytes], ...]:
    # 只取当前账号与已有只读样本的文件名。既不读存档内容，也不记录匹配值。
    names = {os.environ.get("USERNAME", ""), os.environ.get("USER", ""), Path.home().name}
    samples = ROOT / "research/_local_save_samples"
    for sample in samples.rglob("*"):
        if sample.suffix.lower() in {".json", ".sav", ".save"} and sample.is_file():
            names.update((sample.name, sample.stem))
    literals = b"|".join(re.escape(name.encode("utf-8")) for name in sorted(names) if len(name) >= 3)
    if not literals:
        return (PRIVACY,)
    return (PRIVACY, re.compile(rb"(?<![a-z0-9_])(?:" + literals + rb")(?![a-z0-9_])", re.I))


def sources() -> dict[str, bytes]:
    # 与工作树的换行检出策略无关；固定顺序，不含时间戳。
    return {name: (ROOT / name).read_bytes().replace(b"\r\n", b"\n") for name in FILES}


def encode(files: dict[str, bytes]) -> bytes:
    payload = b"".join(files.values())
    header = HEADER.pack(b"GDPC", 4, 4, 7, 2, 2, BASE, BASE + len(payload))
    index = io.BytesIO()
    index.write(struct.pack("<I", len(files)))
    offset = 0
    for name, data in files.items():
        raw = name.encode("utf-8")
        padded = raw + bytes(4 - len(raw) % 4)
        index.write(struct.pack("<I", len(padded)) + padded)
        index.write(struct.pack("<QQ16sI", offset, len(data), hashlib.md5(data).digest(), 0))
        offset += len(data)
    return header.ljust(BASE, b"\0") + payload + index.getvalue()


def verify(raw: bytes, expected: dict[str, bytes]) -> None:
    magic, fmt, major, minor, patch, flags, base, directory = HEADER.unpack_from(raw)
    if (magic, fmt, major, minor, patch, flags, base) != (b"GDPC", 4, 4, 7, 2, 2, BASE):
        raise ValueError("PCK 文件头不符")
    if not base <= directory < len(raw) or any(raw[HEADER.size:base]):
        raise ValueError("PCK 目录偏移或保留区不符")
    index = io.BytesIO(raw[directory:])

    def unpack(layout: str) -> tuple:
        return struct.unpack(layout, index.read(struct.calcsize(layout)))

    if unpack("<I")[0] != len(expected):
        raise ValueError("PCK 文件数量不符")
    privacy = privacy_patterns()
    cursor = base
    for target, source in expected.items():
        length, = unpack("<I")
        path = index.read(length)
        name = target.encode("utf-8")
        if path != name + bytes(4 - len(name) % 4):
            raise ValueError("包内路径与运行时清单不符")
        offset, size, md5, entry_flags = unpack("<QQ16sI")
        if base + offset != cursor or cursor + size > directory or entry_flags != 0:
            raise ValueError("载荷偏移、大小或标志位不符")
        data = raw[cursor:cursor + size]
        if data != source or hashlib.md5(data).digest() != md5:
            raise ValueError(f"载荷与待交付源码不一致：{target}")
        data.decode("utf-8", errors="strict")
        if any(pattern.search(data) for pattern in privacy):
            raise ValueError(f"隐私检测命中：{target}（不回显内容）")
        print(f"  {target} ({size} bytes)")
        cursor += size
    if cursor != directory or index.read(1):
        raise ValueError("包中有未登记的数据")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true", help="只核验现有成品")
    args = parser.parse_args()
    sources_by_name = sources()
    out = ROOT / OUTPUT
    print(f"{OUTPUT.as_posix()}: PCK v4, Godot 4.7.2, flags=2, file_base=112")
    if args.verify_only:
        raw = out.read_bytes()
        verify(raw, sources_by_name)
    else:
        out.parent.mkdir(exist_ok=True)
        staged = NamedTemporaryFile(dir=out.parent, prefix=f".{out.name}.", suffix=".tmp", delete=False)
        tmp = Path(staged.name)
        try:
            with staged:
                staged.write(encode(sources_by_name))
            raw = tmp.read_bytes()
            verify(raw, sources_by_name)
            os.replace(tmp, out)
        finally:
            tmp.unlink(missing_ok=True)
    print(f"Verified: {len(FILES)} runtime scripts, {len(raw)} bytes, privacy_hits=0, extra_entries=0")
    print("SHA256", hashlib.sha256(raw).hexdigest())


if __name__ == "__main__":
    main()
