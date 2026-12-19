"""只收运行时源码（full 版另附原版公开双表）；读回候选 PCK 核验目录、载荷和隐私后才替换成品。"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import struct
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = Path("dist/gensokyo_director.pck")
OUTPUT_LITE = Path("dist/gensokyo_director_lite.pck")
DEFAULTS_PREFIX = "mods/gensokyo_director/defaults/"
# 叙事模板属运行时必需资源，两个变体都收（不属于「内置公开卡表」，lite 也允许）。
TEMPLATE_FILE = "mods/gensokyo_director/defaults/narrative_templates.json"
# v1.5 Wave 0：静态表外置为 JSON，属运行时必需资源，两个变体都收。
RUNTIME_DEFAULT_FILES = (
    TEMPLATE_FILE,
    "mods/gensokyo_director/defaults/taste_fallback_db.json",
    "mods/gensokyo_director/defaults/indoor_spots.json",
    "mods/gensokyo_director/defaults/node_overrides.json",
    "mods/gensokyo_director/defaults/room_owners.json",
)
# 显式清单：即使 mods/ 内有临时 .gd，也不能混入成品包。
FILES = (
    *RUNTIME_DEFAULT_FILES,
    "mods/autoloads/GensokyoDirector.gd",
    "mods/gensokyo_director/director_content.gd",
    "mods/gensokyo_director/director_engine.gd",
    "mods/gensokyo_director/director_ui.gd",
    "mods/gensokyo_director/indoor_spots_v1_1.gd",
    "mods/gensokyo_director/notes.gd",
    "mods/gensokyo_director/public_locker.gd",
    "mods/gensokyo_director/store.gd",
    "mods/gensokyo_director/taste_bridge.gd",
    "mods/gensokyo_director/taste_fallback_db.gd",
    "mods/gensokyo_director/world.gd",
    "mods/gensokyo_director/world_signals.gd",
    "mods/gensokyo_director/writeback_gate.gd",
    "modmeta/mod.json",
)
DEFAULT_PACK_FILES = {
    "mods/gensokyo_director/defaults/gensokyo_director_characters.json": "research/gensokyo_director_characters_v1.1_public.json",
    "mods/gensokyo_director/defaults/gensokyo_director_events.json": "research/gensokyo_director_events_v1.1_public.json",
}
VARIANT_OUTPUTS = {
    "full": OUTPUT,
    "lite": OUTPUT_LITE,
}
VARIANT_TAGS = {
    "full": "【完整一键版：内置原版 37 角色与 22 张事件卡，首次启动自动释放至 user://mods/】",
    "lite": "【纯净轻量版：仅含 4 张保底日常卡，不自动释放公开表，适合 DIY 自建卡池】",
}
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


def _variant_mod_json(raw: bytes, variant: str) -> bytes:
    meta = json.loads(raw.decode("utf-8"))
    tag = VARIANT_TAGS[variant]
    desc = str(meta.get("description", ""))
    if tag not in desc:
        meta["description"] = f"{tag}{desc}"
    return (json.dumps(meta, ensure_ascii=False, separators=(",", ":"))).encode("utf-8")


def sources(variant: str = "full") -> dict[str, bytes]:
    # 与工作树的换行检出策略无关；固定顺序，不含时间戳。
    if variant not in VARIANT_OUTPUTS:
        raise ValueError(f"未知出包变体：{variant}")
    out: dict[str, bytes] = {}
    for name in FILES:
        data = (ROOT / name).read_bytes().replace(b"\r\n", b"\n")
        if name == "modmeta/mod.json":
            data = _variant_mod_json(data, variant)
        out[name] = data
    if variant == "full":
        for target, src_rel in DEFAULT_PACK_FILES.items():
            out[target] = (ROOT / src_rel).read_bytes().replace(b"\r\n", b"\n")
    return out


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


def _verify_payload_semantics(target: str, text: str, variant: str) -> None:
    if target == "modmeta/mod.json":
        meta = json.loads(text)
        ver = str(meta.get("version", ""))
        if meta.get("id") != "GensokyoDirector" or not re.fullmatch(r"\d+\.\d+\.\d+", ver):
            raise ValueError(f"modmeta/mod.json 元数据不符：{meta.get('id')}@{ver}")
    elif target == TEMPLATE_FILE:
        doc = json.loads(text)
        if not isinstance(doc, dict) or not isinstance(doc.get("header"), str) or not isinstance(doc.get("tones"), dict):
            raise ValueError("叙事模板文件结构异常")
    elif target == "mods/gensokyo_director/defaults/taste_fallback_db.json":
        doc = json.loads(text)
        required = {"schema_version", "archetype_defaults", "id_alias_map", "profiles"}
        if not isinstance(doc, dict) or not isinstance(doc.get("schema_version"), str) or not all(isinstance(doc.get(k), dict) for k in ("archetype_defaults", "id_alias_map", "profiles")):
            raise ValueError("taste_fallback_db.json 顶层 4 键结构异常")
    elif target == "mods/gensokyo_director/defaults/indoor_spots.json":
        doc = json.loads(text)
        if not isinstance(doc, dict) or not isinstance(doc.get("INDOOR_NODES"), dict) or not isinstance(doc.get("PRIVATE_KEYWORDS"), list):
            raise ValueError("indoor_spots.json 结构异常")
    elif target == "mods/gensokyo_director/defaults/node_overrides.json":
        doc = json.loads(text)
        if not isinstance(doc, dict) or not doc:
            raise ValueError("node_overrides.json 结构异常")
    elif target == "mods/gensokyo_director/defaults/room_owners.json":
        doc = json.loads(text)
        if not isinstance(doc, dict) or not doc:
            raise ValueError("room_owners.json 结构异常")
    elif target == "mods/gensokyo_director/defaults/gensokyo_director_characters.json":
        if variant != "full":
            raise ValueError("非完整版不应包含 defaults 角色表")
        doc = json.loads(text)
        chars = doc.get("characters")
        if not isinstance(chars, dict) or len(chars) != 37:
            raise ValueError(f"内置公开角色表人数异常：{len(chars) if isinstance(chars, dict) else type(chars)}")
    elif target == "mods/gensokyo_director/defaults/gensokyo_director_events.json":
        if variant != "full":
            raise ValueError("非完整版不应包含 defaults 事件卡表")
        doc = json.loads(text)
        cards = doc.get("cards")
        if not isinstance(cards, list) or len(cards) != 22:
            raise ValueError(f"内置公开事件卡数量异常：{len(cards) if isinstance(cards, list) else type(cards)}")


def verify(raw: bytes, expected: dict[str, bytes], variant: str = "full") -> None:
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
    seen_defaults: list[str] = []
    for target, source in expected.items():
        if variant == "lite" and target.startswith(DEFAULTS_PREFIX) and target not in RUNTIME_DEFAULT_FILES:
            raise ValueError(f"纯净轻量版禁止打入内置默认包：{target}")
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
        text = data.decode("utf-8", errors="strict")
        if any(pattern.search(data) for pattern in privacy):
            raise ValueError(f"隐私检测命中：{target}（不回显内容）")
        _verify_payload_semantics(target, text, variant)
        if target in DEFAULT_PACK_FILES:
            seen_defaults.append(target)
        print(f"  {target} ({size} bytes)")
        cursor += size
    if variant == "full" and sorted(seen_defaults) != sorted(DEFAULT_PACK_FILES.keys()):
        raise ValueError("完整一键版缺少内置公开双表")
    if variant == "lite" and seen_defaults:
        raise ValueError("纯净轻量版意外包含内置默认表")
    if cursor != directory or index.read(1):
        raise ValueError("包中有未登记的数据")


def _run_variant(variant: str, verify_only: bool) -> None:
    rel_out = VARIANT_OUTPUTS[variant] if variant != "full" else OUTPUT
    sources_by_name = sources(variant)
    out = ROOT / rel_out
    print(f"{rel_out.as_posix()} [{variant}]: PCK v4, Godot 4.7.2, flags=2, file_base=112")
    if verify_only:
        raw = out.read_bytes()
        verify(raw, sources_by_name, variant)
    else:
        out.parent.mkdir(parents=True, exist_ok=True)
        staged = NamedTemporaryFile(dir=out.parent, prefix=f".{out.name}.", suffix=".tmp", delete=False)
        tmp = Path(staged.name)
        try:
            with staged:
                staged.write(encode(sources_by_name))
            raw = tmp.read_bytes()
            verify(raw, sources_by_name, variant)
            os.replace(tmp, out)
        finally:
            tmp.unlink(missing_ok=True)
    print(f"Verified [{variant}]: {len(sources_by_name)} entries, {len(raw)} bytes, privacy_hits=0, extra_entries=0")
    print(f"SHA256 [{variant}]", hashlib.sha256(raw).hexdigest())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true", help="只核验现有成品")
    parser.add_argument("--variant", choices=("full", "lite", "all"), default="full", help="构建变体：full（完整一键版）/ lite（纯净轻量版）/ all（双版本）")
    args = parser.parse_args()
    variants = ("full", "lite") if args.variant == "all" else (args.variant,)
    for variant in variants:
        _run_variant(variant, args.verify_only)


if __name__ == "__main__":
    main()
