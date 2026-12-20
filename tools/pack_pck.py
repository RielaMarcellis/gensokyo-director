"""构建并核验 v1.5 三变体 PCK：personal（自用完整）/ public（公开隔离）/ lite（分离）。

硬约束：
- 三个变体的文件名、包内 modmeta 版本、代码 DIRECTOR_VERSION 必须三方一致；
- public 以 37 原版公开角色为白名单，按卡清洗，过滤后 0 卡的包不收入；
- lite 只有运行时源码与必需 defaults，不含公开双表与 event_packs。
"""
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
VERSION_FILE = "modmeta/mod.json"
VERSION_SCRIPT = "mods/autoloads/GensokyoDirector.gd"
DEFAULTS_PREFIX = "mods/gensokyo_director/defaults/"
TEMPLATE_FILE = "mods/gensokyo_director/defaults/narrative_templates.json"
# v1.5 Wave 0：4 张静态表外置；叙事模板是既有运行时必需资源，三变体都收。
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
    VERSION_FILE,
)
PACKS_SOURCE_DIR = "packs"
BUILTIN_PACKS_PREFIX = DEFAULTS_PREFIX + "event_packs/"
PUBLIC_CHARACTERS_SOURCE = "research/gensokyo_director_characters_v1.1_public.json"
PUBLIC_EVENTS_SOURCE = "research/gensokyo_director_events_v1.1_public.json"
BASE_TABLE_FILES = {
    DEFAULTS_PREFIX + "gensokyo_director_characters.json": PUBLIC_CHARACTERS_SOURCE,
    DEFAULTS_PREFIX + "gensokyo_director_events.json": PUBLIC_EVENTS_SOURCE,
}
PUBLIC_CHARACTER_COUNT = 37
PUBLIC_EVENT_COUNT = 22
# public 变体需在打包内存中白名单隔离的 3 张运行时默认表；永不回写磁盘源文件。
TASTE_FALLBACK_FILE = DEFAULTS_PREFIX + "taste_fallback_db.json"
ROOM_OWNERS_FILE = DEFAULTS_PREFIX + "room_owners.json"
NODE_OVERRIDES_FILE = DEFAULTS_PREFIX + "node_overrides.json"
PUBLIC_ISOLATED_RUNTIME_JSON = (TASTE_FALLBACK_FILE, ROOM_OWNERS_FILE, NODE_OVERRIDES_FILE)
CHAR_ID_FULL = re.compile(r"char_[a-z0-9_]+")
VARIANTS = ("personal", "public", "lite")
VARIANT_ALIASES = {"full": "personal"}
VARIANT_TAGS = {
    "personal": "【自用完整打包版：全部运行时 + 公开基础双表 + 全部 21 个内置卡包（392 卡原样）】",
    "public": "【公开打包版：全部运行时 + 37 原版角色公开双表 + 已按白名单隔离非原版角色与隐私的内置卡包】",
    "lite": "【分离版：仅运行时与 4 张保底日常卡，不含公开双表与内置卡包】",
}
OUTPUT_TEMPLATES = {
    "personal": "dist/gensokyo_director_personal_v{version}.pck",
    "public": "dist/gensokyo_director_public_v{version}.pck",
    "lite": "dist/gensokyo_director_lite_v{version}.pck",
}
HEADER = struct.Struct("<4s5IQQ")
BASE = 112
CHAR_TOKEN = re.compile(r"(?<![A-Za-z0-9_])char_[a-z0-9_]+")
CARD_ID_SUFFIX = re.compile(r"(char_[a-z0-9_]+)_c\d{3}$")
PRIVACY = re.compile(
    rb"(?<![a-z])[a-z]:[\\/](?!/)|(?<!\\)(?:\\{2}|\\{4})[a-z0-9][a-z0-9_.-]*\\{1,2}[a-z0-9_$]|"
    rb"(?<![a-z0-9:/])/(?:home|users|mnt|tmp|var/(?:tmp|log)|private|opt|volumes|downloads|workspaces?)/[^\s/]+|"
    rb"(?:auth|token)[.]json\b|-----BEGIN (?:[A-Z ]+ )?PRIVATE KEY-----|"
    rb"(?:sk-|gh[pousr]_|github_pat_|AKIA|AIza)[a-z0-9_\-]{15,}|"
    rb"(?:api[_-]?key|pass(?:word|wd)|access[_-]?token|secret[_-]?key)\s*[:=]\s*[\"'][^\"'\r\n]{8,}|"
    rb"\b(?:save[_-]?slot|game[_-]?save)[a-z0-9_.-]*[.](?:json|sav|save|dat|bin)\b",
    re.I,
)


def normalize_variant(variant: str) -> str:
    variant = VARIANT_ALIASES.get(variant, variant)
    if variant not in VARIANTS:
        raise ValueError(f"未知出包变体：{variant}")
    return variant


def privacy_patterns() -> tuple[re.Pattern[bytes], ...]:
    # 只取当前账号与已有只读样本的文件名。既不读存档内容，也不记录匹配值。
    names = {os.environ.get("USERNAME", ""), os.environ.get("USER", ""), Path.home().name}
    samples = ROOT / "research/_local_save_samples"
    if samples.is_dir():
        for sample in samples.rglob("*"):
            if sample.suffix.lower() in {".json", ".sav", ".save"} and sample.is_file():
                names.update((sample.name, sample.stem))
    literals = b"|".join(re.escape(name.encode("utf-8")) for name in sorted(names) if len(name) >= 3)
    if not literals:
        return (PRIVACY,)
    return (PRIVACY, re.compile(rb"(?<![a-z0-9_])(?:" + literals + rb")(?![a-z0-9_])", re.I))


def _read_text(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _source_bytes(rel: str) -> bytes:
    # 与工作树的换行检出策略无关；固定顺序，不含时间戳。
    return (ROOT / rel).read_bytes().replace(b"\r\n", b"\n")


def read_meta_version() -> str:
    doc = json.loads(_read_text(VERSION_FILE))
    version = str(doc.get("version", ""))
    if doc.get("id") != "GensokyoDirector" or not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError(f"modmeta/mod.json 元数据不符：{doc.get('id')}@{version}")
    return version


def read_script_version() -> str:
    text = _read_text(VERSION_SCRIPT)
    match = re.search(r'const\s+DIRECTOR_VERSION\s*:\s*String\s*=\s*"([^"]+)"', text)
    if match is None or not re.fullmatch(r"\d+\.\d+\.\d+", match.group(1)):
        raise ValueError("GensokyoDirector.gd 缺少合法 DIRECTOR_VERSION")
    return match.group(1)


def align_version() -> str:
    meta = read_meta_version()
    script = read_script_version()
    if meta != script:
        raise ValueError(f"版本号三方对齐失败：modmeta={meta}，DIRECTOR_VERSION={script}")
    return meta


def output_path(variant: str, version: str | None = None) -> Path:
    variant = normalize_variant(variant)
    version = version or align_version()
    return Path(OUTPUT_TEMPLATES[variant].format(version=version))


def filename_version(path: str | Path) -> str:
    match = re.search(r"_v(\d+\.\d+\.\d+)\.pck$", Path(path).name)
    if match is None:
        raise ValueError(f"输出文件名缺少 vX.Y.Z：{Path(path).name}")
    return match.group(1)


def _variant_mod_json(raw: bytes, variant: str) -> bytes:
    meta = json.loads(raw.decode("utf-8"))
    tag = VARIANT_TAGS[variant]
    desc = str(meta.get("description", ""))
    if tag not in desc:
        meta["description"] = f"{tag}{desc}"
    return (json.dumps(meta, ensure_ascii=False, separators=(",", ":"))).encode("utf-8")


def public_whitelist() -> set[str]:
    doc = json.loads(_read_text(PUBLIC_CHARACTERS_SOURCE))
    chars = doc.get("characters")
    if not isinstance(chars, dict) or len(chars) != PUBLIC_CHARACTER_COUNT:
        count = len(chars) if isinstance(chars, dict) else type(chars).__name__
        raise ValueError(f"公开角色表白名单人数异常：{count}")
    return set(chars.keys())


def non_whitelist_refs(text: str, whitelist: set[str]) -> set[str]:
    """返回正文/字段中出现的非白名单 char_* ID；char_name 是占位符，不计。"""
    bad: set[str] = set()
    for token in CHAR_TOKEN.findall(text):
        if token == "char_name" or token in whitelist:
            continue
        suffix = CARD_ID_SUFFIX.fullmatch(token)
        if suffix is not None and suffix.group(1) in whitelist:
            continue
        bad.add(token)
    return bad


def _is_nonwhitelist_char(value: object, whitelist: set[str]) -> bool:
    return (
        isinstance(value, str)
        and value != "char_name"
        and CHAR_ID_FULL.fullmatch(value) is not None
        and value not in whitelist
    )


def _scrub_nonwhitelist(value: object, whitelist: set[str]) -> object:
    """递归移除值为非白名单 char_* 的 dict 条目与 list 元素，保留合法容器结构。"""
    if isinstance(value, dict):
        return {
            key: _scrub_nonwhitelist(item, whitelist)
            for key, item in value.items()
            if not _is_nonwhitelist_char(item, whitelist)
        }
    if isinstance(value, list):
        return [
            _scrub_nonwhitelist(item, whitelist)
            for item in value
            if not _is_nonwhitelist_char(item, whitelist)
        ]
    return value


def _filter_public_runtime_json(target: str, data: bytes, whitelist: set[str]) -> bytes:
    """public 变体内存裁剪 3 张运行时 JSON；仅返回新字节，绝不写回磁盘源文件。"""
    doc = json.loads(data.decode("utf-8-sig"))
    if target == TASTE_FALLBACK_FILE:
        if not isinstance(doc, dict):
            raise ValueError("taste_fallback_db.json 顶层不是对象")
        profiles = doc.get("profiles")
        alias = doc.get("id_alias_map")
        if not isinstance(profiles, dict) or not isinstance(alias, dict):
            raise ValueError("taste_fallback_db.json profiles/id_alias_map 不是对象")
        filtered = dict(doc)
        # schema_version / archetype_defaults 等字段原样保留。
        filtered["profiles"] = {k: v for k, v in profiles.items() if isinstance(k, str) and k in whitelist}
        filtered["id_alias_map"] = {k: v for k, v in alias.items() if isinstance(v, str) and v in whitelist}
    elif target == ROOM_OWNERS_FILE:
        if not isinstance(doc, dict):
            raise ValueError("room_owners.json 顶层不是对象")
        filtered = {k: v for k, v in doc.items() if not _is_nonwhitelist_char(v, whitelist)}
    elif target == NODE_OVERRIDES_FILE:
        if not isinstance(doc, dict):
            raise ValueError("node_overrides.json 顶层不是对象")
        filtered = _scrub_nonwhitelist(doc, whitelist)
    else:
        raise ValueError(f"非公开隔离目标：{target}")
    return json.dumps(filtered, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode("utf-8")


def _card_text(doc: object) -> str:
    return json.dumps(doc, ensure_ascii=False, separators=(",", ":"))


def validate_pack_document(doc: object, source: str) -> list[dict]:
    if not isinstance(doc, dict):
        raise ValueError(f"卡包顶层不是对象：{source}")
    cards = doc.get("cards")
    if not isinstance(cards, list) or not cards:
        raise ValueError(f"卡包 cards 为空或不是数组：{source}")
    seen: set[str] = set()
    for index, card in enumerate(cards):
        if not isinstance(card, dict):
            raise ValueError(f"卡包第 {index} 张卡不是对象：{source}")
        cid = card.get("id")
        if not isinstance(cid, str) or not cid:
            raise ValueError(f"卡包第 {index} 张卡缺少合法 id：{source}")
        if cid in seen:
            raise ValueError(f"卡包内重复卡 id：{source}")
        seen.add(cid)
        if not isinstance(card.get("title"), str) or not isinstance(card.get("director_note"), str):
            raise ValueError(f"卡包卡面字段类型异常：{source}/{cid}")
        when = card.get("when")
        if not isinstance(when, dict):
            raise ValueError(f"卡包 when 不是对象：{source}/{cid}")
        variants = card.get("variants", [])
        if not isinstance(variants, list) or any(not isinstance(row, dict) for row in variants):
            raise ValueError(f"卡包 variants 结构异常：{source}/{cid}")
    return cards


def filter_public_pack(raw: bytes, source: str, whitelist: set[str]) -> bytes | None:
    doc = json.loads(raw.decode("utf-8-sig"))
    cards = validate_pack_document(doc, source)
    kept = [card for card in cards if not non_whitelist_refs(_card_text(card), whitelist)]
    if not kept:
        return None
    cleaned = dict(doc)
    cleaned["cards"] = kept
    # 卡面已清洗；若包级 defaults/元数据仍引用非公开角色，整包隔离。
    cleaned_text = _card_text(cleaned)
    if non_whitelist_refs(cleaned_text, whitelist):
        return None
    return (json.dumps(cleaned, ensure_ascii=False, separators=(",", ":"), sort_keys=True)).encode("utf-8")


def _pack_files() -> list[Path]:
    files = sorted((ROOT / PACKS_SOURCE_DIR).glob("*.json"))
    if not files:
        raise ValueError("packs/ 下没有可打包的卡包")
    return files


def _base_tables() -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for target, source in BASE_TABLE_FILES.items():
        data = _source_bytes(source)
        doc = json.loads(data.decode("utf-8"))
        if target.endswith("gensokyo_director_characters.json"):
            chars = doc.get("characters")
            if not isinstance(chars, dict) or len(chars) != PUBLIC_CHARACTER_COUNT:
                raise ValueError("公开基础角色表人数不是 37")
        else:
            cards = validate_pack_document(doc, source)
            if len(cards) != PUBLIC_EVENT_COUNT:
                raise ValueError(f"公开基础事件卡数量异常：{len(cards)}")
            if non_whitelist_refs(data.decode("utf-8"), public_whitelist()):
                raise ValueError("公开基础事件表引用了非原版角色")
        out[target] = data
    return out


def sources(variant: str) -> dict[str, bytes]:
    variant = normalize_variant(variant)
    out: dict[str, bytes] = {}
    for name in FILES:
        data = _source_bytes(name)
        if name == VERSION_FILE:
            data = _variant_mod_json(data, variant)
        out[name] = data
    if variant == "lite":
        return out

    out.update(_base_tables())
    if variant == "personal":
        for pack in _pack_files():
            data = pack.read_bytes()
            validate_pack_document(json.loads(data.decode("utf-8-sig")), pack.name)
            out[BUILTIN_PACKS_PREFIX + pack.name] = data
    else:
        whitelist = public_whitelist()
        # P1：public 变体在内存中按 37 原版白名单隔离 3 张运行时默认表，绝不改写磁盘。
        for target in PUBLIC_ISOLATED_RUNTIME_JSON:
            out[target] = _filter_public_runtime_json(target, out[target], whitelist)
        for pack in _pack_files():
            data = filter_public_pack(pack.read_bytes(), pack.name, whitelist)
            if data is not None:
                out[BUILTIN_PACKS_PREFIX + pack.name] = data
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


def _verify_indoor_spots(doc: object) -> None:
    tables = (
        "INDOOR_NODES",
        "PRIVATE_ROOMS",
        "PRIVATE_KEYWORDS",
        "BATH_SPOTS_PUBLIC",
        "BATH_SPOTS_PRIVATE",
        "BATH_SPOTS_INDOOR",
        "LODGING_INDOOR_SPOTS",
        "PUBLIC_INDOOR_SPOTS",
        "OUTDOOR_EXPLICIT_SPOTS",
    )
    expected = set(tables) | {"INDOOR_LIGHT_HINT"}
    if not isinstance(doc, dict) or set(doc.keys()) != expected:
        raise ValueError("indoor_spots.json 顶层键不完整")
    for name in tables:
        if name == "PRIVATE_KEYWORDS":
            continue
        value = doc[name]
        if not isinstance(value, dict) or not value:
            raise ValueError(f"indoor_spots.json {name} 不是非空对象")
    keywords = doc["PRIVATE_KEYWORDS"]
    if not isinstance(keywords, list) or not keywords or any(not isinstance(row, str) or not row for row in keywords):
        raise ValueError("indoor_spots.json PRIVATE_KEYWORDS 结构异常")
    if not isinstance(doc["INDOOR_LIGHT_HINT"], str) or not doc["INDOOR_LIGHT_HINT"]:
        raise ValueError("indoor_spots.json INDOOR_LIGHT_HINT 结构异常")


def _verify_payload_semantics(target: str, data: bytes, variant: str, version: str) -> dict:
    text = data.decode("utf-8", errors="strict")
    stats = {"packs": 0, "cards": 0}
    if target == VERSION_FILE:
        meta = json.loads(text)
        if meta.get("id") != "GensokyoDirector" or meta.get("version") != version:
            raise ValueError(f"包内 modmeta 版本不符：{meta.get('id')}@{meta.get('version')}")
        if VARIANT_TAGS[variant] not in str(meta.get("description", "")):
            raise ValueError("包内 modmeta 缺少变体说明")
    elif target == TEMPLATE_FILE:
        doc = json.loads(text)
        if not isinstance(doc, dict) or not isinstance(doc.get("header"), str) or not isinstance(doc.get("tones"), dict):
            raise ValueError("叙事模板文件结构异常")
    elif target == "mods/gensokyo_director/defaults/taste_fallback_db.json":
        doc = json.loads(text)
        if not isinstance(doc, dict) or not isinstance(doc.get("schema_version"), str) or not all(
            isinstance(doc.get(k), dict) for k in ("archetype_defaults", "id_alias_map", "profiles")
        ):
            raise ValueError("taste_fallback_db.json 顶层 4 键结构异常")
    elif target == "mods/gensokyo_director/defaults/indoor_spots.json":
        _verify_indoor_spots(json.loads(text))
    elif target in (
        "mods/gensokyo_director/defaults/node_overrides.json",
        "mods/gensokyo_director/defaults/room_owners.json",
    ):
        doc = json.loads(text)
        if not isinstance(doc, dict) or not doc:
            raise ValueError(f"{Path(target).name} 结构异常")
    elif target.endswith("gensokyo_director_characters.json"):
        if variant == "lite":
            raise ValueError("分离版不应包含公开角色表")
        doc = json.loads(text)
        chars = doc.get("characters")
        if not isinstance(chars, dict) or len(chars) != PUBLIC_CHARACTER_COUNT:
            raise ValueError(f"内置公开角色表人数异常：{len(chars) if isinstance(chars, dict) else type(chars)}")
    elif target.endswith("gensokyo_director_events.json"):
        if variant == "lite":
            raise ValueError("分离版不应包含公开事件卡表")
        cards = validate_pack_document(json.loads(text), target)
        if len(cards) != PUBLIC_EVENT_COUNT:
            raise ValueError(f"内置公开事件卡数量异常：{len(cards)}")
        if variant == "public" and non_whitelist_refs(text, public_whitelist()):
            raise ValueError("公开版基础事件表含非原版角色")
    elif target.startswith(BUILTIN_PACKS_PREFIX):
        if variant == "lite":
            raise ValueError("分离版不应包含内置 event_packs")
        cards = validate_pack_document(json.loads(text), target)
        if variant == "public" and non_whitelist_refs(text, public_whitelist()):
            raise ValueError(f"公开版卡包残留非原版角色：{target}")
        stats["packs"] = 1
        stats["cards"] = len(cards)
    return stats


def verify(raw: bytes, expected: dict[str, bytes], variant: str, version: str) -> dict:
    variant = normalize_variant(variant)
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
    stats = {"entries": len(expected), "packs": 0, "cards": 0}
    for target, source in expected.items():
        if variant == "lite" and target.startswith(DEFAULTS_PREFIX) and target not in RUNTIME_DEFAULT_FILES:
            raise ValueError(f"分离版禁止打入内置默认包：{target}")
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
        if any(pattern.search(data) for pattern in privacy):
            raise ValueError(f"隐私检测命中：{target}（不回显内容）")
        row = _verify_payload_semantics(target, data, variant, version)
        # P1 强断言：public 变体的 3 张运行时 JSON 必须 0 非白名单 char_* 残留。
        if variant == "public" and target in PUBLIC_ISOLATED_RUNTIME_JSON:
            leaks = non_whitelist_refs(data.decode("utf-8"), public_whitelist())
            if leaks:
                raise ValueError(f"公开版运行时 JSON 残留非原版角色：{target}（{len(leaks)} 处）")
        stats["packs"] += row["packs"]
        stats["cards"] += row["cards"]
        if target in BASE_TABLE_FILES:
            seen_defaults.append(target)
        print(f"  {target} ({size} bytes)")
        cursor += size
    if variant in ("personal", "public") and sorted(seen_defaults) != sorted(BASE_TABLE_FILES.keys()):
        raise ValueError("完整/公开版缺少内置公开双表")
    if variant == "lite" and seen_defaults:
        raise ValueError("分离版意外包含内置默认表")
    if variant == "public" and stats["packs"] == 0:
        raise ValueError("公开版没有任何可用内置卡包")
    if cursor != directory or index.read(1):
        raise ValueError("包中有未登记的数据")
    return stats


def _read_pck_modmeta_version(raw: bytes) -> str:
    _, _, _, _, _, _, _, directory = HEADER.unpack_from(raw)
    index = io.BytesIO(raw[directory:])
    count, = struct.unpack("<I", index.read(4))
    for _ in range(count):
        length, = struct.unpack("<I", index.read(4))
        name = index.read(length)
        offset, size, _, _ = struct.unpack("<QQ16sI", index.read(36))
        if name.rstrip(b"\x00") == b"modmeta/mod.json":
            doc = json.loads(raw[BASE + offset:BASE + offset + size].decode("utf-8"))
            return str(doc.get("version", ""))
    raise ValueError("包内缺少 modmeta/mod.json")


def assert_three_way_alignment(path: Path, raw: bytes, version: str) -> None:
    file_version = filename_version(path)
    package_version = _read_pck_modmeta_version(raw)
    script_version = read_script_version()
    if not (file_version == package_version == script_version == version):
        raise ValueError(
            f"版本号三方对齐失败：文件名={file_version}，包内={package_version}，DIRECTOR_VERSION={script_version}"
        )


def verify_package(path: Path, variant: str) -> dict:
    version = align_version()
    raw = path.read_bytes()
    expected = sources(variant)
    stats = verify(raw, expected, normalize_variant(variant), version)
    assert_three_way_alignment(path, raw, version)
    return stats


def _run_variant(variant: str, verify_only: bool) -> None:
    variant = normalize_variant(variant)
    version = align_version()
    rel_out = output_path(variant, version)
    out = ROOT / rel_out
    print(f"{rel_out.as_posix()} [{variant}]: PCK v4, Godot 4.7.2, flags=2, file_base=112")
    if filename_version(rel_out) != version:
        raise ValueError("输出文件名版本号与待构建版本不一致")
    if verify_only:
        if not out.is_file():
            candidates = sorted((ROOT / "dist").glob(f"gensokyo_director_{variant}_v*.pck"))
            if len(candidates) != 1:
                raise ValueError(f"找不到唯一待核验成品：{rel_out.as_posix()}")
            out = candidates[0]
        raw = out.read_bytes()
        stats = verify_package(out, variant)
    else:
        expected = sources(variant)
        out.parent.mkdir(parents=True, exist_ok=True)
        staged = NamedTemporaryFile(dir=out.parent, prefix=f".{out.name}.", suffix=".tmp", delete=False)
        tmp = Path(staged.name)
        try:
            with staged:
                staged.write(encode(expected))
            raw = tmp.read_bytes()
            stats = verify(raw, expected, variant, version)
            os.replace(tmp, out)
        finally:
            tmp.unlink(missing_ok=True)
        assert_three_way_alignment(out, raw, version)
    print(
        f"Verified [{variant}]: {stats['entries']} entries, packs={stats['packs']}, "
        f"cards={stats['cards']}, {len(raw)} bytes, privacy_hits=0, extra_entries=0"
    )
    print(f"SHA256 [{variant}]", hashlib.sha256(raw).hexdigest())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true", help="只核验现有成品")
    parser.add_argument(
        "--variant",
        choices=("personal", "public", "lite", "all", "full"),
        default="all",
        help="构建变体：personal（自用完整）/ public（公开隔离）/ lite（分离）/ all（三版本）",
    )
    args = parser.parse_args()
    if args.variant == "all":
        variants = VARIANTS
    else:
        variants = (normalize_variant(args.variant),)
    for variant in variants:
        _run_variant(variant, args.verify_only)


if __name__ == "__main__":
    main()
