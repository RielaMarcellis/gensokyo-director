#!/usr/bin/env python3
"""Build & verify public Release artifacts (public PCK, lite PCK, vanilla zip) in GitHub Actions.

Zero third-party dependencies (Python 3.10+ stdlib only).
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import re
import struct
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HEADER = struct.Struct("<4s5IQQ")
BASE = 112

VERSION_FILE = "modmeta/mod.json"
VERSION_SCRIPT = "mods/autoloads/GensokyoDirector.gd"
ENGINE_SCRIPT = "mods/gensokyo_director/director_engine.gd"
DEFAULTS_PREFIX = "mods/gensokyo_director/defaults/"
BUILTIN_PACKS_PREFIX = DEFAULTS_PREFIX + "event_packs/"
VARIANTS = ("personal", "public", "lite")
MOD_META_FILE = "mod_meta.json"
VARIANT_MARKER_PREFIX = DEFAULTS_PREFIX + "variant_markers/"
VARIANT_MARKERS = {
    "personal": VARIANT_MARKER_PREFIX + "personal.marker",
    "public": VARIANT_MARKER_PREFIX + "public.marker",
    "lite": VARIANT_MARKER_PREFIX + "lite.marker",
}

BASE_TABLES = (
    DEFAULTS_PREFIX + "gensokyo_director_characters.json",
    DEFAULTS_PREFIX + "gensokyo_director_events.json",
)
PUBLIC_ISOLATED_RUNTIME_JSON = {
    DEFAULTS_PREFIX + "taste_fallback_db.json",
    DEFAULTS_PREFIX + "room_owners.json",
    DEFAULTS_PREFIX + "node_overrides.json",
    DEFAULTS_PREFIX + "narrative_templates.json",
}
VARIANT_TAGS = {
    "public": "【公开打包版：全部运行时 + 37 原版角色公开双表 + 已按白名单隔离非原版角色与隐私的内置卡包】",
    "lite": "【分离版：仅运行时与 4 张保底日常卡，不含公开双表与内置卡包】",
}

CHAR_TOKEN = re.compile(r"(?<![A-Za-z0-9_])char_[a-z0-9_]+")
CARD_ID_SUFFIX = re.compile(r"^(char_[a-z0-9_]+)_c\d{3}$")
PRIVACY_PATTERNS = (
    re.compile(rb"(?<![:A-Za-z])[A-Za-z]:[\\/](?!/)"),
    re.compile(rb"/Users/[A-Za-z0-9._-]+"),
    re.compile(rb"/home/[A-Za-z0-9._-]+"),
    re.compile(rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----"),
    re.compile(rb"(?:sk-|gh[pousr]_|github_pat_|AKIA|AIza)[A-Za-z0-9_\-]{16,}"),
    re.compile(
        rb"(?:api[_-]?key|pass(?:word|wd)|access[_-]?token|secret[_-]?key)\s*[:=]\s*[\"'][^\"'\r\n]{8,}[\"']",
        re.IGNORECASE,
    ),
    re.compile(rb"\b(?:save[_-]?slot|game[_-]?save)[a-z0-9_.-]*\.(?:json|sav|save|dat|bin)\b", re.IGNORECASE),
)


def read_lf_bytes(rel: str) -> bytes:
    return (ROOT / rel).read_bytes().replace(b"\r\n", b"\n")


def verify_mod_meta(doc: object, expected_version: str | None = None) -> str:
    if not isinstance(doc, dict):
        raise ValueError("mod_meta.json must be a JSON object")
    if "requires" in doc:
        raise ValueError("mod_meta.json must not use a requires key; use dependencies with required=false")
    version = str(doc.get("version", ""))
    if doc.get("id") != "GensokyoDirector" or not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError(f"Invalid mod_meta.json: {doc.get('id')}@{version}")
    if expected_version is not None and version != expected_version:
        raise ValueError(f"mod_meta.json version mismatch: {version} != {expected_version}")
    deps = doc.get("dependencies")
    if not isinstance(deps, list):
        raise ValueError("mod_meta.json dependencies must be an array")
    for idx, dep in enumerate(deps):
        if not isinstance(dep, dict):
            raise ValueError(f"mod_meta.json dependencies[{idx}] must be an object (no string shorthand)")
        if dep.get("required") is not False:
            raise ValueError(f"mod_meta.json dependencies[{idx}] must declare required=false (soft dep only)")
        ref = str(dep.get("mod_id") or dep.get("autoload") or dep.get("title") or "").strip()
        if not ref:
            raise ValueError(f"mod_meta.json dependencies[{idx}] missing title/autoload/mod_id")
    return version


def align_version() -> str:
    meta = json.loads(read_lf_bytes(VERSION_FILE).decode("utf-8-sig"))
    v_meta = str(meta.get("version", ""))
    if meta.get("id") != "GensokyoDirector" or not re.fullmatch(r"\d+\.\d+\.\d+", v_meta):
        raise ValueError(f"Invalid modmeta/mod.json: {meta.get('id')}@{v_meta}")

    m_script = re.search(
        r'const\s+DIRECTOR_VERSION\s*:\s*String\s*=\s*"([^"]+)"',
        read_lf_bytes(VERSION_SCRIPT).decode("utf-8"),
    )
    m_engine = re.search(
        r'const\s+VERSION\s*(?::\s*String)?\s*:?=\s*"([^"]+)"',
        read_lf_bytes(ENGINE_SCRIPT).decode("utf-8"),
    )
    if not m_script or not m_engine:
        raise ValueError("Missing DIRECTOR_VERSION or director_engine.VERSION")
    v_script, v_engine = m_script.group(1), m_engine.group(1)
    v_root = verify_mod_meta(json.loads(read_lf_bytes(MOD_META_FILE).decode("utf-8-sig")), v_meta)
    if not (v_meta == v_script == v_engine == v_root):
        raise ValueError(f"Version mismatch: modmeta={v_meta}, mod_meta={v_root}, script={v_script}, engine={v_engine}")
    return v_meta


def load_whitelist() -> set[str]:
    doc = json.loads(read_lf_bytes(BASE_TABLES[0]).decode("utf-8-sig"))
    chars = doc.get("characters")
    if not isinstance(chars, dict) or not chars:
        raise ValueError("Invalid public characters table")
    return set(chars.keys())


def non_whitelist_refs(text: str, whitelist: set[str]) -> set[str]:
    bad: set[str] = set()
    for token in CHAR_TOKEN.findall(text):
        if token == "char_name" or token in whitelist:
            continue
        m = CARD_ID_SUFFIX.fullmatch(token)
        if m and m.group(1) in whitelist:
            continue
        bad.add(token)
    return bad


def variant_mod_json(raw: bytes, variant: str) -> bytes:
    meta = json.loads(raw.decode("utf-8-sig"))
    tag = VARIANT_TAGS[variant]
    desc = str(meta.get("description", ""))
    if tag not in desc:
        meta["description"] = f"{tag}{desc}"
    meta["variant"] = variant
    meta["conflicts"] = [v for v in VARIANTS if v != variant]
    return json.dumps(meta, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def collect_sources(variant: str, whitelist: set[str]) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    defaults_dir = ROOT / DEFAULTS_PREFIX
    for f in sorted(defaults_dir.glob("*.json")):
        rel = f.relative_to(ROOT).as_posix()
        if rel in BASE_TABLES:
            continue
        out[rel] = read_lf_bytes(rel)

    for f in sorted((ROOT / "mods").rglob("*.gd")):
        rel = f.relative_to(ROOT).as_posix()
        out[rel] = read_lf_bytes(rel)

    out[VERSION_FILE] = variant_mod_json(read_lf_bytes(VERSION_FILE), variant)
    version = str(json.loads(out[VERSION_FILE].decode("utf-8")).get("version", ""))
    out[MOD_META_FILE] = read_lf_bytes(MOD_META_FILE)
    out[VARIANT_MARKERS[variant]] = json.dumps(
        {"variant": variant, "version": version},
        ensure_ascii=False,
        separators=(",", ":"),
    ).encode("utf-8")

    if variant == "lite":
        return out

    for rel in BASE_TABLES:
        out[rel] = read_lf_bytes(rel)

    packs_dir = ROOT / "packs"
    for f in sorted(packs_dir.glob("*.json")):
        data = read_lf_bytes(f.relative_to(ROOT).as_posix())
        doc = json.loads(data.decode("utf-8-sig"))
        if not isinstance(doc, dict) or not isinstance(doc.get("cards"), list) or not doc["cards"]:
            raise ValueError(f"Invalid pack: {f.name}")
        out[BUILTIN_PACKS_PREFIX + f.name] = data

    return out


def encode_pck(files: dict[str, bytes]) -> bytes:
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


def verify_pck(raw: bytes, expected: dict[str, bytes], variant: str, whitelist: set[str]) -> None:
    magic, fmt, major, minor, patch, flags, base, directory = HEADER.unpack_from(raw)
    if (magic, fmt, major, minor, patch, flags, base) != (b"GDPC", 4, 4, 7, 2, 2, BASE):
        raise ValueError("PCK header mismatch")
    index = io.BytesIO(raw[directory:])
    count = struct.unpack("<I", index.read(4))[0]
    version = str(json.loads(expected[VERSION_FILE].decode("utf-8")).get("version", ""))
    if count != len(expected):
        raise ValueError(f"PCK entry count mismatch: {count} != {len(expected)}")
    cursor = base
    for target, source in expected.items():
        length = struct.unpack("<I", index.read(4))[0]
        path_bytes = index.read(length)
        name_bytes = target.encode("utf-8")
        if path_bytes != name_bytes + bytes(4 - len(name_bytes) % 4):
            raise ValueError(f"PCK path mismatch: {target}")
        offset, size, md5, entry_flags = struct.unpack("<QQ16sI", index.read(36))
        if base + offset != cursor or entry_flags != 0:
            raise ValueError(f"PCK offset/flags mismatch: {target}")
        data = raw[cursor : cursor + size]
        if data != source or hashlib.md5(data).digest() != md5:
            raise ValueError(f"PCK payload/MD5 mismatch: {target}")
        for pat in PRIVACY_PATTERNS:
            if pat.search(data):
                raise ValueError(f"Privacy scan hit in {target}")
        if target == MOD_META_FILE:
            verify_mod_meta(json.loads(data.decode("utf-8-sig")), version)
        elif target.startswith(VARIANT_MARKER_PREFIX):
            if target != VARIANT_MARKERS[variant]:
                raise ValueError(f"Variant marker mismatch: expected {VARIANT_MARKERS[variant]}, got {target}")
            marker = json.loads(data.decode("utf-8"))
            if marker != {"variant": variant, "version": version}:
                raise ValueError("Variant marker payload mismatch")
        if variant == "public" and (
            target in PUBLIC_ISOLATED_RUNTIME_JSON
            or target == BASE_TABLES[1]
            or target.startswith(BUILTIN_PACKS_PREFIX)
        ):
            leaks = non_whitelist_refs(data.decode("utf-8-sig"), whitelist)
            if leaks:
                raise ValueError(f"Non-whitelist char refs in {target}: {sorted(leaks)}")
        cursor += size


def build_vanilla_zip(out_zip: Path) -> None:
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for rel in BASE_TABLES:
            info = zipfile.ZipInfo(Path(rel).name, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, read_lf_bytes(rel))


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", default="dist_ci")
    ap.add_argument("--expected-tag", default="")
    args = ap.parse_args()

    version = align_version()
    if args.expected_tag:
        clean_tag = args.expected_tag.lstrip("v")
        if clean_tag != version:
            raise ValueError(f"Tag {args.expected_tag} does not match code version {version}")

    whitelist = load_whitelist()
    out_dir = ROOT / args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    built: dict[str, Path] = {}
    for variant in ("public", "lite"):
        files = collect_sources(variant, whitelist)
        raw = encode_pck(files)
        verify_pck(raw, files, variant, whitelist)
        out_path = out_dir / f"gensokyo_director_{variant}_v{version}.pck"
        out_path.write_bytes(raw)
        built[variant] = out_path
        print(f"Built {out_path.name}: {len(files)} entries, {len(raw)} bytes, SHA256={sha256_file(out_path)}")

    zip_path = out_dir / "public_vanilla_pack.zip"
    build_vanilla_zip(zip_path)
    built["zip"] = zip_path
    print(f"Built {zip_path.name}: {zip_path.stat().st_size} bytes, SHA256={sha256_file(zip_path)}")

    notes_src = ROOT / f"RELEASE_NOTES_v{version}.md"
    notes_out = out_dir / "RELEASE_NOTES.md"
    if notes_src.is_file():
        notes_text = notes_src.read_text(encoding="utf-8")
        notes_text = re.sub(
            rf"(`gensokyo_director_public_v{re.escape(version)}\.pck`：`)[0-9a-f]{{64}}(`)",
            rf"\g<1>{sha256_file(built['public'])}\g<2>",
            notes_text,
        )
        notes_text = re.sub(
            rf"(`gensokyo_director_lite_v{re.escape(version)}\.pck`：`)[0-9a-f]{{64}}(`)",
            rf"\g<1>{sha256_file(built['lite'])}\g<2>",
            notes_text,
        )
        notes_text = re.sub(
            r"(`public_vanilla_pack\.zip`：`)[0-9a-f]{64}(`)",
            rf"\g<1>{sha256_file(built['zip'])}\g<2>",
            notes_text,
        )
        notes_out.write_text(notes_text, encoding="utf-8", newline="\n")
    else:
        notes_out.write_text(
            f"# 更真实的幻想乡：主动社交生态 (Gensokyo Heartbeat) v{version}\n\n"
            f"## 文件校验（SHA256）\n\n"
            f"- `gensokyo_director_public_v{version}.pck`：`{sha256_file(built['public'])}`\n"
            f"- `gensokyo_director_lite_v{version}.pck`：`{sha256_file(built['lite'])}`\n"
            f"- `public_vanilla_pack.zip`：`{sha256_file(built['zip'])}`\n",
            encoding="utf-8",
            newline="\n",
        )


if __name__ == "__main__":
    main()
