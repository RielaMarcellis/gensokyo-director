#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
《幻想乡动势 / gensokyo-director》事件卡校验 + v1.1 公式曲线拟合模拟器（零第三方依赖，Python 3.8+）

v1.1 能力：
  1. 双 JSON 白名单校验（v1.1 新字段 enabled / gender / close_to / agenda / time_slots / variants），
     逐卡隔离：坏卡只跳过该卡并精准报出 ID，绝不整份作废。
  2. notes.gd 650 字符预算校验（最坏情况：最长角色名 + 室内入场提示 + 预约提示 + 占位符满载）。
  3. 空占位符残句检查（{agenda}/{last_memo}/{pending_promise} 必须独立成句，空值整句省略后不留残句）。
  4. 反白噪音检查（卡面缺具体物件 / 目的 / 场外感官细节时预警）。
  5. 逐行复刻 director_engine.gd v1.1 抽签管线（硬排除 → 社交权重 → roam ×2 → salience → 生面孔封顶 →
     场景×关系乘子 & offstage 同量纲 → CK3 外门 → W_floor 空签），并可用 --engine 直接解析 .gd 常量比对同步。
  6. 3000 模拟日（30 回合/天，15% 红线，退场后空闲回合冷却）× low/medium/high、5 场景评估、
     early/mid/late 预设、W_floor 极端空池测试、roam_plan 顺路加权测试、洗浴同性过滤测试，
     对照 research/v1_1_formula_benchmark_and_targets.md §3 五组硬指标逐项判 PASS/FAIL。
  6b. 开局破冰（仅公共区）：熟人 < 12 时放宽 public 生面孔封顶，第 6 组指标验证私密场景零加成。
  7. --fit：W_floor 在 24~60 网格扫描，给出全部硬指标同时达标的区间与定稿值。
  8. --selftest：快/慢两条抽签路径逐位等价、坏卡隔离、残句检测、性别过滤、浮点 roam 等内置单测。

用法：
  python3 gensokyo_director_card_tester.py \
      --events data/gensokyo_director_events_v1.1_personal.json \
      --chars  data/gensokyo_director_characters_v1.1_personal.json \
      --engine mods/gensokyo_director/director_engine.gd \
      --report fit_report.md
  可选：--days 3000  --w-floor 40  --fit  --selftest  --pace medium  --preset mid
退出码：0 = 全部硬指标 PASS；1 = 配置被拒收；2 = 有硬指标 FAIL；3 = 与 director_engine.gd 常量不同步 / 自测失败。
"""

import argparse
import copy
import json
import math
import os
import random
import re
import sys

TESTER_VERSION = "1.2-ux"
TASTE_DB_PATH = ""
# 夜雀食堂官方标签（与 mystia_full_guests_db metadata 的 food_tag_map / beverage_tag_map 一致）
OFFICIAL_FOOD = {"流行厌恶", "流行喜爱", "黑暗物质", "昂贵", "实惠", "大份", "肉", "水产", "素", "家常", "高级", "传说", "重油", "清淡", "下酒",
                 "饱腹", "山珍", "海味", "和风", "西式", "中华", "咸", "鲜", "甜", "生", "招牌", "适合拍照", "凉爽", "灼热", "力量涌现", "猎奇",
                 "文化底蕴", "菌类", "不可思议", "小巧", "梦幻", "特产", "果味", "汤羹", "烧烤", "辣", "燃起来了", "酸", "忧郁之毒", "毒", "天罚"}
OFFICIAL_DRINK = {"无酒精", "低酒精", "中酒精", "高酒精", "可加冰", "可加热", "烧酒", "清酒", "鸡尾酒", "西洋酒", "利口酒", "啤酒", "直饮",
                  "水果", "甘", "辛", "苦", "气泡", "古典", "现代", "提神"}

# ==============================================================================
# 【引擎常量镜像】必须与 director_engine.gd 完全一致（--engine 会逐项比对）
# ==============================================================================
ENGINE = {
    "PACE": {"low": [8, 1], "medium": [5, 2], "high": [3, 3]},
    "NEW_DAY_IDLE": 5,
    "CHAR_COOLDOWN": 180,
    "DELTA": 10.0,
    "STREAK_DECAY": 0.65,
    "ROAM_MULT": 2.0,
    "W_FLOOR": 40.0,
    "EARLY_KNOWN_THRESHOLD": 12.0,
    "EARLY_STRANGER_BONUS": 1.2,
    "DEFAULT_GENDER": "female",
    # v1.2 UX（P1-1）：频率档位外门系数，与 director_engine.gd GATE_MULT 逐项一致
    "GATE_MULT": {"low": 0.85, "medium": 1.0, "high": 1.25},
    "SCENES": {
        "public": {"quiet": 1.0, "owner": 1.0, "lover": 1.0, "circle": 1.0, "known": 1.0, "stranger": 1.0, "offstage": 1.0},
        "other_private": {"quiet": 0.5, "owner": 3.0, "lover": 1.5, "circle": 1.0, "known": 0.05, "stranger": 0.05, "offstage": 0.5},
        "home_bedroom": {"quiet": 0.5, "owner": 0.4, "lover": 1.5, "circle": 0.4, "known": 0.4, "stranger": 0.05, "offstage": 0.5},
        "public_bath": {"quiet": 0.6, "owner": 0.8, "lover": 1.0, "circle": 0.8, "known": 0.8, "stranger": 0.3, "offstage": 0.6},
        "private_bath": {"quiet": 0.3, "owner": 0.4, "lover": 1.5, "circle": 0.4, "known": 0.4, "stranger": 0.02, "offstage": 0.3},
    },
}
TIME_SLOTS = ["morning", "noon", "afternoon", "evening", "night"]

# v1.2 Phase 1A/1B：store.gd OPTION_DEFAULTS 的镜像（--store 会逐项比对）
STORE_DEFAULTS = json.loads(r'''{
	"crowd_limit_public": 5,
	"crowd_limit_private": 3,
	"crowd_limit_total": 6,
	"allow_intimacy_visitor": false,
	"arrival_draw": true,
	"nodes": {
		"human_village": {"access": "open", "max_tier": 5, "home_group": "village"},
		"suzunaan": {"access": "open", "max_tier": 5, "home_group": "village"},
		"thwiki_suzunaan": {"access": "open", "max_tier": 5, "home_group": "village"},
		"thwiki_nitunting": {"access": "open", "max_tier": 5, "home_group": "village"},
		"thwiki_ryuujin": {"access": "open", "max_tier": 5, "home_group": "village"},
		"thwiki_aqshouse": {"access": "secluded", "max_tier": 5, "home_group": "village", "residents": ["char_akyuu"], "local_mult": 2.6, "traveler_cap": 0.30},
		"hieda_residence": {"access": "secluded", "max_tier": 5, "home_group": "village", "residents": ["char_akyuu"], "local_mult": 2.6, "traveler_cap": 0.30},
		"hakurei_shrine": {"access": "open", "max_tier": 5},
		"kourindou": {"access": "open", "max_tier": 5},
		"misty_lake": {"access": "open", "max_tier": 5},
		"moriya_shrine": {"access": "open", "max_tier": 5},
		"moriya_sando": {"access": "open", "max_tier": 5},
		"thwiki_temple": {"access": "open", "max_tier": 5},
		"thwiki_ropeway": {"access": "open", "max_tier": 5},
		"beast_path": {"access": "open", "max_tier": 3},
		"thwiki_kappasmarket": {"access": "open", "max_tier": 3},
		"thwiki_setdownpool": {"access": "open", "max_tier": 3},
		"old_hell_street": {"access": "open", "max_tier": 2, "cluster": "underworld"},
		"thwiki_oldhell": {"access": "open", "max_tier": 2, "cluster": "underworld"},
		"bamboo_forest_of_the_lost": {"access": "secluded", "max_tier": 3, "traveler_cap": 0.25},
		"magic_forest": {"access": "secluded", "max_tier": 3},
		"scarlet_devil_mansion_gate": {"access": "secluded", "max_tier": 3},
		"youkai_mountain": {"access": "secluded", "max_tier": 3},
		"nameless_hill": {"access": "secluded", "max_tier": 3},
		"moriya_waterfall": {"access": "secluded", "max_tier": 3},
		"scene_096d6n": {"access": "secluded", "max_tier": 3},
		"thwiki_frogpool": {"access": "secluded", "max_tier": 3},
		"thwiki_valley": {"access": "secluded", "max_tier": 3},
		"thwiki_temple_graveyard": {"access": "secluded", "max_tier": 3},
		"underground_cave": {"access": "secluded", "max_tier": 3, "cluster": "underworld"},
		"eientei": {"access": "secluded", "max_tier": 2, "traveler_cap": 0.15},
		"kasen_palace": {"access": "secluded", "max_tier": 2, "visitor_mode": "whitelist", "allowed_visitors": ["char_komachi_th09", "char_reimu_th06"]},
		"moriya_ex": {"access": "secluded", "max_tier": 2},
		"scarlet_devil_mansion_interior": {"access": "secluded", "max_tier": 2, "visitor_mode": "whitelist", "allowed_visitors": ["char_reimu_th06", "char_marisa_th06", "char_aya_th09", "char_alice_th07", "char_youmu_th07", "char_yuyuko_th07", "char_yukari_th07", "char_komachi_th09", "char_sanae_x1", "char_cirno_th06", "char_reisen_th08"]},
		"sunflower_field": {"access": "secluded", "max_tier": 2},
		"road_of_reconsideration": {"access": "secluded", "max_tier": 2},
		"sanzu_river": {"access": "secluded", "max_tier": 2},
		"hakugyokurou": {"access": "secluded", "max_tier": 2, "traveler_cap": 0.15},
		"mayohiga": {"access": "secluded", "max_tier": 2},
		"thwiki_scripturehall": {"access": "secluded", "max_tier": 2},
		"thwiki_user_9edd3ea7c129a41e": {"access": "secluded", "max_tier": 2},
		"chireiden": {"access": "secluded", "max_tier": 2, "cluster": "underworld", "visitor_mode": "whitelist", "allowed_visitors": ["char_reimu_th06", "char_marisa_th06"]},
		"thwiki_chireipalace": {"access": "secluded", "max_tier": 2, "cluster": "underworld"},
		"thwiki_blowhole": {"access": "secluded", "max_tier": 2, "cluster": "underworld"},
		"thwiki_deep_road": {"access": "secluded", "max_tier": 2, "cluster": "underworld"},
		"thwiki_blazing_ruins": {"access": "secluded", "max_tier": 2, "cluster": "underworld"},
		"thwiki_reactor": {"access": "secluded", "max_tier": 2, "cluster": "underworld"},
		"th16_backdoor": {"access": "secluded", "max_tier": 2, "cluster": "backdoor"}
	},
	"immersion": {
		"enabled": true,
		"pending_power_tier": 5,
		"curfew_min_tier": 5,
		"nocturnal_tag": "夜行",
		"secluded_traveler_mult": 0.25,
		"secluded_local_mult": 2.3,
		"secluded_invited_cap": 0.30,
		"secluded_traveler_cap": 0.20,
		"local_exempt_penalty_tags": ["宅居"],
		"hide_nonlocal_agenda": true,
		"rest_spot_keywords": ["客房", "卧室", "私室", "寝殿"],
		"rest_reason_keywords": ["歇息", "休息", "睡觉", "就寝"]
	},
	"remote": {
		"regions": {
			"chireiden": "underworld",
			"old_hell_street": "underworld",
			"underground_cave": "underworld",
			"thwiki_chireipalace": "underworld",
			"thwiki_oldhell": "underworld",
			"thwiki_blowhole": "underworld",
			"thwiki_deep_road": "underworld",
			"thwiki_blazing_ruins": "underworld",
			"thwiki_reactor": "underworld",
			"th16_backdoor": "backdoor"
		},
		"lore_mobility_floor": {
			"char_koishi_th11": 1.0
		},
		"b_base": 0.35,
		"m_floor": 0.1,
		"tag_factors": {
			"爱热闹": 1.3,
			"爱搞事": 1.3,
			"猎奇": 1.2,
			"宅居": 0.6
		},
		"f_tags_min": 0.5,
		"f_tags_max": 1.6,
		"cap_normal": 0.06,
		"cap_incident": 0.15,
		"related_mult": 1.5,
		"cooldown_mins": 1440,
		"arrival_reasons": {
			"underworld": {
				"normal": [
					"难得上来地表采买几样稀罕物件，顺路过来透透气。",
					"正好到地表替人捎点东西，碰巧绕到这附近歇脚。",
					"在偏远地方待闷了，难得抽空上地表走动一圈。",
					"听说地表最近有新鲜玩意儿，特地上来看看顺便逛逛。",
					"上来地表置办些日用杂货，返程前顺道过来转转。"
				],
				"incident": [
					"最近幻想乡风声不太平，连偏远地方的人也上来打探动静。",
					"听说地表闹了异变，难得上来一趟顺便看看情况。",
					"外头动静传到了偏远地界，特意上来确认没波及自家。",
					"趁着异变闹腾上来打听些风声，顺路路过这里。"
				],
				"related": [
					"这场异变似乎牵连到了自家地界，特意上来查探线索。",
					"地界边缘出现了异变余波，不得不上来地表走一趟。",
					"察觉异变源头和这边有关联，特意赶上来打听近况。"
				]
			},
			"backdoor": {
				"normal": [
					"从后户那边绕出来办点小事，顺路过来看看。",
					"难得从后户之国出来走走，碰巧路过这附近。",
					"受托打听些人间的风声，顺道从后户出来转转。"
				],
				"incident": [
					"幻想乡最近不太平，特意从后户出来打探动静。",
					"外头闹得厉害，被派出来看看是什么情形。"
				],
				"related": [
					"这场异变和后户那边有些牵连，特意出来查探。"
				]
			},
			"_default": {
				"normal": [
					"难得出一趟远门，顺路过来歇歇脚。",
					"从偏远的地界过来办点事，碰巧路过这里。",
					"好久没出远门，趁空出来四处走走。"
				],
				"incident": [
					"最近风声不太平，从远处过来打探些消息。",
					"听说这边闹了异变，特意过来看看情况。"
				],
				"related": [
					"这场异变似乎牵连到自家地界，特意过来查探。"
				]
			}
		}
	},
	"world": {
		"m_min": 0.7,
		"m_max": 1.5,
		"season_match": 1.15,
		"season_off": 0.85,
		"incident_card_tags": [
			"正事",
			"猎奇",
			"调查"
		],
		"incident_boost": 1.3,
		"incident_window_days": 3,
		"incident_fade_days": 3,
		"crisis_by_stage": [
			1.0,
			1.3,
			1.6,
			2.0
		],
		"rumor_holder_mult": 1.15,
		"rumor_max_uses": 2,
		"rumor_max_age_days": 5,
		"rumor_top_n": 3,
		"date_guard_mins": 300,
		"hook_max": 70,
		"rumor_prefix": "若聊得顺，可顺口提起近来的传闻：",
		"incident_hooks": [
			"最近幻想乡不太平，路上不少人在小声议论异变的事。",
			"这几天风声有些紧，谈话间可以带出对异变的一两句担忧。",
			"近来人心有点浮动，异变的传闻在各处慢慢发酵。"
		]
	},
	"taste": {
		"card_ids": [
			"motive_drink",
			"motive_food",
			"mystia_stall"
		],
		"suppress_stage": 2,
		"suppress_mult": 0.5,
		"cooldown_visits": 2,
		"hook_max": 70
	}
}''')

# ==============================================================================
# 【模拟环境配置区】research/v1_1_formula_benchmark_and_targets.md §2 固定测试基准
# ==============================================================================
SIM_ENV = {
    "wake_start_mins": 7 * 60,          # 07:00 起床
    "turns_per_day": 30,                # 30 回合/天
    "mins_per_turn_range": (25, 35),    # 每回合 25~35 分钟（30 回合 ≈ 07:00→22:00）
    "redline_block_prob": 0.15,         # 15% 红线跳过（理想化校准口径：亲密/弹幕/满 3 人/跨大地图，不计空闲；真实移动 / 拥挤 / 丢签见 simulate_player_flow）
    "sim_days": 3000,
    "rng_seed": 20261211,
    # 时段划分（world.gd 负责真实判定；此处为模拟口径，左闭右开，单位：当日分钟）
    "time_slot_bounds": [("morning", 360, 660), ("noon", 660, 840), ("afternoon", 840, 1020),
                         ("evening", 1020, 1260), ("night", 1260, 1740)],
    # 角色冷却写入时机：卡冷却在触发时写；角色 180 分钟冷却在告辞结算时写（退场后起算）
    "char_cooldown_at": "departure",
    # 同 bind_node 居民（characters.json 不含 bind_node，由 world.gd 运行时提供；此处为模拟口径）
    "bind_nodes": {
        "char_reimu_th06": "hakurei_shrine", "char_th16_aunn": "hakurei_shrine",
        "char_keine_th06": "human_village", "char_akyuu": "human_village", "char_kosuzu": "human_village",
        "char_sakuya_th06": "scarlet_devil_mansion", "char_remilia_th06": "scarlet_devil_mansion",
        "char_patchouli_th06": "scarlet_devil_mansion", "char_meiling_th06": "scarlet_devil_mansion",
        "char_eirin_th08": "eientei", "char_kaguya_th08": "eientei", "char_reisen_th08": "eientei",
        "char_tewi_th08": "eientei", "char_marisa_th06": "forest_of_magic", "char_alice_th07": "forest_of_magic",
        # v1.2 M2：偏远区角色按 CardDB 真实 bind_node（地底 / 旧地狱 8 人 + 后户之国 3 人）
        "char_kisume_th11": "underground_cave", "char_yamame_th11": "underground_cave",
        "char_parsee_th11": "old_hell_street", "char_yuugi_th11": "old_hell_street",
        "char_satori_th11": "chireiden", "char_rin_th11": "chireiden", "char_utsuho_th11": "chireiden",
        "char_koishi_th11": "chireiden",
        "char_th16_mai": "th16_backdoor", "char_th16_okina": "th16_backdoor", "char_th16_satono": "th16_backdoor",
    },
    # M2：模拟中玩家已踏足的偏远区（cluster）；默认都没去过
    "remote_visited_clusters": {},
    # 三档存档人际预设：cid -> (好感, 情节备忘条数)
    "presets": {
        "early": {
            "desc": "early 开局期（3 熟人，0 约定，0 恋人）",
            "known": {"char_reimu_th06": (25.0, 3), "char_cirno_th06": (5.0, 1), "char_rinnosuke_th06": (10.0, 1)},
            "lovers": [], "hooks": {}, "roam": [],
        },
        "mid": {
            "desc": "mid 中期（对齐脱敏测试样本：21 熟人，最高好感 82，11 名角色有当日 daily_roam_plan）",
            "known": {
                "char_reimu_th06": (82.0, 12), "char_marisa_th06": (60.0, 8), "char_suika_th075": (55.0, 6),
                "char_eirin_th08": (50.0, 7), "char_mystia_th08": (45.0, 5), "char_alice_th07": (40.0, 5),
                "char_aya_th09": (35.0, 4), "char_keine_th06": (35.0, 4), "char_rinnosuke_th06": (30.0, 3),
                "char_nitori_th09": (30.0, 3), "char_kasen": (30.0, 3), "char_komachi_th09": (25.0, 3),
                "char_youmu_th07": (25.0, 3), "char_sanae_x1": (25.0, 3), "char_kosuzu": (25.0, 3),
                "char_tewi_th08": (20.0, 2), "char_cirno_th06": (20.0, 2), "char_sakuya_th06": (20.0, 2),
                "char_mokou_th06": (20.0, 2), "char_reisen_th08": (20.0, 2), "char_akyuu": (20.0, 2),
            },
            "lovers": [], "hooks": {"char_eirin_th08": 4, "char_suika_th075": 4},
            # (cid, node, start, end)；故意混入 float 分钟以覆盖读档 float→int 兼容
            "roam": [
                ("char_keine_th06", "human_village", 480, 1080), ("char_kosuzu", "human_village", 540.0, 900.0),
                ("char_sakuya_th06", "human_village", 600, 720), ("char_mystia_th08", "human_village", 1080, 1320),
                ("char_youmu_th07", "human_village", 780, 870), ("char_reisen_th08", "human_village", 900.0, 1020.0),
                ("char_aya_th09", "youkai_mountain", 420, 1200), ("char_nitori_th09", "youkai_mountain", 480, 960),
                ("char_marisa_th06", "forest_of_magic", 420, 900), ("char_eirin_th08", "eientei", 420, 1380),
                ("char_tewi_th08", "bamboo_forest_of_the_lost", 600, 1080),
            ],
        },
        "late": {
            "desc": "late 后期（30 熟人 + 2 位恋人/配偶 affection 95+）",
            "known": {
                "char_reimu_th06": (98.0, 24), "char_alice_th07": (95.0, 18), "char_marisa_th06": (80.0, 14),
                "char_suika_th075": (72.0, 10), "char_eirin_th08": (65.0, 9), "char_mystia_th08": (60.0, 8),
                "char_aya_th09": (55.0, 7), "char_keine_th06": (55.0, 7), "char_rinnosuke_th06": (50.0, 6),
                "char_nitori_th09": (50.0, 6), "char_kasen": (50.0, 6), "char_komachi_th09": (45.0, 6),
                "char_youmu_th07": (45.0, 6), "char_sanae_x1": (45.0, 6), "char_kosuzu": (45.0, 6),
                "char_tewi_th08": (40.0, 5), "char_cirno_th06": (40.0, 5), "char_sakuya_th06": (40.0, 5),
                "char_mokou_th06": (40.0, 5), "char_reisen_th08": (40.0, 5), "char_akyuu": (35.0, 4),
                "char_remilia_th06": (35.0, 4), "char_patchouli_th06": (30.0, 4), "char_yuyuko_th07": (30.0, 4),
                "char_kaguya_th08": (30.0, 3), "char_meiling_th06": (30.0, 3), "char_chen_th07": (25.0, 3),
                "char_ran_th07": (25.0, 3), "char_yukari_th07": (25.0, 3), "char_koishi_th11": (20.0, 2),
            },
            "lovers": ["char_reimu_th06", "char_alice_th07"],
            "hooks": {"char_alice_th07": 4, "char_reimu_th06": 4}, "roam": [],
        },
    },
    # 五类典型测试场景（§2.3）
    "scenes": {
        "public": {"label": "① 公共区 human_village", "scene_type": "public", "location": "human_village",
                   "sub_spot": "主区域", "owner": "", "bath_present": []},
        "other_private": {"label": "② 他人私室 巫女后堂起居室（房主灵梦）", "scene_type": "other_private",
                          "location": "hakurei_shrine", "sub_spot": "巫女后堂起居室", "owner": "char_reimu_th06",
                          "bath_present": []},
        "home_bedroom": {"label": "③ 自家主卧 私宅主卧", "scene_type": "home_bedroom", "location": "player_home",
                         "sub_spot": "私宅主卧", "owner": "", "bath_present": []},
        "public_bath": {"label": "④ 大众浴池 村中汤屋·大众浴池", "scene_type": "public_bath", "location": "human_village",
                        "sub_spot": "村中汤屋·大众浴池", "owner": "", "bath_present": []},
        "private_bath": {"label": "⑤ 贷切私汤 村中汤屋·贷切私汤", "scene_type": "private_bath", "location": "human_village",
                         "sub_spot": "村中汤屋·贷切私汤", "owner": "", "bath_present": []},
    },
    "scene_eval_mins": 600,          # 场景静态评估的当日分钟（10:00，morning 时段）
    "roam_test": {"preset": "mid", "scene": "public", "mins": 840, "expect_hits": 3},  # 14:00 恰有 3 人顺路
    # notes.gd 拼接（预算按最坏情况估算）
    "notes_char_budget": 650,
    "notes_warn_margin": 40,
    "worst_name": "爱丽丝·玛格特洛依德",
    "notes_header": "【幻想乡动势·仅本回合】{name}先开口，把全名和第一句对白放在一处，在 cast_sync_cast 中列出 {cid}。",
    "notes_relation_longest": "两人已有交集，可接续已有的话头，不凭空编旧事；称呼与距离感按既有关系拿捏。",
    "notes_indoor": "此刻在室内，按她的性格与能力自然进场，不要无交代直接站在屋里。",
    "notes_appointment": "若形成了具体约定，请在回复 JSON 的 state_and_memory_updates.add_memory_hooks 中记录一条；随口说说不算约定。",
    "placeholder_wrappers": {"agenda": "她近来在忙：{x}。", "last_memo": "最近一次往来：{x}。",
                             "pending_promise": "尚有未完约定：{x}。", "arrival_reason": "这趟过来的由头：{x}"},
    "placeholder_max": 30,
    # 体检阈值
    "warn_over_dominant_pct": 12.0,
    "warn_ghost_egg_pct": 0.50,
    "fit_grid": [24, 28, 32, 36, 40, 44, 48, 52, 56, 60],
    "flow_days_max": 1000,          # 行为流双画像每格最多模拟日数（24 格 × 30 回合；与「真实混合路线」同口径取 1000）
}

# §3 五组硬指标（数值区间即裁判标准；"~" 目标统一取 ±10% 相对容差）
TARGETS = {
    "medium_avg": (1.70, 2.00), "medium_zero_pct_max": 3.0,
    "medium_first": (3.0, 6.0), "medium_second": (15.0, 20.0),
    "low_avg": (0.95, 1.00), "low_first": (6.0, 10.0),
    "high_avg": (2.60, 2.95), "high_gap": (6.0, 8.0),
    "scene_rate": {"public": (27.0, 33.0), "public_bath": (16.2, 19.8),
                   "other_private": (13.5, 16.5), "private_bath": (8.1, 9.9)},
    "empty_floor_min": 85.0, "empty_stranger_max": 15.0, "public_dilution_max": 5.0,
    "private_circle_min": 85.0, "private_outsider_max": 10.0,
    "bedroom_stranger_max": 5.0, "bedroom_dominant_min": 50.0, "bedroom_high_aff": 60.0,
    "offstage_max": 15.0,
    "roam_ratio": (1.8, 2.5), "roam_keep_min": 0.75, "roam_keep_aff": 50.0,
    "early_public_offstage_max": 40.0, "early_public_repeat_max": 10.0,
}

# ==============================================================================
# 第一部分：v1.1 白名单校验（逐卡隔离）+ 650 预算 + 残句 + 反白噪音
# ==============================================================================
POOL_KEYS = {"stranger_cap", "idle_share", "familiarity_half", "familiarity_floor"}
OPTIONAL_POOL_KEYS = {"w_floor"}   # 引擎已支持 events.pool.w_floor 覆写；director_content.gd 需同步收录
CARD_KEYS = {"type", "enabled", "base_weight", "salience", "cooldown_mins", "base_turns", "when",
             "weight_modifiers", "appointment", "encounter"}
CARD_EXTRA_KEYS = {"id", "title", "director_note", "time_slots", "variants", "season_affinity", "allow_culprit"}
WHEN_KEYS = {"need_met", "ids", "any_tags", "exclude_tags", "locations", "time_slots", "seasons", "outdoor_only"}
SEASONS = ["盛夏", "深秋", "寒冬", "早春"]  # 镜像 director_content.gd SEASONS
VARIANT_KEYS = {"when", "director_note", "title", "base_turns", "appointment"}
VARIANT_WHEN_KEYS = {"time_slots", "has_agenda", "has_memo", "indoor"}
CHAR_KEYS = {"enabled", "gender", "tags", "trait_stay_mult", "close_to", "agenda", "power_tier", "exempt_nodes"}
PLACEHOLDERS = {"char_name", "agenda", "last_memo", "pending_promise", "arrival_reason"}
OPTIONAL_PH = ["agenda", "last_memo", "pending_promise", "arrival_reason"]
DEFAULT_POOL = {"stranger_cap": 0.30, "idle_share": 0.15, "familiarity_half": 5.0, "familiarity_floor": 0.30}
DEFAULT_CARD = {"type": "visitor_arrival", "enabled": True, "base_weight": 24.0, "salience": 10, "cooldown_mins": 90,
                "base_turns": 5.0, "when": {}, "weight_modifiers": [], "appointment": False, "encounter": "purposeful"}
SENTENCE_END = set("。！？!?」』）)…")
PH_RE = re.compile(r"\{([^{}]*)\}")


def is_finite(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(float(v))


def is_ident(v):
    return isinstance(v, str) and 0 < len(v) <= 64 and bool(re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", v))


def check_strings(v, check_id=False):
    if not isinstance(v, list):
        return False
    for x in v:
        if not isinstance(x, str) or not x.strip() or (check_id and not is_ident(x)):
            return False
    return True


def check_slots(v):
    return check_strings(v) and len(v) > 0 and all(x in TIME_SLOTS for x in v)


def validate_characters(char_doc):
    """返回 (errors, warnings, 有效角色 dict)。单个角色坏只剔除该角色。"""
    errors, warnings, good = [], [], {}
    if not isinstance(char_doc, dict) or not isinstance(char_doc.get("characters"), dict):
        return ["角色文件缺少顶层 characters 对象"], [], {}
    if set(char_doc.keys()) - {"schema_version", "trait_multipliers", "characters"}:
        warnings.append(f"角色文件顶层含未知键 {sorted(set(char_doc.keys()) - {'schema_version', 'trait_multipliers', 'characters'})}")
    traits = char_doc.get("trait_multipliers", {})
    if not isinstance(traits, dict):
        errors.append("trait_multipliers 必须是对象")
    else:
        for t, m in traits.items():
            if not isinstance(t, str) or not t or not is_finite(m) or m <= 0 or m > 1000:
                errors.append(f"trait_multipliers.{t} 非法: {m}")
    roster = set(char_doc["characters"].keys())
    for cid, ex in char_doc["characters"].items():
        bad = []
        if not is_ident(cid):
            bad.append("非法角色 ID")
        if not isinstance(ex, dict):
            errors.append(f"[角色 {cid}] 配置必须是对象（已剔除）")
            continue
        extra = set(ex.keys()) - CHAR_KEYS
        if extra:
            bad.append(f"白名单外字段 {sorted(extra)}")
        if not isinstance(ex.get("enabled", True), bool):
            bad.append("enabled 必须是布尔")
        if ex.get("gender", "female") not in ("female", "male"):
            bad.append(f"gender 只能是 female/male，当前 {ex.get('gender')!r}")
        if not check_strings(ex.get("tags", [])):
            bad.append("tags 必须是非空字符串数组")
        mult = ex.get("trait_stay_mult", 1.0)
        if not is_finite(mult) or mult <= 0 or mult > 1000:
            bad.append(f"trait_stay_mult 非法 {mult}")
        ct = ex.get("close_to", [])
        if not check_strings(ct, check_id=True):
            bad.append("close_to 必须是角色 ID 数组")
        else:
            if cid in ct:
                bad.append("close_to 不能包含自己")
            missing = [x for x in ct if x not in roster]
            if missing:
                warnings.append(f"[角色 {cid}] close_to 引用了本角色表未收录的 ID（运行时按未在册处理）: {missing}")
        if "exempt_nodes" in ex and not check_strings(ex["exempt_nodes"], check_id=True):
            bad.append("exempt_nodes 必须是节点 ID 数组")
        if "power_tier" in ex:
            pt = ex["power_tier"]
            ok_tier = (isinstance(pt, int) and not isinstance(pt, bool) and 0 <= pt <= 5) or (
                is_finite(pt) and float(pt) == math.floor(float(pt)) and 0 <= float(pt) <= 5) or (
                isinstance(pt, str) and re.match(r"^T\s*\d{1,2}", pt) is not None and 0 <= int(re.match(r"^T\s*(\d{1,2})", pt).group(1)) <= 5)
            if not ok_tier:
                bad.append(f"power_tier 非法 {pt!r}（只收 0..5 或 T0..T5）")
        ag = ex.get("agenda", [])
        if not check_strings(ag):
            bad.append("agenda 必须是非空字符串数组")
        else:
            longs = [a for a in ag if len(a.strip()) > SIM_ENV["placeholder_max"]]
            if longs:
                bad.append(f"agenda 单条超过 {SIM_ENV['placeholder_max']} 字: {longs}")
            for a in ag:
                if PH_RE.search(a) or re.search(r"[。！？!?]$", a.strip()):
                    warnings.append(f"[角色 {cid}] agenda「{a}」不应含占位符或句末标点（包装句由 notes.gd 统一加）")
        if bad:
            errors.append(f"[角色 {cid}] " + "；".join(bad) + "（已剔除该角色）")
        else:
            good[cid] = ex
    return errors, warnings, good


def _render(note, name, fill):
    """fill: dict placeholder->text；缺省/空 → 整句省略。"""
    out = note.replace("{char_name}", name)
    for ph in OPTIONAL_PH:
        val = fill.get(ph, "")
        out = out.replace("{" + ph + "}", SIM_ENV["placeholder_wrappers"][ph].replace("{x}", val) if val else "")
    return out


def check_note(note, card_type, label, errors, warnings, appointment):
    """单条 director_note：未知占位符 / 硬嵌占位符 / 空值残句 / 650 预算 / 反白噪音。返回最坏长度。"""
    names = PH_RE.findall(note)
    unknown = sorted(set(n for n in names if n not in PLACEHOLDERS))
    if unknown:
        errors.append(f"{label}: 未知占位符 {unknown}")
    if note.count("{") != note.count("}"):
        errors.append(f"{label}: 花括号不配对")
    # 独立性：可选占位符必须落在句子边界（前一个非占位符字符是句末标点或句首），后面要么结束、要么另一个占位符或新句
    for m in re.finditer(r"\{(agenda|last_memo|pending_promise|arrival_reason)\}", note):
        before = PH_RE.sub("", note[:m.start()]).rstrip()
        if before and before[-1] not in SENTENCE_END:
            errors.append(f"{label}: 占位符 {{{m.group(1)}}} 硬嵌在句中（前文「…{before[-6:]}」未断句），空值时会产生残句")
        after = note[m.end():]
        after_clean = re.sub(r"^(\{(?:agenda|last_memo|pending_promise|arrival_reason)\})+", "", after)
        if after_clean and after_clean[0] in "，、：；,.;:的了着":
            errors.append(f"{label}: 占位符 {{{m.group(1)}}} 后紧跟「{after_clean[0]}」，空值时会产生残句")
    # 全部可选占位符为空时的渲染残句扫描
    empty = _render(note, "某人", {})
    residues = [
        (r"\{[^{}]*\}", "残留未替换占位符"), (r"[，、：；,:;（(]\s*$", "句尾悬空标点"),
        (r"[，、：；][。！？]", "标点粘连"), (r"（\s*）|\(\s*\)|「\s*」", "空括号/空引号"),
        (r"。{2,}|，{2,}", "重复标点"), (r"^[，。、：；]", "句首悬空标点"),
    ]
    for pat, why in residues:
        if re.search(pat, empty):
            errors.append(f"{label}: 空占位符渲染后出现{why}：「{empty}」")
    if card_type == "visitor_arrival" and "{char_name}" not in note:
        warnings.append(f"{label}: 访客卡未使用 {{char_name}}，AI 可能不知道谁上门")
    if card_type == "offstage" and "{char_name}" in note:
        errors.append(f"{label}: 场外动静卡无署名角色，不能使用 {{char_name}}")
    # 650 预算（最坏情况）
    full = {ph: "满" * SIM_ENV["placeholder_max"] for ph in OPTIONAL_PH}
    body = _render(note, SIM_ENV["worst_name"], full)
    if card_type == "visitor_arrival":
        head = (SIM_ENV["notes_header"].replace("{name}", SIM_ENV["worst_name"]).replace("{cid}", "char_th16_eternity")
                + SIM_ENV["notes_relation_longest"] + SIM_ENV["notes_indoor"])
    else:
        head = "【幻想乡动势·仅本回合】"
    total = len(head + (SIM_ENV["notes_appointment"] if appointment else "") + body)
    if total > SIM_ENV["notes_char_budget"]:
        errors.append(f"{label}: 最坏拼接长度 {total} 字符 > notes.gd {SIM_ENV['notes_char_budget']} 上限，会被截断")
    elif total > SIM_ENV["notes_char_budget"] - SIM_ENV["notes_warn_margin"]:
        warnings.append(f"{label}: 最坏拼接长度 {total} 字符，距 {SIM_ENV['notes_char_budget']} 上限不足 {SIM_ENV['notes_warn_margin']}")
    # 反白噪音
    plain = PH_RE.sub("", note)
    if card_type == "visitor_arrival":
        obj = re.search(r"具体|一件|一份|一壶|一小|一本|一只|一把|一叠|一碟|一瓶|一桩|速记本|相机|笔记本|旧物|传单|"
                        r"拿着|提着|带着|端着|拎着|背着|抱着|掏出|递|亮出|晃着", plain)
        aim = re.search(r"想|请|求证|打听|约|借|分享|推销|招揽|讨|还|念叨|拌嘴|找来|采访|试|聊|问|抛出|扯|炫耀|分尝|躲懒", plain)
        if not obj:
            warnings.append(f"{label}: [反白噪音] 缺具体物件（如「带着一件…」「一壶…」），AI 易写成空泛寒暄")
        if not aim:
            warnings.append(f"{label}: [反白噪音] 缺明确来意/目的（想/请/约/借/打听…）")
        if len(plain) < 30:
            warnings.append(f"{label}: [反白噪音] 去掉占位符后仅 {len(plain)} 字，信息量过低")
    else:
        if not re.search(r"声|响|铃|气|味|光|吆喝|动静|烟|风", plain):
            warnings.append(f"{label}: [反白噪音] 场外动静缺具体感官细节（声/光/气味…）")
    return total


def _valid_when(w, keys, tag, errors):
    ok = True
    if not isinstance(w, dict):
        errors.append(f"{tag}: when 必须是对象")
        return False
    bad = set(w.keys()) - keys
    if bad:
        errors.append(f"{tag}: when 含白名单外字段 {sorted(bad)}")
        ok = False
    for k in ("need_met", "has_agenda", "has_memo", "indoor", "outdoor_only"):
        if k in w and not isinstance(w[k], bool):
            errors.append(f"{tag}: when.{k} 必须是布尔")
            ok = False
    for k in ("ids", "any_tags", "exclude_tags", "locations"):
        if k in w and not check_strings(w[k], check_id=(k == "ids")):
            errors.append(f"{tag}: when.{k} 格式非法")
            ok = False
    if "time_slots" in w and not check_slots(w["time_slots"]):
        errors.append(f"{tag}: when.time_slots 只能取 {TIME_SLOTS}")
        ok = False
    return ok


def validate_and_resolve_events(ev_doc, roster):
    """逐卡隔离：返回 (fatal_errors, card_errors, warnings, pool, cards, bad_ids)。
    fatal 只针对整份文件结构 / defaults；单卡问题只进 card_errors 并剔除该卡。"""
    fatal, card_err, warns, bad_ids = [], [], [], []
    if not isinstance(ev_doc, dict) or not isinstance(ev_doc.get("cards"), list):
        return ["事件文件缺少顶层 cards 数组"], [], [], None, [], []
    supplied = ev_doc.get("defaults", {})
    if not isinstance(supplied, dict):
        return ["defaults 必须是对象"], [], [], None, [], []
    bad_def = set(supplied.keys()) - (POOL_KEYS | OPTIONAL_POOL_KEYS | CARD_KEYS)
    if bad_def:
        fatal.append(f"defaults 含白名单外字段: {sorted(bad_def)}")
    if "w_floor" in supplied:
        warns.append("defaults.w_floor：引擎支持覆写，但 director_content.gd 的 POOL 白名单需同步收录，否则游戏拒收")
    pool = dict(DEFAULT_POOL)
    base_card = copy.deepcopy(DEFAULT_CARD)
    for k, v in supplied.items():
        if k in POOL_KEYS or k in OPTIONAL_POOL_KEYS:
            if not is_finite(v):
                fatal.append(f"defaults.{k} 必须是有限数字")
            else:
                pool[k] = float(v)
        elif k in CARD_KEYS:
            base_card[k] = v
    if pool["familiarity_half"] <= 0 or not (0.0 <= pool["familiarity_floor"] <= 1.0):
        fatal.append("familiarity_half 必须 > 0 且 familiarity_floor ∈ [0, 1]")
    if not (0.0 <= pool["idle_share"] <= 1.0) or pool["stranger_cap"] < 0:
        fatal.append("idle_share 必须 ∈ [0, 1] 且 stranger_cap ≥ 0")
    if "w_floor" in pool and not (24.0 <= pool["w_floor"] <= 60.0):
        warns.append(f"defaults.w_floor={pool['w_floor']:g} 超出拟合授权区间 24~60")
    if isinstance(base_card.get("when"), dict):
        _valid_when(base_card["when"], WHEN_KEYS, "defaults", fatal)
    if fatal:
        return fatal, [], warns, None, [], []

    cards, seen = [], set()
    for idx, raw in enumerate(ev_doc["cards"]):
        rid = raw.get("id") if isinstance(raw, dict) else None
        tag = f"cards[{idx}]({rid if isinstance(rid, str) else '?'})"
        errs = []
        if not isinstance(raw, dict):
            card_err.append(f"{tag}: 必须是对象（已跳过）")
            bad_ids.append(tag)
            continue
        extra = set(raw.keys()) - (CARD_KEYS | CARD_EXTRA_KEYS)
        if extra:
            errs.append(f"含白名单外字段 {sorted(extra)}")
        c = copy.deepcopy(base_card)
        c.update(copy.deepcopy(raw))
        w = copy.deepcopy(base_card.get("when", {}))
        if isinstance(raw.get("when"), dict):
            w.update(raw["when"])
        elif "when" in raw:
            errs.append("when 必须是对象")
        c["when"] = w
        if c.get("encounter", "purposeful") not in ("casual", "purposeful", "special"):
            errs.append(f"encounter 只能是 casual/purposeful/special，当前 {c.get('encounter')!r}")
        cid = c.get("id")
        if not is_ident(cid):
            errs.append(f"id 非法（须为 <=64 ASCII 标识符）: {cid!r}")
        elif cid in seen:
            errs.append(f"重复的事件卡 id: {cid}")
        if c.get("type") not in ("visitor_arrival", "offstage"):
            errs.append("type 必须是 visitor_arrival 或 offstage")
        if not isinstance(c.get("enabled"), bool) or not isinstance(c.get("appointment"), bool):
            errs.append("enabled / appointment 必须是布尔")
        note = c.get("director_note")
        if not isinstance(note, str) or not note.strip():
            errs.append("director_note 不能为空")
        if not isinstance(c.get("title", ""), str):
            errs.append("title 必须是字符串")
        for nk in ("base_weight", "salience", "cooldown_mins", "base_turns"):
            if not is_finite(c.get(nk)) or abs(float(c.get(nk))) > 1_000_000:
                errs.append(f"{nk} 必须是合法数值")
        if is_finite(c.get("cooldown_mins")) and (c["cooldown_mins"] < 0 or c["cooldown_mins"] != math.floor(c["cooldown_mins"])):
            errs.append("cooldown_mins 必须是非负整数")
        if is_finite(c.get("base_turns")) and c["base_turns"] < 0:
            errs.append("base_turns 不能为负")
        if is_finite(c.get("base_weight")) and c["base_weight"] < 0:
            errs.append("base_weight 不能为负")
        _valid_when(w, WHEN_KEYS, "when", errs)
        if "time_slots" in c and not check_slots(c["time_slots"]):
            errs.append(f"time_slots 只能取 {TIME_SLOTS}")
        for sk, sv in (("when.seasons", w.get("seasons")), ("season_affinity", c.get("season_affinity"))):
            if sv is not None and not (isinstance(sv, list) and sv and all(x in SEASONS for x in sv)):
                errs.append(f"{sk} 只能取 {SEASONS} 的非空子集")
        if not isinstance(c.get("allow_culprit", False), bool):
            errs.append("allow_culprit 必须是布尔")
        mods = c.get("weight_modifiers")
        if not isinstance(mods, list):
            errs.append("weight_modifiers 必须是数组")
        else:
            for m in mods:
                if not isinstance(m, dict) or set(m.keys()) - {"op", "val", "if_tag"}:
                    errs.append(f"weight_modifiers 含非法项 {m}")
                elif m.get("op") not in ("add", "factor") or not is_finite(m.get("val")) or not isinstance(m.get("if_tag", ""), str):
                    errs.append(f"weight_modifiers 数值或 op 非法 {m}")
        variants = c.get("variants", [])
        if not isinstance(variants, list):
            errs.append("variants 必须是数组")
            variants = []
        for vi, v in enumerate(variants):
            vt = f"variants[{vi}]"
            if not isinstance(v, dict):
                errs.append(f"{vt} 必须是对象")
                continue
            if set(v.keys()) - VARIANT_KEYS:
                errs.append(f"{vt} 含白名单外字段 {sorted(set(v.keys()) - VARIANT_KEYS)}")
            if not isinstance(v.get("when"), dict) or not v["when"]:
                errs.append(f"{vt} 缺少非空 when 条件")
            else:
                _valid_when(v["when"], VARIANT_WHEN_KEYS, vt, errs)
            if "director_note" in v and (not isinstance(v["director_note"], str) or not v["director_note"].strip()):
                errs.append(f"{vt}.director_note 不能为空")
            if "base_turns" in v and (not is_finite(v["base_turns"]) or v["base_turns"] < 0):
                errs.append(f"{vt}.base_turns 非法")
            if "appointment" in v and not isinstance(v["appointment"], bool):
                errs.append(f"{vt}.appointment 必须是布尔")
        if errs:
            card_err.append(f"{tag}: " + "；".join(errs) + "（已跳过该卡，其余卡照常加载）")
            bad_ids.append(cid if isinstance(cid, str) else tag)
            continue
        seen.add(cid)
        # 内容体检（只预警/报错，不影响加载判定的错误也会单列）
        label = f"{cid}"
        content_errs = []
        check_note(note, c["type"], label, content_errs, warns, c["appointment"])
        for vi, v in enumerate(variants):
            if "director_note" in v:
                check_note(v["director_note"], c["type"], f"{cid}.variants[{vi}]", content_errs,
                           warns, v.get("appointment", c["appointment"]))
        if content_errs:
            card_err.extend(content_errs)
            bad_ids.append(cid)
            continue
        if c["type"] == "visitor_arrival" and "禁足" not in w.get("exclude_tags", []):
            warns.append(f"{cid}: 访客卡 exclude_tags 缺少「禁足」")
        for target in w.get("ids", []):
            if target not in roster:
                warns.append(f"{cid}: when.ids 引用本角色表未收录的 ID {target}（该卡在本包中为死卡）")
        if c["type"] == "offstage" and (w.get("ids") or w.get("any_tags") or w.get("need_met")):
            warns.append(f"{cid}: 场外动静卡不绑定角色，ids/any_tags/need_met 条件无意义")
        slots = set(c.get("time_slots", TIME_SLOTS)) & set(w.get("time_slots", TIME_SLOTS))
        if not slots:
            warns.append(f"{cid}: 卡级 time_slots 与 when.time_slots 交集为空，永远不可触发")
        cards.append(c)
    sal = [(c["id"], float(c["salience"])) for c in cards if c["enabled"]]
    if sal:
        top = max(s for _, s in sal)
        for cid, s in sal:
            if s < top - ENGINE["DELTA"]:
                warns.append(f"{cid}: salience={s:g} 比最高值 {top:g} 低超过 {ENGINE['DELTA']:g}，高分卡可用时会被清出池")
    return [], card_err, warns, pool, cards, bad_ids


# ==============================================================================
# 第二部分：逐行复刻 director_engine.gd v1.1（慢速权威路径）
# ==============================================================================
def familiarity(count, half=5.0):
    return float(count) / (count + half) if count > 0 and half > 0.0 else 0.0


def tone(known, affection, memos, deep):
    if not known:
        return "生面孔"
    return "一面之缘" if affection == 0.0 and memos == 0 and deep == 0 else "熟人"


def stay_budget(base_value, trait_mult, relation):
    mult = 1.3 if relation == "熟人" else 0.7 if relation == "生面孔" else 1.0
    return max(2.0, min(8.0, base_value * trait_mult * mult))


def leave_probability(turns, budget):
    if turns <= 2:
        return 0.0
    return 1.0 if budget <= 2.0 else max(0.0, min(1.0, (turns - 2.0) / (budget - 2.0)))


def modified_weight(base_v, mods, tags, exempt_penalty_tags=()):
    w = base_v
    for m in mods:
        tag = m.get("if_tag")
        if tag and tag not in tags:
            continue
        if tag and tag in exempt_penalty_tags:
            if (m["op"] == "add" and m["val"] < 0) or (m["op"] != "add" and m["val"] < 1.0):
                continue
        if m["op"] == "add":
            w += m["val"]
        elif m["val"] == 0:
            return 0.0
        else:
            w *= m["val"]
    return max(0.0, min(1000.0, w))


def recovery(now, until):
    if until < 0:
        return 1.0
    return 0.0 if now < until else 1.0 - 0.75 * math.exp(-(now - until) / 180.0)


def lerp(a, b, t):
    return a + (b - a) * t


def pace_block(idle_turns, today, frequency):
    pace = ENGINE["PACE"].get(frequency, ENGINE["PACE"]["medium"])
    if idle_turns < pace[0]:
        return "cooldown"
    return "daily_limit" if today >= pace[1] else ""


def idle_next(idle_turns, kind):
    if kind == "idle":
        return idle_turns + 1
    if kind == "triggered":
        return 0
    if kind == "new_day":
        return ENGINE["NEW_DAY_IDLE"]
    return idle_turns


def gender_of(v):
    g = v.strip().lower() if isinstance(v, str) else ""
    return g if g in ("female", "male") else ENGINE["DEFAULT_GENDER"]


def scene_of(s):
    st = s.get("scene_type")
    return st if isinstance(st, str) and st in ENGINE["SCENES"] else "public"


def early_bonus(people, scene):
    """镜像 director_engine.gd::early_bonus：只在 public 生效，熟人只数 known 且 enabled 的角色。"""
    if scene != "public":
        return 0.0
    n = sum(1 for p in people.values() if isinstance(p, dict) and p.get("known", False) is True and p.get("enabled", True) is True)
    return ENGINE["EARLY_STRANGER_BONUS"] * max(0.0, min(1.0, 1.0 - n / ENGINE["EARLY_KNOWN_THRESHOLD"]))


def _num(v, fb):
    return float(v) if is_finite(v) else fb


def tag_factor(tags, remote):
    table = remote.get("tag_factors") or {}
    f, hit = 1.0, False
    for t in tags:
        if t in table and is_finite(table[t]):
            f *= float(table[t])
            hit = True
    if not hit:
        return 1.0
    return max(_num(remote.get("f_tags_min"), 0.0), min(_num(remote.get("f_tags_max"), math.inf), f))


def remote_info(cid, p, remote):
    """镜像 director_engine.gd::remote_info。"""
    none = {"remote": False, "mult": 1.0, "cluster": ""}
    if not cid or not remote:
        return none
    cluster = (remote.get("regions") or {}).get(p.get("bind_node", ""), "")
    if not cluster or p.get("known", False) is True or cluster in (remote.get("visited_clusters") or {}):
        return none
    lore = max(0.0, min(1.0, _num((remote.get("lore_mobility_floor") or {}).get(cid), 0.0)))
    if lore >= 1.0:
        return none
    crisis = max(_num(remote.get("crisis"), 1.0), 0.0)
    if remote.get("incident_active", False) is True and cluster in (remote.get("related_clusters") or []):
        crisis *= max(_num(remote.get("related_mult"), 1.0), 0.0)
    lo = max(0.0, min(1.0, _num(remote.get("m_floor"), 0.0)))
    m = max(lo, min(1.0, _num(remote.get("b_base"), 1.0) * tag_factor(p.get("tags", []), remote) * crisis))
    return {"remote": True, "mult": max(lore, m), "cluster": cluster}


def remote_cap(remote):
    key = "cap_incident" if remote.get("incident_active", False) is True else "cap_normal"
    return max(0.0, min(0.95, _num(remote.get(key), 1.0)))


def remote_snapshot(visited_clusters=None, ctx=None):
    """镜像 GensokyoDirector._remote_snapshot：配置默认值 + 异变上下文 + 已踏足区域。"""
    snap = json.loads(json.dumps(STORE_DEFAULTS["remote"]))
    snap.update(ctx or {"crisis": 1.0, "incident_active": False, "related_clusters": []})
    snap["visited_clusters"] = dict(visited_clusters or {})
    return snap


def gate_mult(frequency):
    v = ENGINE["GATE_MULT"].get(frequency, 1.0) if isinstance(frequency, str) else 1.0
    return max(float(v), 0.0) if isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) else 1.0


def roll_chance(idle_share, quiet, gate=1.0):
    return max(0.0, min(1.0, (1.0 - max(0.0, min(1.0, idle_share))) * max(0.0, min(1.0, quiet)) * max(gate, 0.0)))


def floor_weight(options):
    v = options.get("w_floor", ENGINE["W_FLOOR"])
    return max(0.0, min(1000.0, float(v))) if is_finite(v) else ENGINE["W_FLOOR"]


def bath_genders(s):
    out = []
    if s.get("bath_same_gender", False) is not True:
        return out
    for g in s.get("present_npc_genders") or []:
        n = gender_of(g)
        if n not in out:
            out.append(n)
    return out


def power_tier_of(v):
    if isinstance(v, bool):
        return -1
    if isinstance(v, int):
        return v if 0 <= v <= 5 else -1
    if isinstance(v, float):
        return int(v) if math.isfinite(v) and v == math.floor(v) and 0 <= v <= 5 else -1
    if isinstance(v, str):
        m = re.match(r"^T\s*(\d{1,2})", v)
        return max(0, min(5, int(m.group(1)))) if m else -1
    return -1


def node_profile(s, node_id):
    rows = s.get("nodes") if isinstance(s.get("nodes"), dict) else STORE_DEFAULTS["nodes"]
    raw = rows.get(node_id) if isinstance(rows.get(node_id), dict) else {}
    out = {"access": "open", "max_tier": 5}
    if raw.get("access") in ("open", "secluded"):
        out["access"] = raw["access"]
    if is_finite(raw.get("max_tier")):
        out["max_tier"] = max(0, min(5, int(raw["max_tier"])))
    for key in ("cluster", "home_group"):
        if isinstance(raw.get(key), str):
            out[key] = raw[key]
    if isinstance(raw.get("residents"), list):
        out["residents"] = list(raw["residents"])
    if raw.get("visitor_mode") in ("prob", "whitelist"):
        out["visitor_mode"] = raw["visitor_mode"]
    if isinstance(raw.get("allowed_visitors"), list):
        out["allowed_visitors"] = list(raw["allowed_visitors"])
    if is_finite(raw.get("local_mult")):
        out["local_mult"] = max(1.0, min(5.0, float(raw["local_mult"])))
    if is_finite(raw.get("invited_cap")):
        out["invited_cap"] = max(0.0, min(0.95, float(raw["invited_cap"])))
    if is_finite(raw.get("traveler_cap")):
        out["traveler_cap"] = max(0.0, min(0.95, float(raw["traveler_cap"])))
    return out


def char_tier_of(p, s):
    tier = power_tier_of(p.get("power_tier"))
    if tier >= 0:
        return tier
    imm = s.get("immersion") if isinstance(s.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
    pending = imm.get("pending_power_tier", 5)
    return max(0, min(5, int(pending))) if is_finite(pending) else 5


def night_blocked(s, p, tier):
    imm = s.get("immersion") if isinstance(s.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
    if imm.get("enabled", True) is not True:
        return False
    slot = s.get("time_slot")
    night = slot == "night" or slot not in TIME_SLOTS
    if not night:
        return False
    curfew = imm.get("curfew_min_tier", 5)
    curfew = int(curfew) if is_finite(curfew) else 5
    tag = imm.get("nocturnal_tag") or "夜行"
    return tier >= curfew and tag not in (p.get("tags") or [])


def _mutual_close(a, b, people):
    if not a or not b or a == b:
        return False
    ap = people.get(a) if isinstance(people.get(a), dict) else {}
    bp = people.get(b) if isinstance(people.get(b), dict) else {}
    return a in (bp.get("close_to") or []) and b in (ap.get("close_to") or [])


def _local_residents(s, people):
    out = set()
    node = node_profile(s, s.get("location") or "")
    for cid in node.get("residents") or []:
        if is_ident(cid):
            out.add(cid)
    for cid, p in people.items():
        if not isinstance(cid, str) or not isinstance(p, dict):
            continue
        if p.get("bind_node") != s.get("location"):
            continue
        if cid == s.get("played") or cid in (s.get("companions") or []) or cid in (s.get("portraits") or {}):
            continue
        out.add(cid)
    return out


def presence_of(cid, p, s):
    if not cid:
        return "offstage"
    if p.get("enabled", True) is not True:
        return "unavailable"
    if cid == s.get("played") or cid in (s.get("companions") or []) or cid in (s.get("portraits") or {}) or cid in (s.get("departed") or []):
        return "unavailable"
    if "can_arrive" in s and s.get("can_arrive") is not True:
        return "unavailable"
    if cid in (s.get("reserved") or {}):
        return "unavailable"
    if s.get("total", 0) < int((s.get("char_until") or {}).get(cid, -1)):
        return "unavailable"
    if s.get("bath_same_gender", False) is True:
        allowed = bath_genders(s)
        if allowed and gender_of(p.get("gender")) not in allowed:
            return "unavailable"
    if cid in (s.get("ineligible") or {}):
        return "unavailable"
    imm = s.get("immersion") if isinstance(s.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
    enabled = imm.get("enabled", True) is True
    elsewhere = cid in (s.get("roaming_elsewhere") or {})
    if enabled and cid in (s.get("resting_elsewhere") or {}):
        elsewhere = True
    if elsewhere:
        return "scheduled_elsewhere"
    if not enabled:
        # 总开关关闭：只保留 Stage 1 物理铁律；local/invited/traveler 分级与夜间门禁不生效。
        return "local"
    tier = char_tier_of(p, s)
    night = night_blocked(s, p, tier)
    node = s.get("_node_cache") if isinstance(s.get("_node_cache"), dict) else node_profile(s, s.get("location") or "")
    local = False
    if p.get("bind_node") == s.get("location"):
        local = True
    elif cid in (node.get("residents") or []):
        local = True
    elif node.get("access") == "open" and node.get("home_group"):
        home = node_profile(s, p.get("bind_node") or "")
        if home.get("home_group") == node.get("home_group"):
            local = True
    if cid in (s.get("roaming_here") or {}) or cid == s.get("room_owner_id"):
        local = True
    if local:
        return "local"
    people = s.get("people") or {}
    owner = s.get("room_owner_id") or ""
    invited = p.get("is_lover", False) is True
    if not invited:
        if owner:
            invited = _mutual_close(cid, owner, people)
        else:
            anchors = s.get("_local_residents_cache")
            if not isinstance(anchors, dict):
                anchors = _local_residents(s, people)
            invited = any(_mutual_close(cid, str(anchor), people) for anchor in anchors)
    if invited:
        return "inaccessible" if night and p.get("is_lover", False) is not True else "invited"
    lore = (s.get("remote") or {}).get("lore_mobility_floor", {}).get(cid, 0)
    if (tier > int(node.get("max_tier", 5)) and not (is_finite(lore) and float(lore) >= 1.0)) or night:
        return "inaccessible"
    if node.get("visitor_mode") == "whitelist" and cid not in (node.get("allowed_visitors") or []):
        return "inaccessible"
    return "traveler"


def owner_circle(s, scene):
    out = set()
    if scene != "other_private":
        return out
    owner = s.get("room_owner_id") or ""
    if not isinstance(owner, str) or not owner:
        return out
    people = s.get("people", {})
    op = people.get(owner, {}) if isinstance(people.get(owner), dict) else {}
    owner_close = op.get("close_to") or []
    for cid, p in people.items():
        if not isinstance(cid, str) or not cid or cid == owner or not isinstance(p, dict):
            continue
        if owner in (p.get("close_to") or []) and cid in owner_close:
            out.add(cid)
    return out


def relation_of(cid, p, owner, circle):
    if not cid:
        return "offstage"
    if owner and cid == owner:
        return "owner"
    if p.get("is_lover", False) is True:
        return "lover"
    if cid in circle:
        return "circle"
    return "known" if p.get("known", False) is True else "stranger"


def _active_roam(rec, day, mins):
    if not isinstance(rec, dict) or not isinstance(rec.get("node"), str) or not rec.get("node"):
        return False
    if rec.get("concluded", False) is True or rec.get("stood_up_settled", False) is True:
        return False
    target = rec.get("target_day")
    if day is not None and is_finite(target) and int(target) != int(day):
        return False
    st, en = rec.get("start"), rec.get("end")
    if not (is_finite(st) and is_finite(en) and 0 <= st < en <= 1440):
        return False
    return int(st) <= mins < int(en)


def _roam_pairs(plan):
    pairs = []
    if isinstance(plan, dict):
        for k, raw in plan.items():
            for r in (raw if isinstance(raw, list) else [raw]):
                pairs.append((k if isinstance(k, str) else "", r))
    elif isinstance(plan, list):
        for r in plan:
            rd = r if isinstance(r, dict) else {}
            pid = rd.get("cid", rd.get("char_id", rd.get("id")))
            pairs.append((pid if isinstance(pid, str) else "", r))
    return pairs


def roaming_maps(plan, node, mins, day=None, spot="", rest_spot_keywords=None, rest_reason_keywords=None):
    out = {"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}}
    if not node:
        return out
    rest_spot_keywords = rest_spot_keywords or STORE_DEFAULTS["immersion"]["rest_spot_keywords"]
    rest_reason_keywords = rest_reason_keywords or STORE_DEFAULTS["immersion"]["rest_reason_keywords"]
    for pid, rec in _roam_pairs(plan or []):
        if not pid or not _active_roam(rec, day, mins):
            continue
        if rec.get("node") != node:
            out["roaming_elsewhere"][pid] = True
            continue
        sub = str(rec.get("sub_spot", "")).strip()
        reason = str(rec.get("reason", "")).strip()
        here_spot = str(spot or "").strip()
        rest_spot = any(w and w in sub for w in rest_spot_keywords) and sub != here_spot
        rest_reason = any(w and w in reason for w in rest_reason_keywords) and (not sub or sub != here_spot)
        if rest_spot or rest_reason:
            out["resting_elsewhere"][pid] = True
        else:
            out["roaming_here"][pid] = True
    return out


def roaming_here(plan, node, mins, day=None, spot="", rest_spot_keywords=None, rest_reason_keywords=None):
    """兼容旧调用：只返回本节点且非客房歇息的活跃记录。"""
    return roaming_maps(plan, node, mins, day, spot, rest_spot_keywords, rest_reason_keywords)["roaming_here"]


def card_slots_ok(card, slot):
    for slots in (card.get("time_slots") or [], card["when"].get("time_slots") or []):
        if slots and slot not in slots:
            return False
    return True


def is_character_eligible(cid, card, s):
    """镜像 director_engine.gd::is_character_eligible。"""
    why = (s.get("ineligible") or {}).get(cid, "")
    if why:
        return str(why)
    inc = (s.get("world") or {}).get("incident") or {}
    if inc.get("active", False) is True and cid == inc.get("culprit_id", "") and card.get("allow_culprit", False) is not True:
        return "culprit"
    return ""


def incident_heat(age, w):
    boost = _num(w.get("incident_boost"), 1.0)
    window = _num(w.get("incident_window_days"), 0.0)
    fade = _num(w.get("incident_fade_days"), 0.0)
    if age <= window:
        return boost
    if fade <= 0.0 or age >= window + fade:
        return 1.0
    return boost + (1.0 - boost) * (age - window) / fade


def world_mult(card, cid, w):
    """镜像 director_engine.gd::world_mult。"""
    if not w:
        return 1.0
    m = 1.0
    aff = card.get("season_affinity") or []
    season = w.get("season", "") or ""
    if aff and season:
        m *= _num(w.get("season_match"), 1.0) if season in aff else _num(w.get("season_off"), 1.0)
    inc = w.get("incident") or {}
    if inc.get("active", False) is True and any(t in (w.get("incident_card_tags") or []) for t in (card["when"].get("any_tags") or [])):
        m *= incident_heat(_num(inc.get("age_days"), 0.0), w)
    if cid and cid in (w.get("rumor_holders") or {}):
        m *= _num(w.get("rumor_holder_mult"), 1.0)
    return max(_num(w.get("m_min"), 0.0), min(_num(w.get("m_max"), math.inf), m))


def taste_suppress(card, affection, w):
    taste = w.get("taste") or {}
    if card.get("id", "") not in (taste.get("card_ids") or []):
        return 1.0
    inc = w.get("incident") or {}
    stage = int(_num(inc.get("stage"), 0.0)) if inc.get("active", False) is True else 0
    if affection < 0.0 or stage >= int(_num(taste.get("suppress_stage"), 99.0)):
        return max(0.0, min(1.0, _num(taste.get("suppress_mult"), 1.0)))
    return 1.0


NEUTRAL_INCIDENT = {"available": False, "active": False, "id": "", "stage": 0, "culprit_id": "", "faction_chars": [],
                    "raider_ids": [], "related_nodes": [], "start_day": 0, "age_days": 0}


def world_snapshot(season="盛夏", incident=None, rumor_holders=None):
    """镜像 GensokyoDirector._world_snapshot 的 world 部分：配置常数 + 季节 + 异变 + 流言持有者 + taste 配置。"""
    w = json.loads(json.dumps(STORE_DEFAULTS["world"]))
    w.update({"season": season, "incident": dict(incident or NEUTRAL_INCIDENT), "rumor_holders": dict(rumor_holders or {}),
              "taste": json.loads(json.dumps(STORE_DEFAULTS["taste"]))})
    return w


def _blocked(s, b, card, cid, p, genders):
    cond = card["when"]
    if not card["enabled"]:
        return "card_disabled"
    # 镜像 director_engine.gd M4：亲密回合放行只留已认证伴侣，场外动静与其他人剔除
    if s.get("intimacy_partner_only", False) is True and (not cid or p.get("is_lover", False) is not True):
        return "intimacy_partner_only"
    seasons = cond.get("seasons") or []
    if seasons and (s.get("world") or {}).get("season", "") not in seasons:
        return "season"
    if not card_slots_ok(card, s.get("time_slot", "")):
        return "time_slot"
    if s["total"] < int(b["card_until"].get(card["id"], -1)):
        return "card_cooldown"
    if "locations" in cond and s["location"] not in cond["locations"]:
        return "location"
    if cid:
        if p.get("enabled", True) is not True:
            return "char_disabled"
        if cid == s["played"] or cid in s["companions"] or cid in s["portraits"] or cid in s["departed"]:
            return "cast_excluded"
        if not s["can_arrive"] or cid in s["reserved"]:
            return "arrival_unavailable"
        if s["total"] < int(b["char_until"].get(cid, -1)):
            return "char_cooldown"
        if genders and gender_of(p.get("gender")) not in genders:
            return "bath_gender"
        why = is_character_eligible(cid, card, s)
        if why:
            return why
    if "ids" in cond and cid not in cond["ids"]:
        return "card_ids"
    if cond.get("need_met", False) and not p.get("known", False):
        return "need_met"
    tags = p.get("tags", [])
    if "any_tags" in cond and not any(t in tags for t in cond["any_tags"]):
        return "card_tags"
    for t in cond.get("exclude_tags", []):
        if t in tags:
            return "card_tags"
    return ""


def encounter_gate(card, cid, p, s, node):
    """v1.3 Stage 1/2 门控。返回 (skip_reason, presence, traveler_mult)。"""
    presence = presence_of(cid, p, s)
    if presence in ("unavailable", "scheduled_elsewhere"):
        return presence, presence, 1.0
    imm = s.get("immersion") if isinstance(s.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
    enabled = imm.get("enabled", True) is True
    encounter = card.get("encounter", "purposeful")
    if encounter not in ("casual", "purposeful", "special"):
        encounter = "purposeful"
    if enabled:
        if (card.get("when") or {}).get("outdoor_only", False) is True and s.get("indoor_state") != "outdoor":
            return "outdoor_only", presence, 1.0
        if encounter == "casual":
            if s.get("indoor_state") != "outdoor":
                return "casual_indoor", presence, 1.0
            if cid and presence != "local" and node.get("access") != "open":
                return "casual_secluded", presence, 1.0
            if presence == "inaccessible":
                return "inaccessible", presence, 1.0
        elif presence == "inaccessible" and encounter != "special":
            return "inaccessible", presence, 1.0
    mult = 1.0
    if enabled and encounter == "purposeful" and presence == "traveler" and node.get("access") == "secluded":
        lore = (s.get("remote") or {}).get("lore_mobility_floor", {}).get(cid, 0)
        if p.get("known", False) is not True and not (is_finite(lore) and float(lore) >= 1.0):
            return "secluded_unknown", presence, 1.0
        mv = imm.get("secluded_traveler_mult", 0.25)
        mult = max(0.0, min(1.0, float(mv))) if is_finite(mv) else 0.25
    return "", presence, mult


def build_pool(s, b, events):
    """权威慢速路径：与 director_engine.gd::build_pool 一一对应。"""
    s = dict(s, char_until=b.get("char_until", {}))
    s["_node_cache"] = node_profile(s, s.get("location") or "")
    s["_local_residents_cache"] = _local_residents(s, s["people"])
    people = s["people"]
    ids = sorted(people.keys())
    hooks = s.get("hook_scores", {})
    options = events["pool"]
    scene = scene_of(s)
    mults = ENGINE["SCENES"][scene]
    roam = s.get("roaming_here") or {}
    circle = owner_circle(s, scene)
    owner = (s.get("room_owner_id") or "") if scene == "other_private" else ""
    genders = bath_genders(s)
    remote = s.get("remote") or {}
    remote_until = int(b.get("remote_until", -1))
    world = s.get("world") or {}
    node = node_profile(s, s.get("location") or "")
    candidates, skipped = [], {}
    highest = -math.inf
    for card in events["cards"]:
        targets = [""] if card["type"] == "offstage" else ids
        for cid in targets:
            p = people.get(cid, {})
            why = _blocked(s, b, card, cid, p, genders)
            if why:
                skipped[why] = skipped.get(why, 0) + 1
                continue
            gate, presence, traveler_mult = encounter_gate(card, cid, p, s, node)
            if gate:
                skipped[gate] = skipped.get(gate, 0) + 1
                continue
            immersive = ((s.get("immersion") or {}).get("enabled", True) is True)
            far = {"remote": False, "mult": 1.0, "cluster": ""} if (immersive and presence == "local") else remote_info(cid, p, remote)
            if far["remote"] and s["total"] < remote_until:
                skipped["remote_cooldown"] = skipped.get("remote_cooldown", 0) + 1
                continue
            f = familiarity(p.get("memos", 0), options["familiarity_half"])
            a = p.get("affection", 0.0)
            met = p.get("known", False)
            group = "offstage" if not cid else ("known" if met else "stranger")
            k = b["recent_cast"].count(cid)
            rec = recovery(s["total"], int(b["char_until"].get(cid, -1)))
            decay = rec * ENGINE["STREAK_DECAY"] ** k
            w = float(card["base_weight"])
            if cid:
                w *= lerp(options["familiarity_floor"], 1.0, f) * (1.0 + 0.5 * max(-1.0, min(1.0, a / 100.0)))
            imm = s.get("immersion") if isinstance(s.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
            in_char_exempt = (s.get("location") or "") in (p.get("exempt_nodes") or [])
            exempt_tags = tuple(imm.get("local_exempt_penalty_tags") or ["宅居"]) if (immersive and (presence == "local" or in_char_exempt)) else ()
            w = modified_weight(w + hooks.get(cid, 0), card["weight_modifiers"], p.get("tags", []), exempt_tags) * decay
            roaming = bool(cid) and roam.get(cid, False) is True
            if roaming:
                w *= ENGINE["ROAM_MULT"]
            imm = s.get("immersion") if isinstance(s.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
            lm_v = node.get("local_mult", imm.get("secluded_local_mult", 2.3))
            local_mult = max(1.0, min(5.0, float(lm_v))) if (immersive and node.get("access") == "secluded" and presence == "local" and is_finite(lm_v)) else 1.0
            w *= far["mult"] * traveler_mult * local_mult
            wm = world_mult(card, cid, world)
            w *= wm * taste_suppress(card, a, world)
            if w <= 0.0:
                skipped["zero_weight"] = skipped.get("zero_weight", 0) + 1
                continue
            highest = max(highest, float(card["salience"]))
            rel = relation_of(cid, p, owner, circle)
            relation = tone(met, a, p.get("memos", 0), p.get("deep", 0))
            candidates.append({"card": card, "cid": cid, "group": group, "relation": rel, "roam": roaming,
                               "scene_mult": float(mults[rel]), "weight": w,
                               "presence": presence, "char_tier": char_tier_of(p, s),
                               "night_blocked": night_blocked(s, p, char_tier_of(p, s)),
                               "traveler_mult": traveler_mult,
                               "remote": far["remote"], "explore": far["mult"], "cluster": far["cluster"], "world_mult": wm,
                               "budget": stay_budget(card["base_turns"], p.get("trait_mult", 1.0), relation)})
    return _finish_pool(candidates, skipped, highest, options, scene, mults, early_bonus(people, scene), remote,
                        gate_mult(s.get("frequency", "")),
                        secluded_imm=(((s.get("immersion") or {}).get("enabled", True) is True) and node.get("access") == "secluded"),
                        imm=s.get("immersion"), node=node)


def _finish_pool(candidates, skipped, highest, options, scene, mults, bonus=0.0, remote=None, gate=1.0, secluded_imm=False, imm=None, node=None):
    known = strangers = 0.0
    rows = []
    for row in candidates:
        if float(row["card"]["salience"]) < highest - ENGINE["DELTA"]:
            skipped["salience"] = skipped.get("salience", 0) + 1
            continue
        rows.append(row)
        if row["group"] == "known":
            known += row["weight"]
        elif row["group"] == "stranger":
            if not (secluded_imm and row.get("presence") == "local"):
                strangers += row["weight"]
    floor_w = floor_weight(options)
    cap = max(options["stranger_cap"], 0.0) + bonus
    reference = max(known, floor_w)
    scale = min(1.0, cap * reference / strangers) if strangers > 0.0 else 1.0
    active = offstage = 0.0
    for row in rows:
        if row["group"] == "stranger" and not (secluded_imm and row.get("presence") == "local"):
            row["weight"] *= scale
        row["pre_scene"] = row["weight"]
        row["weight"] *= row["scene_mult"]
        active += row["weight"]
        if row["group"] == "offstage":
            offstage += row["weight"]
    remote_w = sum(r["weight"] for r in rows if r.get("remote"))
    remote_scale = 1.0
    if remote_w > 0.0:
        rcap = remote_cap(remote or {})
        remote_scale = min(1.0, rcap * (active - remote_w + floor_w) / ((1.0 - rcap) * remote_w))
        if remote_scale < 1.0:
            active -= remote_w * (1.0 - remote_scale)
            for r in rows:
                if r.get("remote"):
                    r["weight"] *= remote_scale
    if secluded_imm:
        imm_d = imm if isinstance(imm, dict) else STORE_DEFAULTS["immersion"]
        node_d = node if isinstance(node, dict) else {}
        ic_v = node_d.get("invited_cap", imm_d.get("secluded_invited_cap", 0.30))
        icap = max(0.0, min(0.95, float(ic_v))) if is_finite(ic_v) else 0.30
        local_w = sum(r["weight"] for r in rows if r.get("cid") and r.get("presence") == "local")
        inv_w = sum(r["weight"] for r in rows if r.get("cid") and r.get("presence") == "invited")
        if local_w > 0.0 and inv_w > 0.0 and icap < 1.0:
            max_inv_w = (icap / (1.0 - icap)) * local_w
            if inv_w > max_inv_w:
                iscale = max_inv_w / inv_w
                active -= inv_w * (1.0 - iscale)
                for r in rows:
                    if r.get("cid") and r.get("presence") == "invited":
                        r["weight"] *= iscale
        tc_v = node_d.get("traveler_cap", imm_d.get("secluded_traveler_cap", 0.20))
        tcap = max(0.0, min(0.95, float(tc_v))) if is_finite(tc_v) else 0.20
        trav_w = sum(r["weight"] for r in rows if r.get("cid") and r.get("presence") == "traveler")
        non_trav_w = sum(r["weight"] for r in rows if r.get("cid") and r.get("presence") != "traveler")
        if trav_w > 0.0:
            ref = max(non_trav_w, floor_w)
            max_trav_w = (tcap / (1.0 - tcap)) * ref if tcap < 1.0 else trav_w
            if trav_w > max_trav_w:
                tscale = max_trav_w / trav_w
                active -= trav_w * (1.0 - tscale)
                for r in rows:
                    if r.get("cid") and r.get("presence") == "traveler":
                        r["weight"] *= tscale
    p_roll = roll_chance(options["idle_share"], mults["quiet"], gate)
    return {"rows": rows, "known": known, "strangers": strangers, "scale": scale, "active": active,
            "offstage": offstage, "scene": scene, "quiet": mults["quiet"], "early_bonus": bonus, "gate_mult": gate, "p_roll": p_roll, "floor": floor_w,
            "remote_weight": remote_w * remote_scale, "remote_scale": remote_scale,
            "idle": floor_w, "idle_only": p_roll <= 0.0, "total": active + floor_w, "skipped": skipped}


def draw(pool, rng, force=False, requested=""):
    """镜像 director_engine.gd::draw。外门与池内用两次独立随机数（引擎为独立子流）。"""
    gate_u = rng.random()
    pick_u = rng.random()
    if not force:
        if pool["idle_only"]:
            return {"reason": "idle_share"}
        if not (pool["p_roll"] >= 1.0 or (pool["p_roll"] > 0.0 and gate_u < pool["p_roll"])):
            return {"reason": "gate"}
    choices = [r for r in pool["rows"] if r["weight"] > 0 and (not force or not requested or r["card"]["id"] == requested)]
    if not choices:
        return {"reason": "requested_card_ineligible" if force and requested else "empty_pool"}
    values = [r["weight"] for r in choices]
    if not force and pool["floor"] > 0.0:
        values.append(pool["floor"])
    x = pick_u * sum(values)
    acc = 0.0
    for i, v in enumerate(values):
        acc += v
        if x < acc:
            return {"reason": "floor"} if i >= len(choices) else {"pick": choices[i]}
    return {"reason": "floor"} if not force and pool["floor"] > 0.0 else {"pick": choices[-1]}


# ==============================================================================
# 第三部分：快速路径（静态部分预计算，动态部分逐回合套用；--selftest 与慢速路径逐位比对）
# ==============================================================================
class FastPool:
    def __init__(self, s_static, events):
        self.events = events
        self.s_static = s_static
        self.options = events["pool"]
        self.scene = scene_of(s_static)
        self.mults = ENGINE["SCENES"][self.scene]
        people = s_static["people"]
        self.bonus = early_bonus(people, self.scene)  # 人际关系在一次模拟内固定，加成可预计算
        self.remote = s_static.get("remote") or {}
        self.immersion = s_static.get("immersion") if isinstance(s_static.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
        self.enabled = self.immersion.get("enabled", True) is True
        self.node = node_profile(s_static, s_static.get("location") or "")
        circle = owner_circle(s_static, self.scene)
        owner = (s_static.get("room_owner_id") or "") if self.scene == "other_private" else ""
        genders = bath_genders(s_static)
        hooks = s_static.get("hook_scores", {})
        b0 = {"card_until": {}, "char_until": {}, "recent_cast": []}
        # 探针只判静态条件：total=0 使任何「until=-1（未冷却）」都不拦；时段/冷却在 build() 里逐回合判
        probe = dict(s_static, total=0, time_slot="__any__")
        self.entries = []
        for card in events["cards"]:
            targets = [""] if card["type"] == "offstage" else sorted(people.keys())
            for cid in targets:
                p = people.get(cid, {})
                c2 = dict(card, time_slots=[], when=dict(card["when"], time_slots=[]))
                if _blocked(probe, b0, c2, cid, p, genders):
                    continue
                o = self.options
                f = familiarity(p.get("memos", 0), o["familiarity_half"])
                a = p.get("affection", 0.0)
                w = float(card["base_weight"])
                if cid:
                    w *= lerp(o["familiarity_floor"], 1.0, f) * (1.0 + 0.5 * max(-1.0, min(1.0, a / 100.0)))
                w_base = modified_weight(w + hooks.get(cid, 0), card["weight_modifiers"], p.get("tags", []))
                exempt_tags = tuple(self.immersion.get("local_exempt_penalty_tags") or ["宅居"])
                w_local_base = modified_weight(w + hooks.get(cid, 0), card["weight_modifiers"], p.get("tags", []), exempt_tags)
                wm = world_mult(card, cid, s_static.get("world") or {})
                w_base *= wm * taste_suppress(card, a, s_static.get("world") or {})
                w_local_base *= wm * taste_suppress(card, a, s_static.get("world") or {})
                met = p.get("known", False)
                rel = relation_of(cid, p, owner, circle)
                far = remote_info(cid, p, self.remote)
                self.entries.append({
                    "card": card, "cid": cid, "p": p, "w0": w_base, "w0_local": w_local_base, "sal": float(card["salience"]), "far": far,
                    "group": "offstage" if not cid else ("known" if met else "stranger"), "relation": rel,
                    "scene_mult": float(self.mults[rel]),
                    "in_char_exempt": (s_static.get("location") or "") in (p.get("exempt_nodes") or []),
                    "slots": [x for x in TIME_SLOTS if card_slots_ok(card, x)],
                    "budget": stay_budget(card["base_turns"], p.get("trait_mult", 1.0),
                                          tone(met, a, p.get("memos", 0), p.get("deep", 0))),
                })
        # v1.3：presence/encounter 的静态部分只算一次；build() 仅叠加时段、冷却、roam 与客房歇息。
        static_s = dict(s_static, total=0, time_slot="noon", roaming_here={}, roaming_elsewhere={},
                        resting_elsewhere={}, char_until={})
        static_s["_node_cache"] = self.node
        static_s["_local_residents_cache"] = _local_residents(static_s, people)
        for e in self.entries:
            p = e["p"]
            cid = e["cid"]
            e["presence"] = presence_of(cid, p, static_s)
            e["tier"] = char_tier_of(p, static_s)
            e["is_lover"] = p.get("is_lover", False) is True
            e["encounter"] = e["card"].get("encounter", "purposeful")
            if e["encounter"] not in ("casual", "purposeful", "special"):
                e["encounter"] = "purposeful"
            e["outdoor_only"] = (e["card"].get("when") or {}).get("outdoor_only", False) is True
            e["purposeful_known_ok"] = True
            e["traveler_mult"] = 1.0
            if e["presence"] == "traveler" and self.node.get("access") == "secluded":
                lore = self.remote.get("lore_mobility_floor", {}).get(cid, 0)
                e["purposeful_known_ok"] = p.get("known", False) is True or (is_finite(lore) and float(lore) >= 1.0)
                mv = self.immersion.get("secluded_traveler_mult", 0.25)
                e["traveler_mult"] = max(0.0, min(1.0, float(mv))) if is_finite(mv) else 0.25

    def build(self, total, slot, b, roam=None, excluded=(), frequency="", roam_else=None, resting=None):
        roam = roam or {}
        s_dyn = dict(self.s_static, total=total, time_slot=slot, roaming_here=roam,
                     roaming_elsewhere=roam_else or {}, resting_elsewhere=resting or {},
                     char_until=b.get("char_until", {}))
        s_dyn["_node_cache"] = self.node
        s_dyn["_local_residents_cache"] = _local_residents(s_dyn, s_dyn.get("people") or {})
        imm = s_dyn.get("immersion") if isinstance(s_dyn.get("immersion"), dict) else self.immersion
        cands, highest = [], -math.inf
        for e in self.entries:
            cid = e["cid"]
            if slot not in e["slots"] or total < int(b["card_until"].get(e["card"]["id"], -1)):
                continue
            if cid and (cid in excluded or total < int(b["char_until"].get(cid, -1))):
                continue
            if e["presence"] in ("unavailable", "scheduled_elsewhere"):
                continue
            if cid and (cid in (roam_else or {}) or (self.enabled and cid in (resting or {}))):
                continue
            presence = "local" if cid and cid in roam else e["presence"]
            far = {"remote": False, "mult": 1.0, "cluster": ""} if (self.enabled and presence == "local") else e["far"]
            if far["remote"] and total < int(b.get("remote_until", -1)):
                continue
            night = slot == "night" or slot not in TIME_SLOTS
            imm = s_dyn.get("immersion") if isinstance(s_dyn.get("immersion"), dict) else STORE_DEFAULTS["immersion"]
            curfew = int(imm.get("curfew_min_tier", 5)) if is_finite(imm.get("curfew_min_tier", 5)) else 5
            night_tag = imm.get("nocturnal_tag") or "夜行"
            night_hit = self.enabled and night and e["tier"] >= curfew and night_tag not in (e["p"].get("tags") or [])
            if night_hit and presence in ("invited", "traveler") and not (presence == "invited" and e["is_lover"]):
                presence = "inaccessible"
            if self.enabled and e["outdoor_only"] and s_dyn.get("indoor_state") != "outdoor":
                continue
            if self.enabled and e["encounter"] == "casual":
                if s_dyn.get("indoor_state") != "outdoor":
                    continue
                if cid and presence != "local" and self.node.get("access") != "open":
                    continue
                if presence == "inaccessible":
                    continue
            elif self.enabled and presence == "inaccessible" and e["encounter"] != "special":
                continue
            traveler_mult = 1.0
            if self.enabled and e["encounter"] == "purposeful" and presence == "traveler" and self.node.get("access") == "secluded":
                if not e["purposeful_known_ok"]:
                    continue
                traveler_mult = e["traveler_mult"]
            decay = recovery(total, int(b["char_until"].get(cid, -1))) * ENGINE["STREAK_DECAY"] ** b["recent_cast"].count(cid)
            w = (e["w0_local"] if (self.enabled and (presence == "local" or e["in_char_exempt"])) else e["w0"]) * decay
            roaming = bool(cid) and roam.get(cid, False) is True
            if roaming:
                w *= ENGINE["ROAM_MULT"]
            lm_v = self.node.get("local_mult", imm.get("secluded_local_mult", 2.3))
            local_mult = max(1.0, min(5.0, float(lm_v))) if (self.enabled and self.node.get("access") == "secluded" and presence == "local" and is_finite(lm_v)) else 1.0
            w *= far["mult"] * traveler_mult * local_mult
            if w <= 0.0:
                continue
            highest = max(highest, e["sal"])
            cands.append({"card": e["card"], "cid": cid, "group": e["group"], "relation": e["relation"], "roam": roaming,
                          "scene_mult": e["scene_mult"], "weight": w, "budget": e["budget"],
                          "presence": presence, "char_tier": e["tier"],
                          "night_blocked": night_hit,
                          "traveler_mult": traveler_mult,
                          "remote": far["remote"], "explore": far["mult"], "cluster": far["cluster"]})
        return _finish_pool(cands, {}, highest, self.options, self.scene, self.mults, self.bonus, self.remote, gate_mult(frequency),
                            secluded_imm=(self.enabled and self.node.get("access") == "secluded"), imm=imm, node=self.node)


# ==============================================================================
# 第四部分：快照构造
# ==============================================================================
def slot_of(mins):
    m = mins % 1440
    for name, lo, hi in SIM_ENV["time_slot_bounds"]:
        if lo <= m < hi or lo <= m + 1440 < hi:
            return name
    return "night"


POWER_TIERS = {}
def _load_power_tiers():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "research", "v1_3_power_tiers.json")
    try:
        with open(path, encoding="utf-8") as f:
            doc = json.load(f)
        tiers = {str(k): int(v) for k, v in (doc.get("tiers") or doc).items() if is_finite(v)}
        binds = doc.get("bind_nodes") if isinstance(doc.get("bind_nodes"), dict) else {}
        SIM_ENV["bind_nodes"].update({str(k): str(v) for k, v in binds.items() if isinstance(v, str) and v})
        return tiers
    except Exception:
        return {}
POWER_TIERS = _load_power_tiers()


def build_people(chars, preset_key):
    preset = SIM_ENV["presets"][preset_key]
    people = {}
    for cid, c in chars.items():
        aff, memos = preset["known"].get(cid, (0.0, 0))
        tier = power_tier_of(c.get("power_tier"))
        if tier < 0:
            tier = POWER_TIERS.get(cid, 5)
        people[cid] = {
            "name": cid, "enabled": c.get("enabled", True), "gender": c.get("gender", "female"),
            "close_to": list(c.get("close_to", [])), "bind_node": SIM_ENV["bind_nodes"].get(cid, ""),
            "power_tier": tier,
            "is_lover": cid in preset["lovers"], "known": cid in preset["known"], "affection": aff, "memos": memos,
            "deep": 0, "tags": list(c.get("tags", [])), "agenda": list(c.get("agenda", [])),
            "exempt_nodes": list(c.get("exempt_nodes", [])) if isinstance(c.get("exempt_nodes"), list) else [],
            "trait_mult": c.get("trait_stay_mult", 1.0),
        }
    hooks = {k: v for k, v in preset["hooks"].items() if k in people}
    plan = [{"cid": cid, "node": node, "start": st, "end": en, "sub_spot": "主区域"}
            for cid, node, st, en in preset["roam"] if cid in people]
    return people, hooks, plan


def make_snapshot(people, hooks, scene_key, mins, plan=None, present=(), day=5):
    sc = SIM_ENV["scenes"][scene_key]
    present = list(present)
    portraits = {cid: True for cid in present}
    bath = sc["scene_type"] in ("public_bath", "private_bath")
    roam = roaming_maps(plan or [], sc["location"], mins, day, sc["sub_spot"])
    return {
        "key": "sim", "day": day, "mins": mins, "hist": 0, "total": day * 1440 + mins,
        "time_slot": slot_of(mins), "location": sc["location"], "scene_type": sc["scene_type"],
        "indoor_state": "outdoor" if sc["scene_type"] == "public" else "indoor",
        "room_owner_id": sc["owner"], "roaming_here": roam["roaming_here"],
        "roaming_elsewhere": roam["roaming_elsewhere"], "resting_elsewhere": roam["resting_elsewhere"],
        "bath_same_gender": bath and len(present) > 0,
        "present_npc_genders": [people[c]["gender"] for c in present if c in people],
        "people": people, "hook_scores": hooks, "played": "", "companions": [], "portraits": portraits,
        "departed": [], "can_arrive": True, "reserved": {}, "char_until": {},
        "nodes": STORE_DEFAULTS["nodes"], "immersion": STORE_DEFAULTS["immersion"],
        "remote": remote_snapshot(SIM_ENV["remote_visited_clusters"]),
        "world": world_snapshot(), "ineligible": {},
    }


def fresh_b():
    return {"card_until": {}, "char_until": {}, "recent_cast": []}


# ==============================================================================
# 第五部分：评估器
# ==============================================================================
def share(rows, pred, denom):
    return sum(r["weight"] for r in rows if pred(r)) / denom * 100.0 if denom > 0 else 0.0


def scene_eval(people, hooks, events, scene_key, plan=None, present=(), b=None, mins=None):
    s = make_snapshot(people, hooks, scene_key, SIM_ENV["scene_eval_mins"] if mins is None else mins, plan, present)
    pool = build_pool(s, b or fresh_b(), events)
    rows = pool["rows"]
    visitors = sum(r["weight"] for r in rows if r["group"] != "offstage")
    outcome = pool["active"] + pool["floor"]
    out = {
        "pool": pool, "snapshot": s,
        "rate": pool["p_roll"] * (pool["active"] / outcome if outcome > 0 else 0.0) * 100.0,
        "floor_pct": pool["floor"] / outcome * 100.0 if outcome > 0 else 100.0,
        "offstage_pct": pool["offstage"] / outcome * 100.0 if outcome > 0 else 0.0,
        "offstage_of_active": pool["offstage"] / pool["active"] * 100.0 if pool["active"] > 0 else 0.0,
        "visitor_total": visitors,
    }
    for rel in ("owner", "lover", "circle", "known", "stranger"):
        out["v_" + rel] = share(rows, lambda r, rel=rel: r["relation"] == rel, visitors)
    out["stranger_draw_pct"] = share(rows, lambda r: r["group"] == "stranger", outcome)
    return out


def simulate_days(fast_by_scene, people, plan, pace, days, seed, scene_key="public"):
    rng = random.Random(seed)
    idle_req, cap = ENGINE["PACE"][pace]
    fp = fast_by_scene[scene_key]
    loc = SIM_ENV["scenes"][scene_key]["location"]
    b = fresh_b()
    counts, firsts, seconds, gaps_after_release, idle_at_trigger, t2t = [], [], [], [], [], []
    picks = {"visitor": 0, "offstage": 0, "stranger": 0, "repeat": 0, "remote": 0, "remote_violation": 0}
    last_cid = None
    stats = {"gate": 0, "floor": 0, "empty_pool": 0, "redline": 0, "visitor_turns": 0}
    breath_violations = 0
    for day in range(1, days + 1):
        mins = SIM_ENV["wake_start_mins"]
        idle = idle_next(0, "new_day")
        today, visitor, release_turn, last_trigger = 0, None, 0, None
        for turn in range(1, SIM_ENV["turns_per_day"] + 1):
            mins += rng.randint(*SIM_ENV["mins_per_turn_range"])
            total = day * 1440 + mins
            if visitor is not None:
                stats["visitor_turns"] += 1
                visitor["turns"] += 1
                p = leave_probability(visitor["turns"], visitor["budget"])
                if p >= 1.0 or (p > 0.0 and rng.random() < p):
                    if SIM_ENV["char_cooldown_at"] == "departure":
                        b["char_until"][visitor["cid"]] = total + ENGINE["CHAR_COOLDOWN"]
                    visitor = None
                    release_turn = turn
                idle = idle_next(idle, "visitor")
                continue
            if rng.random() < SIM_ENV["redline_block_prob"]:
                stats["redline"] += 1
                idle = idle_next(idle, "redline")
                continue
            if pace_block(idle, today, pace):
                idle = idle_next(idle, "idle")
                continue
            rm = roaming_maps(plan or [], loc, mins, day, SIM_ENV["scenes"][scene_key]["sub_spot"]) if plan else {"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}}
            pool = fp.build(total, slot_of(mins), b, rm["roaming_here"], frequency=pace,
                            roam_else=rm["roaming_elsewhere"], resting=rm["resting_elsewhere"])
            res = draw(pool, rng)
            if "pick" not in res:
                stats[res["reason"]] = stats.get(res["reason"], 0) + 1
                idle = idle_next(idle, "idle")
                continue
            row = res["pick"]
            today += 1
            idle_at_trigger.append(idle)
            if today >= 2:
                gaps_after_release.append(turn - release_turn)
                if turn - release_turn <= idle_req:
                    breath_violations += 1
                t2t.append(turn - last_trigger)
            last_trigger = turn
            if today == 1:
                firsts.append(turn)
            elif today == 2:
                seconds.append(turn)
            b["card_until"][row["card"]["id"]] = total + int(row["card"]["cooldown_mins"])
            idle = idle_next(idle, "triggered")
            if row.get("remote"):
                picks["remote"] += 1
                picks["remote_violation"] += total < int(b.get("remote_until", -1))
                b["remote_until"] = total + int(STORE_DEFAULTS["remote"]["cooldown_mins"])
            if row["cid"]:
                picks["visitor"] += 1
                picks["stranger"] += row["group"] == "stranger"
                picks["repeat"] += row["cid"] == last_cid
                last_cid = row["cid"]
                b["recent_cast"] = (b["recent_cast"] + [row["cid"]])[-10:]
                if SIM_ENV["char_cooldown_at"] != "departure":
                    b["char_until"][row["cid"]] = total + ENGINE["CHAR_COOLDOWN"]
                visitor = {"cid": row["cid"], "turns": 0, "budget": row["budget"]}
            else:
                picks["offstage"] += 1
                release_turn = turn
        if visitor is not None and SIM_ENV["char_cooldown_at"] == "departure":
            b["char_until"][visitor["cid"]] = day * 1440 + mins + ENGINE["CHAR_COOLDOWN"]
        counts.append(today)

    def avg(x):
        return sum(x) / len(x) if x else float("nan")
    return {
        "pace": pace, "days": days, "cap": cap, "idle_req": idle_req,
        "avg": avg(counts), "zero_pct": counts.count(0) / days * 100.0,
        "cap_pct": sum(1 for x in counts if x >= cap) / days * 100.0,
        "first": avg(firsts), "second": avg(seconds),
        "gap_after_release": avg(gaps_after_release), "gap_min": min(gaps_after_release) if gaps_after_release else None,
        "idle_min": min(idle_at_trigger) if idle_at_trigger else None, "t2t": avg(t2t),
        "breath_violations": breath_violations, "picks": picks, "stats": stats,
        "dist": {k: counts.count(k) / days * 100.0 for k in range(cap + 1)},
    }


def empty_pool_test(people, hooks, events, scene_key, include_offstage=False):
    """极端空池：房主/伴侣/close_to/同节点/全部熟人在冷却，只剩外地生面孔（可选保留场外动静）。"""
    s = make_snapshot(people, hooks, scene_key, SIM_ENV["scene_eval_mins"])
    circle = owner_circle(s, scene_of(s))
    owner = s["room_owner_id"] if scene_of(s) == "other_private" else ""
    b = fresh_b()
    far = s["total"] + 10 ** 6
    for cid, p in people.items():
        if p["known"] or p["is_lover"] or cid in circle or cid == owner:
            b["char_until"][cid] = far
    if not include_offstage:
        for c in events["cards"]:
            if c["type"] == "offstage":
                b["card_until"][c["id"]] = far
    pool = build_pool(s, b, events)
    outcome = pool["active"] + pool["floor"]
    rels = sorted(set(r["relation"] for r in pool["rows"]))
    return {"floor_pct": pool["floor"] / outcome * 100.0 if outcome else 100.0,
            "stranger_pct": share(pool["rows"], lambda r: r["group"] == "stranger", outcome),
            "offstage_pct": share(pool["rows"], lambda r: r["group"] == "offstage", outcome),
            "n_rows": len(pool["rows"]), "rels": rels, "scale": pool["scale"],
            "v10_stranger_pct": _v10_stranger_pct(pool, s)}


def _v10_stranger_pct(pool, s):
    """对照组：v1.0 封顶公式（熟人总权为 0 时不封顶）在同一池上的硬塞生面孔概率。"""
    strangers_raw = sum(r["pre_scene"] / pool["scale"] * r["scene_mult"] for r in pool["rows"] if r["group"] == "stranger") \
        if pool["scale"] > 0 else 0.0
    known = pool["known"]
    if known > 0 and pool["strangers"] > 0:
        return float("nan")
    others = sum(r["weight"] for r in pool["rows"] if r["group"] != "stranger")
    tot = strangers_raw + others + pool["floor"]
    return strangers_raw / tot * 100.0 if tot else 0.0


def roam_test(chars, events):
    cfg = SIM_ENV["roam_test"]
    people, hooks, plan = build_people(chars, cfg["preset"])
    s_on = make_snapshot(people, hooks, cfg["scene"], cfg["mins"], plan)
    hits = sorted(s_on["roaming_here"].keys())
    s_off = dict(s_on, roaming_here={})
    on, off = build_pool(s_on, fresh_b(), events), build_pool(s_off, fresh_b(), events)

    def by_cid(pool):
        out, tot = {}, pool["active"] + pool["floor"]
        for r in pool["rows"]:
            if r["cid"]:
                out[r["cid"]] = out.get(r["cid"], 0.0) + r["weight"] / tot * 100.0
        return out
    a_on, a_off = by_cid(on), by_cid(off)
    roam_on, roam_off = sum(a_on.get(c, 0) for c in hits), sum(a_off.get(c, 0) for c in hits)
    keep = {}
    for cid, p in people.items():
        if p["known"] and cid not in hits and p["affection"] >= TARGETS["roam_keep_aff"] and a_off.get(cid, 0) > 0:
            keep[cid] = a_on.get(cid, 0.0) / a_off[cid]
    return {
        "hits": hits, "roam_on": roam_on, "roam_off": roam_off, "ratio": roam_on / roam_off if roam_off else float("nan"),
        "stranger_on": share(on["rows"], lambda r: r["group"] == "stranger", on["active"] + on["floor"]),
        "stranger_vs_known": (sum(r["pre_scene"] for r in on["rows"] if r["group"] == "stranger") / max(on["known"], on["floor"])),
        "cap": events["pool"]["stranger_cap"], "keep": keep, "keep_min": min(keep.values()) if keep else float("nan"),
    }


def bath_test(people, hooks, events):
    out = {}
    male = [c for c, p in people.items() if p["gender"] == "male"]
    female_npc = next(c for c, p in sorted(people.items()) if p["gender"] == "female" and p["enabled"]
                      and "禁足" not in p["tags"] and c != "char_reimu_th06")
    for scene in ("public_bath", "private_bath"):
        with_f = scene_eval(people, hooks, events, scene, present=[female_npc])
        alone = scene_eval(people, hooks, events, scene, present=[])
        ref = dict(make_snapshot(people, hooks, scene, SIM_ENV["scene_eval_mins"]), bath_same_gender=False)
        ref_pool = build_pool(ref, fresh_b(), events)
        tot_f = with_f["pool"]["active"] + with_f["pool"]["floor"]
        rng = random.Random(7)
        mc_male = sum(1 for _ in range(200000)
                      if (lambda r: "pick" in r and r["pick"]["cid"] in male)(draw(with_f["pool"], rng)))
        out[scene] = {
            "present": female_npc,
            "male_pct_with_female": share(with_f["pool"]["rows"], lambda r: r["cid"] in male, tot_f),
            "male_mc_hits": mc_male,
            "male_pct_alone": share(alone["pool"]["rows"], lambda r: r["cid"] in male,
                                    alone["pool"]["active"] + alone["pool"]["floor"]),
            "alone_same_as_nofilter": sorted((r["card"]["id"], r["cid"], round(r["weight"], 12)) for r in alone["pool"]["rows"])
            == sorted((r["card"]["id"], r["cid"], round(r["weight"], 12)) for r in ref_pool["rows"]),
            "skipped_gender": with_f["pool"]["skipped"].get("bath_gender", 0),
        }
    return out


# ==============================================================================
# 第六部分：总评与报告
# ==============================================================================
def in_range(v, lo_hi):
    return v == v and lo_hi[0] <= v <= lo_hi[1]


def run_suite(chars, events, days, seed, verbose=True):
    res = {"checks": [], "presets": {}}

    def check(group, name, ok, value):
        res["checks"].append((group, name, bool(ok), value))

    people_mid, hooks_mid, plan_mid = build_people(chars, "mid")
    fast_mid = {}
    for key in ("public",):
        s0 = make_snapshot(people_mid, hooks_mid, key, 0)
        fast_mid[key] = FastPool(s0, events)
    # 1. 日常节奏（mid 预设公共区，含 daily_roam_plan）
    day = {}
    for i, pace in enumerate(("low", "medium", "high")):
        day[pace] = simulate_days(fast_mid, people_mid, plan_mid, pace, days, seed + i)
    res["day"] = day
    m, lo, hi = day["medium"], day["low"], day["high"]
    check(1, "medium 日均触发 1.70~2.00", in_range(m["avg"], TARGETS["medium_avg"]), f"{m['avg']:.3f}")
    check(1, "medium 零事件天 < 3%", m["zero_pct"] < TARGETS["medium_zero_pct_max"], f"{m['zero_pct']:.2f}%")
    check(1, "medium 第 1 次平均回合 3~6", in_range(m["first"], TARGETS["medium_first"]), f"{m['first']:.2f}")
    check(1, "medium 第 2 次平均回合 15~20", in_range(m["second"], TARGETS["medium_second"]), f"{m['second']:.2f}")
    for p in (lo, m, hi):
        ok = p["breath_violations"] == 0 and (p["idle_min"] is None or p["idle_min"] >= p["idle_req"])
        check(1, f"{p['pace']} 退场后 ≥{p['idle_req']} 有效空闲回合才来下一位（违例数 0）", ok,
              f"违例 {p['breath_violations']}，触发时最少空闲 {p['idle_min']}，退场→下一位最短 {p['gap_min']} 回合")
    check(1, "low 日均 0.95~1.00", in_range(lo["avg"], TARGETS["low_avg"]), f"{lo['avg']:.3f}")
    check(1, "low 第 1 次平均回合 6~10", in_range(lo["first"], TARGETS["low_first"]), f"{lo['first']:.2f}")
    check(1, "high 日均 2.60~2.95", in_range(hi["avg"], TARGETS["high_avg"]), f"{hi['avg']:.3f}")
    check(1, "high 退场→下一位平均间隔 6~8 回合", in_range(hi["gap_after_release"], TARGETS["high_gap"]),
          f"{hi['gap_after_release']:.2f}")

    # 2~4. 场景评估（三档预设 × 5 场景）
    for preset in ("early", "mid", "late"):
        people, hooks, plan = build_people(chars, preset)
        res["presets"][preset] = {k: scene_eval(people, hooks, events, k) for k in SIM_ENV["scenes"]}
    sc = res["presets"]["mid"]
    rates = {k: sc[k]["rate"] for k in sc}
    check(2, "梯度 公共区 > 大众浴池 ≥ 私室 > 贷切私汤（mid）",
          rates["public"] > rates["public_bath"] >= rates["other_private"] > rates["private_bath"],
          " > ".join(f"{k}={rates[k]:.2f}%" for k in ("public", "public_bath", "other_private", "private_bath")))
    for preset in ("early", "mid", "late"):
        r = {k: res["presets"][preset][k]["rate"] for k in sc}
        check(2, f"梯度保持（{preset}）", r["public"] > r["public_bath"] >= r["other_private"] > r["private_bath"],
              " / ".join(f"{r[k]:.2f}%" for k in ("public", "public_bath", "other_private", "private_bath")))
    for k, rng_ in TARGETS["scene_rate"].items():
        check(2, f"{k} 单抽有效触发率 {rng_[0]:g}~{rng_[1]:g}%（mid）", in_range(rates[k], rng_), f"{rates[k]:.2f}%")

    # 3. W_floor 极端空池
    res["empty"] = {}
    for preset in ("early", "mid", "late"):
        people, hooks, _ = build_people(chars, preset)
        for k in ("other_private", "private_bath"):
            e = empty_pool_test(people, hooks, events, k)
            e2 = empty_pool_test(people, hooks, events, k, include_offstage=True)
            res["empty"][(preset, k)] = (e, e2)
            check(3, f"极端空池 {k}（{preset}）轮空 > 85% 且硬塞生面孔 < 15%",
                  e["floor_pct"] > TARGETS["empty_floor_min"] and e["stranger_pct"] < TARGETS["empty_stranger_max"],
                  f"轮空 {e['floor_pct']:.2f}% / 生面孔 {e['stranger_pct']:.2f}%（v1.0 封顶对照 {e['v10_stranger_pct']:.1f}%）")
            check(3, f"极端空池+场外动静可用 {k}（{preset}）硬塞生面孔 < 15%",
                  e2["stranger_pct"] < TARGETS["empty_stranger_max"],
                  f"生面孔 {e2['stranger_pct']:.2f}% / 场外 {e2['offstage_pct']:.2f}% / 轮空 {e2['floor_pct']:.2f}%")
    for preset in ("mid", "late"):
        d = res["presets"][preset]["public"]["floor_pct"]
        check(3, f"熟人齐备公共区 W_floor 稀释 < 5%（{preset}）", d < TARGETS["public_dilution_max"], f"{d:.2f}%")

    # 4. 关系保真
    for preset in ("early", "mid", "late"):
        op = res["presets"][preset]["other_private"]
        inner = op["v_owner"] + op["v_circle"] + op["v_lover"]
        outer = op["v_known"] + op["v_stranger"]
        check(4, f"他人私室 房主+close_to+同节点+伴侣 > 85%（{preset}）", inner > TARGETS["private_circle_min"], f"{inner:.2f}%")
        check(4, f"他人私室 外地熟人+生面孔 < 10%（{preset}）", outer < TARGETS["private_outsider_max"], f"{outer:.2f}%")
    hb = res["presets"]["late"]["home_bedroom"]
    people_late, _, _ = build_people(chars, "late")
    hi_aff = {c for c, p in people_late.items() if p["known"] and p["affection"] >= TARGETS["bedroom_high_aff"]}
    dom = share(hb["pool"]["rows"], lambda r: r["relation"] == "lover" or r["cid"] in hi_aff, hb["visitor_total"])
    res["bedroom_dom"] = dom
    check(4, "自家主卧（late）伴侣+高好感(≥60)熟人占主导 ≥ 50%", dom >= TARGETS["bedroom_dominant_min"], f"{dom:.2f}%")
    for preset in ("early", "mid", "late"):
        v = res["presets"][preset]["home_bedroom"]["v_stranger"]
        check(4, f"自家主卧 生面孔 < 5%（{preset}）", v < TARGETS["bedroom_stranger_max"], f"{v:.2f}%")
    res["bath"] = {}
    for preset in ("early", "mid", "late"):
        people, hooks, _ = build_people(chars, preset)
        bt = bath_test(people, hooks, events)
        res["bath"][preset] = bt
        for k, v in bt.items():
            check(4, f"{k}（{preset}）在场有女性 NPC 时男性 NPC 概率 = 0.00%",
                  v["male_pct_with_female"] == 0.0 and v["male_mc_hits"] == 0,
                  f"解析 {v['male_pct_with_female']:.4f}% / 20 万次抽签命中 {v['male_mc_hits']}")
            check(4, f"{k}（{preset}）仅主角时不做性别过滤（与无过滤池逐项一致）", v["alone_same_as_nofilter"],
                  f"男性 NPC 概率 {v['male_pct_alone']:.3f}%")
    for preset in ("early", "mid", "late"):
        for k in ("other_private", "private_bath"):
            v = res["presets"][preset][k]["offstage_pct"]
            check(4, f"{k} offstage 占比 < 15%（{preset}）", v < TARGETS["offstage_max"], f"{v:.2f}%")

    # 5. roam_plan
    rt = roam_test(chars, events)
    res["roam"] = rt
    cfg = SIM_ENV["roam_test"]
    node = SIM_ENV["scenes"][cfg["scene"]]["location"]
    expect = sorted({cid for cid, n, st, en in SIM_ENV["presets"][cfg["preset"]]["roam"]
                     if cid in chars and n == node and int(st) <= cfg["mins"] < int(en)})
    check(5, f"顺路命中集合 = 预设中在册且时间吻合者（独立计算，基准包应为 {cfg['expect_hits']} 人）",
          rt["hits"] == expect and len(expect) >= 1, f"{len(rt['hits'])} 人：" + ", ".join(rt["hits"]))
    check(5, "顺路 3 人合计抽出占比提升 1.8×~2.5×", in_range(rt["ratio"], TARGETS["roam_ratio"]),
          f"{rt['roam_off']:.2f}% → {rt['roam_on']:.2f}%（×{rt['ratio']:.3f}）")
    check(5, "生面孔总权 ≤ stranger_cap × max(熟人总权, W_floor)", rt["stranger_vs_known"] <= rt["cap"] + 1e-9,
          f"{rt['stranger_vs_known']:.4f} ≤ {rt['cap']:.2f}")
    check(5, "非顺路高好感(≥50)熟人保留 ≥ 75% 原占比（不压成死卡）", rt["keep_min"] >= TARGETS["roam_keep_min"],
          ", ".join(f"{c}×{v:.3f}" for c, v in sorted(rt["keep"].items())))
    # 6. 开局破冰（仅公共区）
    p_early, h_early, pl_early = build_people(chars, "early")
    p_mid, _, _ = build_people(chars, "mid")
    n_early = sum(1 for p in p_early.values() if p["known"] and p["enabled"])
    want = ENGINE["EARLY_STRANGER_BONUS"] * max(0.0, 1.0 - n_early / ENGINE["EARLY_KNOWN_THRESHOLD"])
    got = res["presets"]["early"]["public"]["pool"]["early_bonus"]
    check(6, f"early 公共区加成 = {ENGINE['EARLY_STRANGER_BONUS']:g}×(1-{n_early}/{ENGINE['EARLY_KNOWN_THRESHOLD']:g})",
          abs(got - want) < 1e-12 and got > 0, f"{got:.4f}")
    priv = {k: res["presets"]["early"][k]["pool"]["early_bonus"] for k in SIM_ENV["scenes"] if k != "public"}
    check(6, "私室 / 主卧 / 浴池 / 私汤加成严格为 0（early）", all(v == 0.0 for v in priv.values()),
          " / ".join(f"{k}={v:g}" for k, v in priv.items()))
    n_mid = sum(1 for p in p_mid.values() if p["known"] and p["enabled"])
    check(6, f"熟人 ≥ {ENGINE['EARLY_KNOWN_THRESHOLD']:g} 时加成归零（mid，{n_mid} 人）",
          res["presets"]["mid"]["public"]["pool"]["early_bonus"] == 0.0 and n_mid >= ENGINE["EARLY_KNOWN_THRESHOLD"],
          f"{res['presets']['mid']['public']['pool']['early_bonus']:g}")
    fp_early = {"public": FastPool(make_snapshot(p_early, h_early, "public", 0), events)}
    ed = simulate_days(fp_early, p_early, pl_early, "medium", min(days, 1000), seed + 61)
    res["early_day"] = ed
    n_ev = ed["picks"]["visitor"] + ed["picks"]["offstage"]
    off_pct = ed["picks"]["offstage"] / n_ev * 100.0 if n_ev else 100.0
    rep_pct = ed["picks"]["repeat"] / ed["picks"]["visitor"] * 100.0 if ed["picks"]["visitor"] else 100.0
    check(6, f"early 公共区 {min(days, 1000)} 日：场外动静占事件 < {TARGETS['early_public_offstage_max']:g}%",
          off_pct < TARGETS["early_public_offstage_max"], f"{off_pct:.1f}%（日均 {ed['avg']:.3f}）")
    check(6, f"early 公共区：同一人连续来访 < {TARGETS['early_public_repeat_max']:g}%",
          rep_pct < TARGETS["early_public_repeat_max"],
          f"{rep_pct:.1f}%（生面孔 {ed['picks']['stranger']}/{ed['picks']['visitor']} 位访客）")
    # 7. M2 偏远区软压权（Phase 1A，常数为待拟合初始值）
    rd = STORE_DEFAULTS["remote"]
    cap_n = rd["cap_normal"]
    remote_ids = sorted(c for c in chars if SIM_ENV["bind_nodes"].get(c, "") in rd["regions"])
    if not remote_ids:
        pub = res["presets"]["mid"]["public"]["pool"]
        check(7, "本角色表没有偏远区角色：M2 零影响（远客权重 0、无远客行）",
              pub["remote_weight"] == 0.0 and not any(r.get("remote") for r in pub["rows"]), "0 行")
    else:
        pm, hm, plm = build_people(chars, "mid")
        pub = res["presets"]["mid"]["public"]["pool"]
        outcome = pub["active"] + pub["floor"]
        rs = pub["remote_weight"] / outcome * 100.0 if outcome else 0.0
        check(7, f"mid 公共区：未探索偏远区角色合计占比 ≤ cap_normal {cap_n * 100:g}%",
              rs <= cap_n * 100.0 + 1e-9 and pub["remote_weight"] > 0, f"{rs:.2f}%（封顶系数 {pub['remote_scale']:.3f}，偏远区在册 {len(remote_ids)} 人）")
        kr = [r for r in pub["rows"] if r["cid"] == "char_koishi_th11"]
        check(7, "古明地恋（lore_mobility_floor=1）不算远客、乘子 1.0", bool(kr) and all(not r["remote"] and r["explore"] == 1.0 for r in kr),
              f"{len(kr)} 行")
        s_vis = make_snapshot(pm, hm, "public", SIM_ENV["scene_eval_mins"])
        s_vis["remote"] = remote_snapshot({"underworld": True})
        pv = build_pool(s_vis, fresh_b(), events)
        under = [r for r in pv["rows"] if SIM_ENV["bind_nodes"].get(r["cid"], "") in rd["regions"] and rd["regions"][SIM_ENV["bind_nodes"][r["cid"]]] == "underworld"]
        back = [r for r in pv["rows"] if r.get("remote")]
        check(7, "已踏足地底：地底角色乘子 1.0、不计远客；后户之国仍为远客",
              bool(under) and all(not r["remote"] and r["explore"] == 1.0 for r in under) and all(r["cluster"] == "backdoor" for r in back) and bool(back),
              f"地底行 {len(under)} / 后户远客行 {len(back)}")
        pk = {c: dict(v) for c, v in pm.items()}
        pk["char_satori_th11"]["known"] = True
        rk = [r for r in build_pool(dict(s_vis, people=pk, remote=remote_snapshot()), fresh_b(), events)["rows"] if r["cid"] == "char_satori_th11"]
        check(7, "已相识的偏远区角色（觉）不计远客、乘子 1.0", bool(rk) and all(not r["remote"] and r["explore"] == 1.0 for r in rk), f"{len(rk)} 行")
        bc = fresh_b()
        s0 = make_snapshot(pm, hm, "public", SIM_ENV["scene_eval_mins"])
        bc["remote_until"] = s0["total"] + 60
        pc = build_pool(s0, bc, events)
        check(7, "远客冷却中：池内没有任何远客", not any(r.get("remote") for r in pc["rows"]) and pc["skipped"].get("remote_cooldown", 0) > 0,
              f"剔除 {pc['skipped'].get('remote_cooldown', 0)} 行")
        pe = {c: (dict(v, known=False) if c in remote_ids else dict(v)) for c, v in pm.items()}
        be = fresh_b()
        for c, v in pe.items():
            if c not in remote_ids:
                be["char_until"][c] = s0["total"] + 10 ** 6
        for c in events["cards"]:
            if c["type"] == "offstage":
                be["card_until"][c["id"]] = s0["total"] + 10 ** 6
        px = build_pool(dict(s0, people=pe), be, events)
        out_x = px["active"] + px["floor"]
        sx = px["remote_weight"] / out_x * 100.0 if out_x else 0.0
        check(7, f"极端空池（只剩远客）：远客占比仍 ≤ cap_normal，其余全落空签", sx <= cap_n * 100.0 + 1e-9 and px["remote_weight"] > 0,
              f"远客 {sx:.2f}% / 空签 {px['floor'] / out_x * 100.0:.2f}%")
        tags_up = remote_info("char_yuugi_th11", pm["char_yuugi_th11"], remote_snapshot())["mult"]
        tags_dn = remote_info("char_parsee_th11", pm["char_parsee_th11"], remote_snapshot())["mult"]
        check(7, "标签自推导：爱热闹的勇仪 > 宅居的帕露西，且都在 [m_floor, 1]",
              rd["m_floor"] <= tags_dn < tags_up <= 1.0, f"勇仪 {tags_up:.3f} / 帕露西 {tags_dn:.3f}")
        fp_mid = {"public": FastPool(make_snapshot(pm, hm, "public", 0), events)}
        md = simulate_days(fp_mid, pm, plm, "medium", min(days, 1000), seed + 71)
        res["remote_day"] = md
        rshare = md["picks"]["remote"] / md["picks"]["visitor"] * 100.0 if md["picks"]["visitor"] else 0.0
        check(7, f"mid 公共区 {min(days, 1000)} 日：远客来访 > 0 且 ≤ cap_normal，冷却违例 0",
              md["picks"]["remote"] > 0 and rshare <= cap_n * 100.0 and md["picks"]["remote_violation"] == 0,
              f"远客 {md['picks']['remote']}/{md['picks']['visitor']} 位访客 = {rshare:.2f}%，约每 {min(days, 1000) / max(md['picks']['remote'], 1):.1f} 天一次")
    # 8. M1 世界状态（Phase 1B；异变 / 流言 / 赴约均为合成快照，逐行镜像 world.gd + GensokyoDirector）
    wd = STORE_DEFAULTS["world"]
    pm8, hm8, _ = build_people(chars, "mid")
    base8 = make_snapshot(pm8, hm8, "public", SIM_ENV["scene_eval_mins"])
    pool8 = build_pool(base8, fresh_b(), events)
    check(8, "无异变 / 无流言 / 无季节偏好卡：全部候选 M_world = 1.0（零回归）",
          all(r.get("world_mult", 1.0) == 1.0 for r in pool8["rows"]), f"{len(pool8['rows'])} 行")
    gs_s = FakeNode({"SEASONS": SEASONS})
    seq = [season_of(gs_s, d) for d in (1, 30, 31, 61, 91, 121)]
    check(8, "季节公式 SEASONS[int((day-1)/30) % 4]：第 1/30/31/61/91/121 天", seq == ["盛夏", "盛夏", "深秋", "寒冬", "早春", "盛夏"]
          and season_of(FakeNode({}), 5) == "", " / ".join(seq))
    gs_c = FakeNode({}, script=FakeScript({"OTHER": 1}, base=FakeScript({"SEASONS": SEASONS})))
    check(8, "SEASONS 只作为脚本常量（且在热挂子类的基类上）时仍能读到；常量表也没有时为 pending",
          season_of(gs_c, 31) == "深秋" and season_of(FakeNode({}, script=FakeScript({})), 31) == "", season_of(gs_c, 31))
    gate_card = dict(events["cards"][0], id="season_gate_probe", when=dict(events["cards"][0]["when"], seasons=["寒冬"]),
                     season_affinity=["盛夏"])
    ev_g = {"pool": events["pool"], "cards": [gate_card]}
    in_summer = build_pool(base8, fresh_b(), ev_g)
    in_winter = build_pool(dict(base8, world=world_snapshot("寒冬")), fresh_b(), ev_g)
    in_unknown = build_pool(dict(base8, world=world_snapshot("")), fresh_b(), ev_g)
    check(8, "when.seasons 硬门控：寒冬限定卡在盛夏 / 季节未知时 0 行，寒冬时放行（并吃反季 ×season_off）",
          not in_summer["rows"] and not in_unknown["rows"] and in_winter["rows"]
          and all(abs(r["world_mult"] - wd["season_off"]) < 1e-12 for r in in_winter["rows"]),
          f"盛夏 {len(in_summer['rows'])} / 未知 {len(in_unknown['rows'])} / 寒冬 {len(in_winter['rows'])} 行")
    gsI = FakeNode(methods={"is_incident_active": lambda: True, "get_incident_stage": lambda: 2,
                            "get_incident_data": lambda: {"active": True, "current": {
                                "id": "inc_probe", "culprit_id": "char_yukari_th07", "culprit_node": "chireiden",
                                "faction_chars": ["char_ran_th07"], "raider_ids": [],
                                "clues": [{"node": "human_village"}, {"node": "old_hell_street"}, {"node": "human_village"}], "start_day": 3.0}}})
    inc = incident_of(gsI, 4)
    check(8, "异变映射：stage 走方法、related_nodes = clues[].node ∪ culprit_node 去重、age = day - start_day；未装 MOD 时 available=false",
          inc["active"] and inc["stage"] == 2 and inc["related_nodes"] == ["human_village", "old_hell_street", "chireiden"]
          and inc["age_days"] == 1 and incident_of(FakeNode(), 4)["available"] is False and incident_of(FakeNode(), 4)["active"] is False,
          f"related={inc['related_nodes']} age={inc['age_days']}")
    rc = remote_context(inc)
    check(8, "M2 接入：related_clusters 经 remote.regions 映射、crisis = crisis_by_stage[stage]",
          rc == {"crisis": wd["crisis_by_stage"][2], "incident_active": True, "related_clusters": ["underworld"]}, str(rc))
    s_inc = dict(base8, world=world_snapshot(incident=inc), remote=remote_snapshot(None, rc))
    pool_inc = build_pool(s_inc, fresh_b(), events)
    culprit_rows = [r for r in pool_inc["rows"] if r["cid"] == "char_yukari_th07"]
    tagged = [r for r in pool_inc["rows"] if any(t in wd["incident_card_tags"] for t in r["card"]["when"].get("any_tags", []))]
    check(8, "异变黑幕锁定：活跃时黑幕（紫）全卡剔除；卡面 allow_culprit=true 时放行",
          not culprit_rows and pool_inc["skipped"].get("culprit", 0) > 0
          and any(r["cid"] == "char_yukari_th07" for r in build_pool(s_inc, fresh_b(), {"pool": events["pool"], "cards": [dict(c, allow_culprit=True) for c in events["cards"]]})["rows"]),
          f"剔除 {pool_inc['skipped'].get('culprit', 0)} 行")
    check(8, "异变热度：带正事/猎奇/调查标签的卡 ×incident_boost，其余卡 ×1.0",
          tagged and all(abs(r["world_mult"] - min(wd["m_max"], wd["incident_boost"])) < 1e-12 for r in tagged)
          and all(r["world_mult"] == 1.0 for r in pool_inc["rows"] if r not in tagged),
          f"加权 {len(tagged)} 行")
    heat = [round(incident_heat(a, wd), 6) for a in (0, 3, 4.5, 6, 9)]
    check(8, "热度衰减窗：0~3 日满额，3~6 日线性回落，≥6 日为 1.0", heat == [wd["incident_boost"], wd["incident_boost"],
          round((wd["incident_boost"] + 1.0) / 2, 6), 1.0, 1.0], str(heat))
    big = dict(wd, incident_boost=9.0, rumor_holder_mult=9.0)
    check(8, "M_world 钳制在 [m_min, m_max]", world_mult(tagged[0]["card"], tagged[0]["cid"], dict(big, season="盛夏", incident=inc,
          rumor_holders={tagged[0]["cid"]: True}, taste={})) == wd["m_max"], f"m_max={wd['m_max']}")
    smR = FakeNode({"active_rumors": [
        {"topic": "听说香霖堂进了一批外界的旧货。", "source": "人里", "holders": {"char_reimu_th06": 2}, "day": 4},
        {"topic": "妖怪之山最近起了大雾！据说三天没散。", "source": "山", "holders": {}, "discussed_by": ["char_aya_th09"], "day": 5},
        {"topic": "很久以前的旧闻", "source": "人里", "holders": {"char_keine_th06": 1}, "day": -2},
        {"topic": "", "source": "x", "day": 5}, "坏条目",
        {"topic": "  听说香霖堂进了一批外界的旧货。 ", "source": "人里 ", "holders": {"char_marisa_th06": 1}, "day": 4},
        {"topic": "第四条", "source": "人里", "holders": {}, "day": 3}]})
    ar = active_rumors([], 5, smR)
    check(8, "流言：只读 active_rumors、组合键去重、超龄（>5 天）淘汰、按 day 降序取前 3",
          [r["day"] for r in ar] == [5, 4, 3] and ar[0]["holders"] == ["char_aya_th09"] and len(rumors_of(FakeNode({"rumors": [1]}))) == 0
          and len(rumors_of(smR)) == 4 and sum(1 for r in rumors_of(smR) if r["day"] == 4) == 1,
          " | ".join(r["key"] for r in ar))
    used = [{"rumor_used": {"tag": ar[1]["key"]}}, {"rumor_used": {"tag": ar[1]["key"]}}]
    check(8, f"流言淡化：同一组合键注入满 {wd['rumor_max_uses']} 次退出活跃池（记录随读档 trim 回滚）",
          all(r["key"] != ar[1]["key"] for r in active_rumors(used, 5, smR)), "")
    s_r = dict(base8, world=world_snapshot(rumor_holders={c: True for r in ar for c in r["holders"]}))
    pr = build_pool(s_r, fresh_b(), events)
    hold = [r for r in pr["rows"] if r["cid"] == "char_reimu_th06"]
    check(8, "M_rumor：持有 / 议论过活跃流言的角色 ×rumor_holder_mult", hold and all(abs(r["world_mult"] - wd["rumor_holder_mult"]) < 1e-12 for r in hold),
          f"{len(hold)} 行")
    hk = world_hook(ar, "char_aya_th09", NEUTRAL_INCIDENT, 5)
    hk2 = world_hook(ar, "char_cirno_th06", inc, 5)
    pre = wd["rumor_prefix"]
    edge = "某" * (70 - len(pre) - 1)
    sm70 = FakeNode({"active_rumors": [{"topic": edge, "source": "x", "holders": {"char_cirno_th06": 1}, "day": 5},
                                       {"topic": edge + "某", "source": "y", "holders": {"char_cirno_th06": 1}, "day": 5}]})
    h70 = world_hook(active_rumors([], 5, sm70), "char_cirno_th06", NEUTRAL_INCIDENT, 5)
    check(8, "{world_hook} 按补句号后的实际长度判断：69 字无标点条目补成 70 字放行，70 字无标点条目（补后 71）跳过",
          h70.get("tag", "").endswith("|x|" + edge) and len(h70["text"]) == 70 and h70["text"].endswith("。"), f"{len(h70.get('text', ''))} 字")
    check(8, "{world_hook}：持有者优先、只取首句、≤70 字；无持有时异变期改用氛围句",
          hk.get("tag") == ar[0]["key"] and hk["text"].endswith("据说三天没散。") is False and len(hk["text"]) <= 70 and hk2.get("text") == wd["incident_hooks"][0],
          f"「{hk.get('text')}」/「{hk2.get('text')}」")
    smD = FakeNode({"daily_roam_plan": {
        "char_marisa_th06": [{"node": "magic_forest", "start": 900, "end": 1020, "is_player_date": True, "met_player": False}],
        "char_alice_th07": [{"node": "human_village", "start": 840, "end": 960, "is_player_date": True}],
        "char_keine_th06": [{"node": "human_village", "start": 600, "end": 720, "is_player_date": True, "met_player": True}],
        "char_sakuya_th06": [{"node": "human_village", "start": 600, "end": 700, "is_player_date": True, "target_day": 9}]},
        "sick_npcs": {"char_eirin_th08": 2, "char_tewi_th08": 0.0}, "grudge_npcs": ["char_cirno_th06", {"x": 1}]},
        {"is_char_sick": lambda c: c == "char_reisen_th08"})
    gsD = FakeNode({"danmaku_state": {"active": True, "opponent_id": "char_suika_th075"}},
                   {"is_recently_departed": lambda c: c == "char_mokou_th06", "get_location_display_name": lambda n: {"human_village": "人间之里"}.get(n, "")})
    av = availability(gsD, smD, sorted(pm8), 5, 560, "human_village", wd["date_guard_mins"])
    av2 = availability(gsD, smD, sorted(pm8), 5, 860, "human_village", wd["date_guard_mins"])
    exp = {"char_eirin_th08": "sick", "char_reisen_th08": "sick", "char_mokou_th06": "departed", "char_cirno_th06": "grudge",
           "char_suika_th075": "danmaku", "char_alice_th07": "player_date"}
    check(8, "可用性门控：生病（字段 / 方法）、刚离场、积怨（只收字符串元素）、弹幕对手、赴约保护窗",
          av["blocked"] == exp and not av["date_window"], ", ".join(f"{k.replace('char_', '')}={v}" for k, v in sorted(av["blocked"].items())))
    check(8, "赴约：保护窗外（早于 start-guard）不拦魔理沙；玩家进入约定地点 + 时间窗 → date_window；已赴约 / 非今天的不算",
          "char_marisa_th06" not in av["blocked"] and av2["date_window"] and "char_keine_th06" not in av2["blocked"] and "char_sakuya_th06" not in av2["blocked"],
          f"14:20 date_window={av2['date_window']}")
    pe8 = build_pool(dict(base8, ineligible=av["blocked"]), fresh_b(), events)
    check(8, "不可用角色在池中 0 行", not any(r["cid"] in exp for r in pe8["rows"]), f"剔除 {sum(v for k, v in pe8['skipped'].items() if k in set(exp.values()))} 行")
    dp = date_promise(gsD, smD, "char_alice_th07", 5, 560)
    check(8, "{pending_promise} 升级：今日未赴约正式约定 → 时间 + 显示名；已赴约 / 他人返回空",
          dp == "今天14:00在人间之里与玩家有约" and date_promise(gsD, smD, "char_keine_th06", 5, 560) == "" and len(dp) <= 30, dp)
    s_mix = dict(s_inc, ineligible=av["blocked"], world=dict(world_snapshot(incident=inc), rumor_holders={"char_reimu_th06": True}))
    slow_m = build_pool(s_mix, fresh_b(), events)
    fast_m = FastPool(s_mix, events).build(s_mix["total"], s_mix["time_slot"], fresh_b(), s_mix["roaming_here"], roam_else=s_mix.get("roaming_elsewhere"), resting=s_mix.get("resting_elsewhere"))
    ks = sorted((r["card"]["id"], r["cid"], r["weight"]) for r in slow_m["rows"])
    kf = sorted((r["card"]["id"], r["cid"], r["weight"]) for r in fast_m["rows"])
    check(8, "非中性世界快照（异变 + 流言 + 不可用）下快速路径与权威路径逐项一致",
          [x[:2] for x in ks] == [x[:2] for x in kf] and max([abs(a[2] - b[2]) for a, b in zip(ks, kf)] + [0.0]) < 1e-9, f"{len(ks)} 行")
    fp_i = {"public": FastPool(s_inc, events)}
    di = simulate_days(fp_i, pm8, [], "medium", min(days, 1000), seed + 81)
    check(8, "异变 stage 2 持续期 medium 日均仍在 1.70~2.00（世界乘子只改谁来，不改节奏）", in_range(di["avg"], TARGETS["medium_avg"]), f"{di['avg']:.3f}")

    # 9. M3 只读口味桥接（Phase 1B；--taste-db 指向 mods/gensokyo_director/taste_fallback_db.gd）
    tdb = load_taste_gd(TASTE_DB_PATH) if TASTE_DB_PATH else None
    if tdb is None:
        check(9, "未提供 --taste-db：跳过口味桥接检查（按 FAIL 计，提醒补参数）", False, "缺 --taste-db")
    else:
        cards_db = {cid: {"name": cid, "tags": c.get("tags", [])} for cid, c in chars.items()}
        rules = {"characters": chars}
        tb = TasteBridgePy(tdb)
        tb.refresh(cards_db, rules)
        enabled = [c for c, x in chars.items() if x.get("enabled", True)]
        check(9, "外部库缺失 → fallback_only，有效角色 100% 有档案（内置库或原型）",
              tb.mode == "fallback_only" and all(tb.get(c)["likes"] or tb.get(c)["drinks"] for c in enabled),
              f"内置 {len(tdb['profiles'])} 人 / 有效 {len(enabled)} 人")
        bad_cols = [c for c, prof in tdb["profiles"].items() if set(prof) - {"likes_food", "dislikes_food", "likes_drinks", "source"}]
        check(9, "内置库只含口味与酒水喜好列（无酒水厌恶列）", not bad_cols and len(tdb["id_alias_map"]) >= len(tdb["profiles"]), f"别名 {len(tdb['id_alias_map'])}")
        name_alice = next(k for k, v in tdb["id_alias_map"].items() if v == "char_alice_th07")
        ext = {"data_version": 2.0, "chars": {
            name_alice: {"name": name_alice, "likes": ["甜", "西式"], "dislikes": [], "drinks": ["红茶味"], "dislikes_drink": ["不该读到"], "likes_food": ["旧列"]},
            "不存在的人": {"likes": ["肉"]}, "坏条目": "x",
            next(k for k, v in tdb["id_alias_map"].items() if v == "char_cirno_th06"): {"likes": [], "dislikes": [], "drinks": []}}}
        tb.refresh(cards_db, rules, ext)
        al = tb.get("char_alice_th07")
        check(9, "外部 card_tastes.json：中文显示名经别名表映射；只读 likes/dislikes/drinks；空列不覆盖；坏条 / 未知名跳过",
              tb.mode == "connected" and tb.mapped == 1 and tb.skipped == 3 and tb.unmatched == 2 and tb.invalid == 1 and tb.not_in_roster == 0
              and al["likes"] == ["甜", "西式"] and al["drinks"] == ["红茶味"]
              and al["dislikes"] == tdb["profiles"]["char_alice_th07"]["dislikes_food"] and "不该读到" not in json.dumps(al, ensure_ascii=False)
              and "旧列" not in al["likes"], f"mapped={tb.mapped} skipped={tb.skipped}")
        tb_r = TasteBridgePy(tdb)
        tb_r.refresh({k: v for k, v in cards_db.items() if k != "char_alice_th07"}, rules, ext)
        check(9, "初始化日志拆分 skipped：not_in_roster（别名命中但本局无此人）/ unmatched（别名漏配）/ invalid（坏条或三列全空），三者之和 = skipped",
              tb_r.not_in_roster == 1 and tb_r.unmatched == 2 and tb_r.invalid == 1 and tb_r.skipped == 4 and tb.skipped == tb.not_in_roster + tb.unmatched + tb.invalid,
              f"roster 缺爱丽丝时 not_in_roster={tb_r.not_in_roster} unmatched={tb_r.unmatched} invalid={tb_r.invalid}")
        tb.refresh(cards_db, rules)
        ev_pick, day_pick = tb.pick("char_suika_th075", "night"), tb.pick("char_suika_th075", "morning")
        check(9, "pick_social_treat：傍晚 / 夜里优先酒水，其余时段吃食；跳过「流行喜爱 / 流行厌恶」元标签",
              ev_pick.get("kind") == "drink" and day_pick.get("kind") == "food"
              and all(tb.pick(c, "noon").get("tag") not in TasteBridgePy.META for c in enabled), f"夜 {ev_pick} / 早 {day_pick}")
        mech = {"适合拍照", "力量涌现", "饱腹", "大份", "招牌", "实惠", "昂贵", "流行喜爱", "流行厌恶", "直饮", "古典", "现代",
                "传说", "猎奇", "不可思议", "梦幻", "燃起来了", "文化底蕴", "毒", "忧郁之毒", "天罚", "黑暗物质"}
        leaked, covered, worst = [], 0, 0
        td_ = STORE_DEFAULTS["taste"]
        for c in enabled:
            got_any = False
            for slot in TIME_SLOTS:
                field, tags = tb.candidates(c, slot)
                for t_ in tags:
                    ph = TasteBridgePy.phrase(t_, field == "drinks")
                    if t_ in mech or not ph:
                        leaked.append((c, t_))
                    hook = "%s偏爱%s，带来的东西可以贴着这个口味，点到为止。" % (SIM_ENV["worst_name"], ph)
                    worst = max(worst, len(hook))
                got_any = got_any or bool(tags)
            covered += got_any
        check(9, "饮食引子只用自然口味短语：夜雀机制 / 玩法标签（高酒精直出、适合拍照、力量涌现、饱腹、大份、招牌…）0 泄漏；最长引子 ≤ hook_max",
              not leaked and worst <= int(td_["hook_max"]) and TasteBridgePy.phrase("高酒精", True) == "烈酒" and TasteBridgePy.phrase("下酒", False) == "下酒小菜",
              f"泄漏 {leaked[:3]}；有自然口味可用 {covered}/{len(enabled)} 人；最长 {worst}/{td_['hook_max']} 字（最长名）")
        nat_bad = [t_ for t_ in list(TasteBridgePy.NATURAL_FOOD) if t_ not in OFFICIAL_FOOD] + [t_ for t_ in list(TasteBridgePy.NATURAL_DRINK) if t_ not in OFFICIAL_DRINK]
        compared, nd = natural_sync(TASTE_DB_PATH)
        check(9, "自然短语表的键全是夜雀食堂官方标签；与 taste_bridge.gd 逐项一致（同目录存在时）",
              not nat_bad and not nd and compared, f"食物 {len(TasteBridgePy.NATURAL_FOOD)} / 酒水 {len(TasteBridgePy.NATURAL_DRINK)} 条" + (f"；{nat_bad}{nd}" if nat_bad or nd else "") + ("" if compared else "；同目录缺 taste_bridge.gd"))
        arch_bad = [(k, t) for k, v in tdb["archetype_defaults"].items() for t in v["likes_food"] + v["dislikes_food"] if t not in OFFICIAL_FOOD] + \
                   [(k, t) for k, v in tdb["archetype_defaults"].items() for t in v["likes_drinks"] if t not in OFFICIAL_DRINK]
        check(9, "原型兜底只用夜雀食堂官方标准标签（T1-1 修复终版）", not arch_bad, str(arch_bad) if arch_bad else f"{len(tdb['archetype_defaults'])} 个原型")
        # 末条是 PB 当前待注入的这次（skip_last 跳过）；往前依次是上一次（没用饮食）、上上次（用过）
        recs = [{"cid": "char_suika_th075", "taste_used": {}}, {"cid": "char_suika_th075"}, {"cid": "char_suika_th075"}]
        check(9, "饮食冷却：cooldown_visits=0 关闭冷却；=1 只看上一次；=2 看最近两次",
              taste_recent(recs, "char_suika_th075", 0) is False and taste_recent(recs, "char_suika_th075", 1) is False
              and taste_recent(recs, "char_suika_th075", 2) is True, "")
        sh = tb.shared("char_suika_th075", "char_yuugi_th11")
        check(9, "find_shared_tastes：两人共同的口味 + 酒水", isinstance(sh, list) and all(t in tb.get("char_yuugi_th11")["likes"] + tb.get("char_yuugi_th11")["drinks"] for t in sh), str(sh))
        td = STORE_DEFAULTS["taste"]
        tcard = next(c for c in events["cards"] if c["id"] in td["card_ids"])
        check(9, f"危机 / 情绪压制：异变 stage ≥ {td['suppress_stage']} 或负好感时饮食卡 ×{td['suppress_mult']}，其余卡不受影响",
              taste_suppress(tcard, 10.0, world_snapshot(incident=inc)) == td["suppress_mult"]
              and taste_suppress(tcard, -5.0, world_snapshot()) == td["suppress_mult"]
              and taste_suppress(tcard, 10.0, world_snapshot()) == 1.0
              and taste_suppress(events["cards"][0] if events["cards"][0]["id"] not in td["card_ids"] else events["cards"][1], -5.0, world_snapshot(incident=inc)) == 1.0, "")
    # 10. v1.2 UX：真实玩家行为流双画像（探索型 / 停留型）× 四种修补组合 × 三档
    flow_days = min(days, SIM_ENV.get("flow_days_max", 1000))
    flow = run_flow_suite(chars, events, flow_days, seed)
    res["flow_days"] = flow_days
    res["flow"] = flow
    flow_checks(flow, check)
    res["pass"] = all(ok for _, _, ok, _ in res["checks"])
    return res


def card_table(chars, events, preset="mid", scene="public"):
    people, hooks, plan = build_people(chars, preset)
    s = make_snapshot(people, hooks, scene, SIM_ENV["scene_eval_mins"])
    lines = []
    for slot_mins in (600, 900, 1260):
        s2 = dict(s, mins=slot_mins, total=5 * 1440 + slot_mins, time_slot=slot_of(slot_mins))
        pool = build_pool(s2, fresh_b(), events)
        by = {}
        for r in pool["rows"]:
            by[r["card"]["id"]] = by.get(r["card"]["id"], 0.0) + r["weight"]
        lines.append((slot_of(slot_mins), by, pool["active"]))
    out = []
    for c in events["cards"]:
        vals = [by.get(c["id"], 0.0) / act * 100.0 if act else 0.0 for _, by, act in lines]
        status = "正常"
        if max(vals) == 0:
            status = "本预设不可触发"
        elif max(vals) > SIM_ENV["warn_over_dominant_pct"]:
            status = "偏高频"
        elif c["when"].get("ids") and all(people.get(x, {}).get("known") for x in c["when"]["ids"]) and max(vals) < SIM_ENV["warn_ghost_egg_pct"]:
            status = "偏稀薄"
        out.append((c.get("title", ""), c["id"], vals, status))
    return [x[0] for x in lines], out


def fmt_report(res, meta):
    L = []
    L.append(f"# gensokyo-director v1.1 曲线拟合验收报告")
    L.append("")
    L.append(f"- 内容包：`{meta['events']}` + `{meta['chars']}`")
    L.append(f"- 模拟：{meta['days']} 日 × 30 回合，红线 15%，种子 {meta['seed']}，W_floor = **{ENGINE['W_FLOOR']:g}**，"
             f"idle_share = {meta['idle_share']:.2f}，stranger_cap = {meta['cap']:.2f}，ROAM ×{ENGINE['ROAM_MULT']:g}")
    L.append(f"- 结论：**{'全部 PASS' if res['pass'] else '存在 FAIL'}**（{sum(1 for c in res['checks'] if c[2])}/{len(res['checks'])}）")
    L.append("")
    names = {1: "日常节奏与呼吸感", 2: "场景安静度梯度", 3: "防硬塞底噪（W_floor）", 4: "关系与社交圈保真", 5: "roam_plan 顺路加权", 6: "开局破冰（仅公共区）", 7: "M2 偏远区软压权", 8: "M1 世界状态", 9: "M3 只读口味桥接"}
    for g in range(1, 10):
        L.append(f"## {g}. {names[g]}")
        L.append("")
        L.append("| 指标 | 实测 | 判定 |")
        L.append("|---|---|---|")
        for gg, n, ok, v in res["checks"]:
            if gg == g:
                L.append(f"| {n} | {v} | {'PASS' if ok else '**FAIL**'} |")
        L.append("")
    L.append("## 附：节奏明细（mid 预设，公共区，含 daily_roam_plan）")
    L.append("")
    L.append("| 档位 | 日均 | 0/1/2/3 次天占比 | 第1次 | 第2次 | 退场→下一位均值/最短 | 触发→触发均值 | 访客/场外 |")
    L.append("|---|---|---|---|---|---|---|---|")
    for p in ("low", "medium", "high"):
        d = res["day"][p]
        dist = "/".join(f"{d['dist'].get(k, 0):.1f}%" for k in range(d["cap"] + 1))
        L.append(f"| {p} | {d['avg']:.3f} | {dist} | {d['first']:.2f} | {d['second']:.2f} | "
                 f"{d['gap_after_release']:.2f} / {d['gap_min']} | {d['t2t']:.2f} | {d['picks']['visitor']}/{d['picks']['offstage']} |")
    L.append("")
    L.append("## 附：5 场景 × 3 预设（单抽有效触发率 / W_floor 轮空 / offstage 占比）")
    L.append("")
    L.append("| 场景 | early | mid | late |")
    L.append("|---|---|---|---|")
    for k, sc in SIM_ENV["scenes"].items():
        cells = []
        for p in ("early", "mid", "late"):
            e = res["presets"][p][k]
            cells.append(f"{e['rate']:.2f}% / {e['floor_pct']:.1f}% / {e['offstage_pct']:.1f}%")
        L.append(f"| {sc['label']} | " + " | ".join(cells) + " |")
    L.append("")
    L.append("## 附：访客关系构成（占访客权重）")
    L.append("")
    L.append("| 场景·预设 | 房主 | 伴侣 | close_to/同节点 | 其他熟人 | 生面孔 |")
    L.append("|---|---|---|---|---|---|")
    for k in SIM_ENV["scenes"]:
        for p in ("early", "mid", "late"):
            e = res["presets"][p][k]
            L.append(f"| {k}·{p} | {e['v_owner']:.1f}% | {e['v_lover']:.1f}% | {e['v_circle']:.1f}% | {e['v_known']:.1f}% | {e['v_stranger']:.1f}% |")
    L.append("")
    return "\n".join(L)


# ==============================================================================
# 第七部分：与 director_engine.gd 常量同步比对
# ==============================================================================
def parse_engine(path):
    src = open(path, encoding="utf-8").read()
    out = {}
    for key in ("NEW_DAY_IDLE", "CHAR_COOLDOWN", "DELTA", "STREAK_DECAY", "ROAM_MULT", "W_FLOOR", "EARLY_KNOWN_THRESHOLD", "EARLY_STRANGER_BONUS"):
        m = re.search(rf"^const {key} := ([0-9.]+)", src, re.M)
        out[key] = float(m.group(1)) if m else None
    m = re.search(r'^const DEFAULT_GENDER := "([a-z]+)"', src, re.M)
    out["DEFAULT_GENDER"] = m.group(1) if m else None
    m = re.search(r"^const PACE := (\{.*?\})\s*$", src, re.M)
    out["PACE"] = json.loads(m.group(1)) if m else None
    m = re.search(r"^const SCENES := (\{.*?^\})", src, re.M | re.S)
    out["SCENES"] = json.loads(m.group(1)) if m else None
    m = re.search(r"^const GATE_MULT := (\{.*?\})\s*$", src, re.M)
    out["GATE_MULT"] = json.loads(m.group(1)) if m else None
    m = re.search(r"^const TIME_SLOTS := (\[.*?\])", src, re.M)
    out["TIME_SLOTS"] = json.loads(m.group(1)) if m else None
    return out


# ==============================================================================
# v1.2 Phase 1B：world.gd / GensokyoDirector / taste_bridge.gd 只读逻辑的 Python 镜像（逐行对应，供第 8、9 组指标与自测）
# 宿主用 FakeNode 代替：get(属性) / has_method / call(方法, *参数)，与 Godot Object 的三种用法对齐。
# ==============================================================================
class FakeScript:
    """Godot Script 替身：get_script_constant_map() / get_base_script()。"""
    def __init__(self, consts=None, base=None):
        self.consts = consts or {}
        self.base = base

    def get_script_constant_map(self):
        return dict(self.consts)

    def get_base_script(self):
        return self.base


class FakeNode:
    def __init__(self, props=None, methods=None, script=None):
        self.props = props or {}
        self.methods = methods or {}
        self.script = script

    def get_script(self):
        return self.script

    def get(self, name):
        return self.props.get(name)

    def has_method(self, name):
        return name in self.methods

    def call(self, name, *args):
        return self.methods[name](*args)


def _str_list(v):
    out = []
    if isinstance(v, (list, tuple)):
        for x in v:
            if isinstance(x, str) and x and x not in out:
                out.append(x)
    return out


def _seasons_table(gs):
    """镜像 world.gd::_seasons_table：先读属性，再沿 get_base_script() 查常量表（最多 8 层）。"""
    if gs is None:
        return None
    t = gs.get("SEASONS")
    if isinstance(t, (list, tuple)):
        return t
    sc, guard = gs.get_script(), 0
    while sc is not None and guard < 8:
        consts = sc.get_script_constant_map()
        if "SEASONS" in consts:
            return consts["SEASONS"]
        sc, guard = sc.get_base_script(), guard + 1
    return None


def season_of(gs, day):
    table = _seasons_table(gs)
    if not isinstance(table, (list, tuple)) or len(table) != 4:
        return ""
    v = table[(max(day, 1) - 1) // 30 % 4]
    return v if isinstance(v, str) else ""


def incident_of(gs, day):
    out = {"available": False, "active": False, "id": "", "stage": 0, "culprit_id": "", "faction_chars": [],
           "raider_ids": [], "related_nodes": [], "start_day": day, "age_days": 0}
    if gs is None or not all(gs.has_method(m) for m in ("is_incident_active", "get_incident_stage", "get_incident_data")):
        return out
    out["available"] = True
    if gs.call("is_incident_active") is not True:
        return out
    data = gs.call("get_incident_data")
    cur = data.get("current") if isinstance(data, dict) else None
    if not isinstance(cur, dict) or not cur:
        return out
    stage = gs.call("get_incident_stage")
    nodes = []
    for clue in cur.get("clues") or []:
        node = clue.get("node") if isinstance(clue, dict) else None
        if isinstance(node, str) and node and node not in nodes:
            nodes.append(node)
    cn = cur.get("culprit_node")
    if isinstance(cn, str) and cn and cn not in nodes:
        nodes.append(cn)
    out.update({"active": True, "id": cur["id"] if isinstance(cur.get("id"), str) else "",
                "stage": max(0, min(3, int(stage))) if is_finite(stage) else 0,
                "culprit_id": cur["culprit_id"] if is_ident(cur.get("culprit_id")) else "",
                "faction_chars": _str_list(cur.get("faction_chars")), "raider_ids": _str_list(cur.get("raider_ids")),
                "related_nodes": nodes, "start_day": int(cur["start_day"]) if is_finite(cur.get("start_day")) else day})
    out["age_days"] = max(0, day - out["start_day"])
    return out


def rumors_of(sm):
    out, seen = [], set()
    raw = sm.get("active_rumors") if sm is not None else None
    if not isinstance(raw, list):
        return out
    for r in raw:
        if not isinstance(r, dict):
            continue
        topic, day = r.get("topic"), r.get("day")
        if not isinstance(topic, str) or not topic.strip() or not is_finite(day):
            continue
        clean = topic.strip()
        source = r["source"].strip() if isinstance(r.get("source"), str) else ""
        key = "%d|%s|%s" % (int(day), source, clean)
        if key in seen:
            continue
        seen.add(key)
        holders = []
        held = r.get("holders")
        if isinstance(held, dict):
            holders = [c for c, v in held.items() if is_ident(c) and is_finite(v) and float(v) > 0.0]
        for c in _str_list(r.get("discussed_by")):
            if is_ident(c) and c not in holders:
                holders.append(c)
        out.append({"key": key, "topic": clean, "day": int(day), "holders": holders})
    out.sort(key=lambda r: (-r["day"], r["key"]))
    return out


def _pending_date(row, day):
    if not isinstance(row, dict) or row.get("is_player_date") is not True:
        return False
    if row.get("met_player", False) is True or row.get("stood_up_settled", False) is True or row.get("concluded", False) is True:
        return False
    t = row.get("target_day")
    return not is_finite(t) or int(t) == day


def availability(gs, sm, cids, day, mins, node, guard):
    blocked = {}
    sick = sm.get("sick_npcs") if sm is not None else None
    for cid in cids:
        if not is_ident(cid):
            continue
        if (sm is not None and sm.has_method("is_char_sick") and sm.call("is_char_sick", cid) is True) or \
                (isinstance(sick, dict) and is_finite(sick.get(cid)) and int(sick[cid]) > 0):
            blocked[cid] = "sick"
        elif gs is not None and gs.has_method("is_recently_departed") and gs.call("is_recently_departed", cid) is True:
            blocked[cid] = "departed"
    if sm is not None:
        for cid in _str_list(sm.get("grudge_npcs")):
            if is_ident(cid) and cid not in blocked:
                blocked[cid] = "grudge"
    duel = gs.get("danmaku_state") if gs is not None else None
    if isinstance(duel, dict) and duel.get("active") is True and is_ident(duel.get("opponent_id")):
        blocked[duel["opponent_id"]] = "danmaku"
    window = False
    plan = sm.get("daily_roam_plan") if sm is not None else None
    if isinstance(plan, dict):
        for cid, rows in plan.items():
            if not is_ident(cid) or not isinstance(rows, list):
                continue
            for row in rows:
                if not _pending_date(row, day):
                    continue
                st, en = row.get("start"), row.get("end")
                timed = is_finite(st) and is_finite(en)
                if timed and mins >= int(en):
                    continue
                if not timed or mins >= int(st) - guard:
                    blocked[cid] = "player_date"
                if isinstance(row.get("node"), str) and row["node"] == node and (not timed or int(st) <= mins):
                    window = True
    return {"blocked": blocked, "date_window": window}


def date_promise(gs, sm, cid, day, mins):
    plan = sm.get("daily_roam_plan") if sm is not None else None
    rows = plan.get(cid) if isinstance(plan, dict) else None
    if not isinstance(rows, list):
        return ""
    for row in rows:
        if not _pending_date(row, day) or not isinstance(row.get("node"), str) or not row["node"]:
            continue
        st, en = row.get("start"), row.get("end")
        if is_finite(en) and mins >= int(en):
            continue
        place = row["node"]
        if gs is not None and gs.has_method("get_location_display_name"):
            shown = gs.call("get_location_display_name", row["node"])
            if isinstance(shown, str) and shown.strip():
                place = shown.strip()
        if is_finite(st):
            return "今天%02d:%02d在%s与玩家有约" % (int(st) // 60 % 24, int(st) % 60, place[:16])
        return "今天在%s与玩家有约" % place[:16]
    return ""


def active_rumors(records, day, sm, cfg=None):
    """镜像 GensokyoDirector._active_rumors；records 为账本记录列表（rumor_used.tag 为组合键哈希的替身：这里直接存 key）。"""
    cfg = cfg or STORE_DEFAULTS["world"]
    out = []
    for r in rumors_of(sm):
        if len(out) >= int(cfg["rumor_top_n"]):
            break
        uses = sum(1 for x in records if (x.get("rumor_used") or {}).get("tag") == r["key"])
        if day - r["day"] > int(cfg["rumor_max_age_days"]) or uses >= int(cfg["rumor_max_uses"]):
            continue
        out.append(r)
    return out


def remote_context(incident, regions=None, cfg=None):
    """镜像 GensokyoDirector._remote_context。"""
    cfg = cfg or STORE_DEFAULTS["world"]
    regions = regions if regions is not None else STORE_DEFAULTS["remote"]["regions"]
    if incident.get("active") is not True:
        return {"crisis": 1.0, "incident_active": False, "related_clusters": []}
    clusters = []
    for n in incident.get("related_nodes", []):
        c = regions.get(n, "")
        if c and c not in clusters:
            clusters.append(c)
    table = cfg.get("crisis_by_stage") or []
    crisis = float(table[max(0, min(len(table) - 1, int(incident.get("stage", 0))))]) if table else 1.0
    return {"crisis": crisis, "incident_active": True, "related_clusters": clusters}


def hook_text(text):
    """镜像 GensokyoDirector._hook_text / notes._complete：句末无标点则补「。」。"""
    stripped = text.rstrip("”’」』）)")
    return text if (stripped[-1:] in "。！？!?；;.…") else text + "。"


def taste_recent(records, cid, visits, skip_last=True):
    """镜像 store.gd::taste_recent。"""
    if visits <= 0:
        return False
    seen = 0
    for r in reversed(records[:len(records) - (1 if skip_last else 0)]):
        if r.get("cid") == cid:
            if "taste_used" in r:
                return True
            seen += 1
            if seen >= visits:
                break
    return False


def first_sentence(text):
    cut = len(text)
    for mark in "。！？!?":
        i = text.find(mark)
        if i >= 0:
            cut = min(cut, i + 1)
    return text[:cut].strip()


def world_hook(rumors, cid, incident, day, cfg=None):
    """镜像 GensokyoDirector._world_hook（哈希用 key 字符串替身）。"""
    cfg = cfg or STORE_DEFAULTS["world"]
    limit = int(cfg["hook_max"])
    if limit <= 0:
        return {}
    prefix = cfg.get("rumor_prefix", "")
    for r in [r for r in rumors if cid in r["holders"]]:
        t = hook_text(prefix + first_sentence(r["topic"]))
        if len(t) <= limit:
            return {"text": t, "tag": r["key"]}
    lines = cfg.get("incident_hooks") or []
    if incident.get("active") and int(incident.get("stage", 0)) >= 1 and lines:
        return {"text": hook_text(lines[0])}
    for r in rumors:
        t = hook_text(prefix + first_sentence(r["topic"]))
        if len(t) <= limit:
            return {"text": t, "tag": r["key"]}
    return {}


class TasteBridgePy:
    """镜像 taste_bridge.gd：原型 ← 内置库 ← 外部 card_tastes.json（只读 likes / dislikes / drinks）。"""
    FIELDS = {"likes": "likes_food", "dislikes": "dislikes_food", "drinks": "likes_drinks"}
    META = ["流行喜爱", "流行厌恶"]
    # v1.2 UX（P2）：与 taste_bridge.gd NATURAL_FOOD / NATURAL_DRINK 逐项一致（--taste-db 同目录有 taste_bridge.gd 时自动比对）
    NATURAL_FOOD = json.loads(r'''{"甜": "甜口的点心", "家常": "家常小菜", "和风": "和风吃食", "小巧": "小巧的茶点", "肉": "肉菜", "清淡": "清淡的吃食", "高级": "精致的料理", "下酒": "下酒小菜", "西式": "西式点心", "凉爽": "清凉的吃食", "重油": "油香浓的吃食", "山珍": "山珍野味", "烧烤": "烤串烧物", "素": "素食", "水产": "河鲜", "果味": "带果香的点心", "特产": "当地特产", "咸": "咸口的吃食", "辣": "辣口的吃食", "中华": "中华料理", "鲜": "鲜味足的吃食", "汤羹": "热汤", "灼热": "热乎乎的吃食", "菌类": "山里的菌菇", "酸": "酸口的吃食"}''')
    NATURAL_DRINK = json.loads(r'''{"无酒精": "不带酒的清饮", "低酒精": "淡酒", "中酒精": "不烈不淡的酒", "高酒精": "烈酒", "可加冰": "冰镇的饮子", "可加热": "温热的饮子", "烧酒": "烧酒", "清酒": "清酒", "鸡尾酒": "调酒", "西洋酒": "洋酒", "利口酒": "甜口的利口酒", "啤酒": "啤酒", "水果": "带果味的饮子", "甘": "甘甜口的饮子", "辛": "口感偏辛的饮子", "苦": "微苦的饮子", "气泡": "带气泡的饮子", "提神": "提神的饮子"}''')

    def __init__(self, db):
        self.db = db
        self.mode, self.mapped, self.skipped = "fallback_only", 0, 0
        self.not_in_roster = self.unmatched = self.invalid = 0
        self.profiles, self.tags = {}, {}

    @staticmethod
    def _strings(v):
        out = []
        if isinstance(v, list):
            for x in v:
                if isinstance(x, str) and x.strip() and x.strip() not in out:
                    out.append(x.strip())
        return out

    def _arch(self, tags):
        t = self.db["archetype_defaults"]
        for x in tags:
            if x in t:
                return t[x]
        return t.get("default", {})

    def _layer(self, layer, source):
        out = {"source": source}
        for f, k in self.FIELDS.items():
            out[f] = self._strings(layer.get(k))
        return out

    def refresh(self, characters, rules, external=None):
        self.profiles, self.tags = {}, {}
        ov = rules.get("characters", {})
        for cid, card in characters.items():
            ex = ov.get(cid)
            self.tags[cid] = list(ex["tags"]) if isinstance(ex, dict) and isinstance(ex.get("tags"), list) else list(card.get("tags", []))
        for cid, prof in self.db["profiles"].items():
            merged = self._layer(self._arch(self.tags.get(cid, [])), "archetype")
            own = self._layer(prof, "fallback")
            for f in self.FIELDS:
                if own[f]:
                    merged[f] = own[f]
            merged["source"] = "fallback"
            self.profiles[cid] = merged
        self.mode, self.mapped, self.skipped = "fallback_only", 0, 0
        self.not_in_roster = self.unmatched = self.invalid = 0
        chars = external.get("chars") if isinstance(external, dict) else None
        if isinstance(chars, dict):
            names = {card.get("name", cid): cid for cid, card in characters.items()}
            alias = self.db["id_alias_map"]
            for key, entry in chars.items():
                cid = alias.get(key, names.get(key, "")) if isinstance(key, str) else ""
                if not cid:
                    self.skipped += 1
                    self.unmatched += 1
                    continue
                if cid not in characters:
                    self.skipped += 1
                    self.not_in_roster += 1
                    continue
                if not isinstance(entry, dict):
                    self.skipped += 1
                    self.invalid += 1
                    continue
                base = self.profiles.get(cid, self._layer(self._arch(self.tags.get(cid, [])), "archetype"))
                used = False
                for f in self.FIELDS:
                    v = self._strings(entry.get(f))
                    if v:
                        base[f] = v
                        used = True
                if used:
                    base["source"] = "external"
                    self.profiles[cid] = base
                    self.mapped += 1
                else:
                    self.skipped += 1
                    self.invalid += 1
            if self.mapped > 0:
                self.mode = "connected"

    def get(self, cid):
        return json.loads(json.dumps(self.profiles[cid])) if cid in self.profiles else self._layer(self._arch(self.tags.get(cid, [])), "archetype")

    @classmethod
    def phrase(cls, tag, drink):
        return (cls.NATURAL_DRINK if drink else cls.NATURAL_FOOD).get(tag, "")

    def pick(self, cid, slot, index=0):
        """index 代替 GDScript 的 hash 取模（Python 的 str hash 与 Godot 不同，只比对候选集合与过滤规则）。"""
        p = self.get(cid)
        for f in (["drinks", "likes"] if slot in ("evening", "night") else ["likes", "drinks"]):
            drink = f == "drinks"
            tags = [t for t in p.get(f, []) if t not in self.META and self.phrase(t, drink)]
            if tags:
                tag = tags[index % len(tags)]
                return {"kind": "drink" if drink else "food", "tag": tag, "phrase": self.phrase(tag, drink)}
        return {}

    def candidates(self, cid, slot):
        p = self.get(cid)
        for f in (["drinks", "likes"] if slot in ("evening", "night") else ["likes", "drinks"]):
            tags = [t for t in p.get(f, []) if t not in self.META and self.phrase(t, f == "drinks")]
            if tags:
                return f, tags
        return "", []

    def shared(self, a, b):
        pa, pb = self.get(a), self.get(b)
        out = []
        for f in ("likes", "drinks"):
            for t in pa.get(f, []):
                if t in pb.get(f, []) and t not in out and t not in self.META:
                    out.append(t)
        return out


def natural_sync(taste_db_path):
    """taste_fallback_db.gd 同目录的 taste_bridge.gd 存在时，比对两张自然短语表。返回 (已比对, 差异列表)。"""
    path = os.path.join(os.path.dirname(taste_db_path), "taste_bridge.gd")
    if not os.path.exists(path):
        return False, []
    src = open(path, encoding="utf-8").read()
    diffs = []
    for name, mine in (("NATURAL_FOOD", TasteBridgePy.NATURAL_FOOD), ("NATURAL_DRINK", TasteBridgePy.NATURAL_DRINK)):
        m = re.search(rf"^const {name} := (\{{.*?\}})\s*$", src, re.M)
        got = json.loads(m.group(1)) if m else None
        if got != mine:
            diffs.append(f"{name}: taste_bridge.gd {got!r} ≠ 模拟器")
    return True, diffs


def _defaults_json(path, name):
    """优先读同目录 defaults/<name>.json（v1.5 Wave 0 外置静态表）；不存在返回 None。"""
    p = os.path.join(os.path.dirname(path), "defaults", name)
    if not os.path.exists(p):
        return None
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def load_taste_gd(path):
    external = _defaults_json(path, "taste_fallback_db.json")
    if external is not None:
        return external
    src = open(path, encoding="utf-8").read()
    m = re.search(r"^const DB := (\{.*?^\})", src, re.M | re.S)
    return json.loads(m.group(1)) if m else None



def store_sync(path):
    src = open(path, encoding="utf-8").read()
    m = re.search(r"^const _OPTION_DEFAULTS_STATIC := (\{.*?^\})", src, re.M | re.S)
    if not m:
        m = re.search(r"^const OPTION_DEFAULTS := (\{.*?^\})", src, re.M | re.S)
    if not m:
        return ["store.gd 中找不到 OPTION_DEFAULTS 字面量"]
    got = json.loads(m.group(1))
    nodes = _defaults_json(path, "node_overrides.json")
    if nodes is not None:
        got["nodes"] = nodes
    # STORE_DEFAULTS 只是被模拟器消费的键子集镜像，逐项比对而不要求整体相等。
    bad = [k for k in STORE_DEFAULTS if got.get(k) != STORE_DEFAULTS[k]]
    return [] if not bad else [f"OPTION_DEFAULTS 键不一致：{bad}"]


def engine_sync(path):
    got = parse_engine(path)
    diffs = []
    for k, v in ENGINE.items():
        g = got.get(k)
        same = (abs(float(g) - float(v)) < 1e-12) if isinstance(v, (int, float)) and g is not None else g == v
        if not same:
            diffs.append(f"{k}: 引擎 {g!r} ≠ 模拟器 {v!r}")
    if got.get("TIME_SLOTS") != TIME_SLOTS:
        diffs.append(f"TIME_SLOTS: 引擎 {got.get('TIME_SLOTS')!r} ≠ 模拟器 {TIME_SLOTS!r}")
    return diffs


# ==============================================================================
# 第八部分：内置自测
# ==============================================================================
def selftest(chars, events, ev_doc):
    fails = []

    def t(name, ok):
        if not ok:
            fails.append(name)
        print(f"  [{'OK' if ok else 'FAIL'}] {name}")

    # 快/慢路径逐位等价（随机冷却、连庄、时段、roam、5 场景、3 预设）
    rng = random.Random(99)
    worst = 0.0
    n = 0
    for preset in ("early", "mid", "late"):
        people, hooks, plan = build_people(chars, preset)
        for scene in SIM_ENV["scenes"]:
            present = ["char_cirno_th06"] if "bath" in scene and rng.random() < 0.5 else []
            fp = FastPool(make_snapshot(people, hooks, scene, 0, plan, present), events)
            for _ in range(25):
                mins = rng.randint(400, 1400)
                s = make_snapshot(people, hooks, scene, mins, plan, present)
                b = fresh_b()
                for cid in rng.sample(sorted(people), 12):
                    b["char_until"][cid] = s["total"] + rng.randint(-600, 300)
                for c in rng.sample(events["cards"], min(5, len(events["cards"]))):
                    b["card_until"][c["id"]] = s["total"] + rng.randint(-200, 400)
                b["recent_cast"] = [rng.choice(sorted(people)) for _ in range(10)]
                slow = build_pool(s, b, events)
                fast = fp.build(s["total"], s["time_slot"], b, s["roaming_here"], excluded=set(present), roam_else=s.get("roaming_elsewhere"), resting=s.get("resting_elsewhere"))
                ks = sorted((r["card"]["id"], r["cid"], r["weight"]) for r in slow["rows"])
                kf = sorted((r["card"]["id"], r["cid"], r["weight"]) for r in fast["rows"])
                if [x[:2] for x in ks] != [x[:2] for x in kf]:
                    worst = float("inf")
                else:
                    worst = max([worst] + [abs(a[2] - b_[2]) for a, b_ in zip(ks, kf)] + [abs(slow["active"] - fast["active"])])
                n += 1
    t(f"快速路径与权威路径逐项一致（{n} 组随机状态，最大误差 {worst:.2e}）", worst < 1e-9)

    people, hooks, plan = build_people(chars, "mid")
    # enabled=false 硬排除
    dis = [c for c, p in people.items() if not p["enabled"]]
    if dis:
        s = make_snapshot(people, hooks, "public", 600)
        pool = build_pool(s, fresh_b(), events)
        t(f"enabled=false 角色硬排除（{', '.join(dis)}）", not any(r["cid"] in dis for r in pool["rows"]))
    # time_slots
    s_night = make_snapshot(people, hooks, "public", 1300)
    pool = build_pool(s_night, fresh_b(), events)
    bad = [r["card"]["id"] for r in pool["rows"] if not card_slots_ok(r["card"], "night")]
    t("night 时段不出现限定 morning~evening 的卡", not bad and s_night["time_slot"] == "night")
    # roaming_here float 兼容 + 边界
    plan2 = [{"cid": "a", "node": "n", "start": 600.0, "end": 660.0, "extra": 1}, {"cid": "b", "node": "x", "start": 0, "end": 1440}]
    t("roaming_here：float 分钟兼容、start 含、end 不含、忽略其他键",
      roaming_here(plan2, "n", 600) == {"a": True} and roaming_here(plan2, "n", 659) == {"a": True}
      and roaming_here(plan2, "n", 660) == {} and roaming_here({"a": [{"node": "n", "start": 1, "end": 2}]}, "n", 1) == {"a": True}
      and roaming_here(None, "n", 5) == {} and roaming_here([{"cid": "a", "node": "n", "start": "x", "end": 9}], "n", 5) == {})
    # idle_next / pace_block
    t("idle_next：idle+1 / triggered 归零 / new_day 解封至 NEW_DAY_IDLE / visitor,redline 不变",
      idle_next(3, "idle") == 4 and idle_next(3, "triggered") == 0 and idle_next(3, "new_day") == ENGINE["NEW_DAY_IDLE"]
      and idle_next(3, "visitor") == 3 and idle_next(3, "redline") == 3 and idle_next(3, "???") == 3)
    t("pace_block：medium 需 5 空闲回合、日上限 2",
      pace_block(4, 0, "medium") == "cooldown" and pace_block(5, 1, "medium") == "" and pace_block(5, 2, "medium") == "daily_limit"
      and pace_block(7, 0, "low") == "cooldown" and pace_block(3, 2, "high") == "" and pace_block(9, 0, "bogus") == "")
    # 洗浴同性过滤
    s = make_snapshot(people, hooks, "public_bath", 600, present=["char_cirno_th06"])
    pool = build_pool(s, fresh_b(), events)
    t("大众浴池：在场女 NPC → 霖之助被过滤", not any(r["cid"] == "char_rinnosuke_th06" for r in pool["rows"]))
    s = make_snapshot(people, hooks, "public_bath", 600, present=["char_rinnosuke_th06"])
    pool = build_pool(s, fresh_b(), events)
    t("大众浴池：在场仅男 NPC → 女性访客全部过滤（只剩场外动静）", all(r["group"] == "offstage" for r in pool["rows"]))
    s = make_snapshot(people, hooks, "public_bath", 600, present=[])
    pool = build_pool(s, fresh_b(), events)
    t("大众浴池：场上只有主角 → 不设限（霖之助在池）", any(r["cid"] == "char_rinnosuke_th06" for r in pool["rows"]))
    s = dict(make_snapshot(people, hooks, "public", 600, present=["char_cirno_th06"]), bath_same_gender=False)
    pool = build_pool(s, fresh_b(), events)
    t("非洗浴场景不做性别过滤", any(r["cid"] == "char_rinnosuke_th06" for r in pool["rows"]))
    # 场景回退
    s = dict(make_snapshot(people, hooks, "public", 600), scene_type="garbage")
    t("未知 scene_type 安全回退 public", scene_of(s) == "public")
    # force：跳过外门与空签
    s = make_snapshot(people, hooks, "private_bath", 600)
    pool = build_pool(s, fresh_b(), events)
    r2 = random.Random(1)
    t("force=true 跳过外门与空签（1000 次全部出签）", all("pick" in draw(pool, r2, force=True) for _ in range(1000)))
    r3 = random.Random(2)
    hits = sum(1 for _ in range(100000) if "pick" in draw(pool, r3))
    exp = pool["p_roll"] * pool["active"] / (pool["active"] + pool["floor"])
    t(f"外门×空签 蒙特卡洛与解析一致（{hits / 1000:.2f}% vs {exp * 100:.2f}%）", abs(hits / 100000 - exp) < 0.004)
    t("idle_share=1 → idle_only 直接留白", build_pool(s, fresh_b(), dict(events, pool=dict(events["pool"], idle_share=1.0)))["idle_only"])
    # 他人私室：circle = 仅房主双向 close_to（v1.3 收口）
    s = make_snapshot(people, hooks, "other_private", 600)
    circ = owner_circle(s, "other_private")
    owner = "char_reimu_th06"
    exp_c = {c for c, p in people.items() if c != owner and c in (people.get(owner, {}).get("close_to") or [])
             and owner in (p.get("close_to") or [])}
    t(f"房主社交圈 = 仅房主双向 close_to（{len(circ)} 人）", circ == exp_c)
    # v1.3 返工：immersion.enabled 总开关、空 sub_spot 歇息、pending_power_tier
    # 合成一名 T5 外地人，避免公有 37 人基线里没有 T5 时测试自失效。
    cid_night = "char_probe_night"
    night_p = {"name": "探针夜行客", "enabled": True, "gender": "female", "close_to": [],
               "bind_node": "human_village", "power_tier": 5, "is_lover": False, "known": False,
               "affection": 0, "memos": 0, "deep": 0, "tags": [], "agenda": [], "trait_mult": 1.0}
    people_night = dict(people, **{cid_night: night_p})
    s_night_on = dict(make_snapshot(people_night, hooks, "public", 1300), location="eientei",
                      roaming_here={}, roaming_elsewhere={}, resting_elsewhere={})
    s_off = dict(make_snapshot(people_night, hooks, "public", 600),
                 immersion=dict(STORE_DEFAULTS["immersion"], enabled=False))
    probe_card = copy.deepcopy(events["cards"][0])
    probe_card.update({"id": "probe_night", "type": "visitor_arrival", "encounter": "purposeful",
                       "when": {}, "time_slots": [], "weight_modifiers": [], "appointment": False,
                       "base_weight": 10.0, "salience": 10})
    ev_probe = {"pool": dict(events["pool"]), "cards": [probe_card]}
    on_rows = build_pool(s_night_on, fresh_b(), ev_probe)["rows"]
    off_rows = build_pool(dict(s_night_on, immersion=dict(STORE_DEFAULTS["immersion"], enabled=False)),
                          fresh_b(), ev_probe)["rows"]
    t("immersion.enabled=false：夜间 T5 不再判 night_blocked",
      night_blocked(s_night_on, night_p, 5) is True
      and night_blocked(s_off, night_p, 5) is False)
    t("immersion.enabled=false：夜间 T5 可进池；开启时被拦",
      not any(r["cid"] == cid_night for r in on_rows)
      and any(r["cid"] == cid_night for r in off_rows))
    t("immersion.enabled=false：忽略 resting_elsewhere 但仍认 roaming_elsewhere",
      presence_of(cid_night, night_p, dict(s_off, resting_elsewhere={cid_night: True})) == "local"
      and presence_of(cid_night, night_p, dict(s_off, roaming_elsewhere={cid_night: True})) == "scheduled_elsewhere")
    node_off = node_profile(dict(s_off, location="eientei"), "eientei")
    outdoor_card = dict(probe_card, when={"outdoor_only": True})
    s_indoor_off = dict(s_off, location="eientei", indoor_state="indoor")
    s_indoor_on = dict(s_night_on, location="eientei", indoor_state="indoor")
    gate_on, _, _ = encounter_gate(outdoor_card, cid_night, night_p, s_indoor_on, node_off)
    gate, pres, mult = encounter_gate(outdoor_card, cid_night, night_p, s_indoor_off, node_off)
    t("immersion.enabled=false：跳过 outdoor_only 与 secluded traveler 门控",
      gate_on == "outdoor_only" and gate == "" and pres == "local" and mult == 1.0)
    rm_empty = roaming_maps([{"cid": "x", "node": "human_village", "sub_spot": "", "reason": "在客房歇息",
                              "start": 0, "end": 1440, "target_day": 5}], "human_village", 600, 5, "")
    t("空 sub_spot + 歇息原因归 resting_elsewhere（不再给 roaming_here ×2.0）",
      "x" in rm_empty["resting_elsewhere"] and "x" not in rm_empty["roaming_here"])
    t("pending_power_tier=3 生效且越界钳到 5",
      char_tier_of({"power_tier": None}, dict(s_off, immersion=dict(STORE_DEFAULTS["immersion"], pending_power_tier=3))) == 3
      and char_tier_of({"power_tier": None}, dict(s_off, immersion=dict(STORE_DEFAULTS["immersion"], pending_power_tier=9))) == 5)
    # 坏卡隔离
    doc = copy.deepcopy(ev_doc)
    doc["cards"].insert(3, dict(copy.deepcopy(doc["cards"][0]), id="bad_unknown_key", mystery_field=1))
    doc["cards"].append({"id": "bad_slot", "director_note": "{char_name}带着一件具体物件来请玩家帮忙。", "time_slots": ["dawn"]})
    doc["cards"].append({"id": "bad_embed", "director_note": "{char_name}正忙着{agenda}的时候顺路来请玩家看一件具体东西。"})
    fatal, cerr, _, _, cards, bad_ids = validate_and_resolve_events(doc, set(chars))
    t(f"坏卡隔离：其余 {len(ev_doc['cards'])} 张好卡照常加载，精准报出 {bad_ids}",
      not fatal and len(cards) == len(ev_doc["cards"]) and set(bad_ids) == {"bad_unknown_key", "bad_slot", "bad_embed"})
    # 残句检测
    errs = []
    check_note("{char_name}来了，{agenda}。", "visitor_arrival", "x", errs, [], False)
    t("残句检测：逗号后硬嵌占位符被识别", any("硬嵌" in e or "残句" in e for e in errs))
    errs = []
    check_note("{char_name}带着一件具体物件来请玩家帮忙。{agenda}{last_memo}", "visitor_arrival", "y", errs, [], True)
    t("残句检测：句末独立占位符不误报", not errs)
    # 650 预算越界检测
    errs = []
    check_note("{char_name}带着一件具体物件来请玩家帮忙。" + "很" * 600, "visitor_arrival", "z", errs, [], True)
    t("650 字预算越界被识别", any("650" in e for e in errs))
    # 生面孔封顶连续性（熟人全冷却时以 W_floor 为参照）
    people_e, hooks_e, _ = build_people(chars, "early")
    e = empty_pool_test(people_e, hooks_e, events, "other_private")
    t("熟人全冷却时生面孔总权 ≤ stranger_cap × W_floor", e["scale"] <= 1.0 and e["stranger_pct"] < 2.0)
    # 开局破冰
    pe = {"a": {"known": True}, "b": {"known": True}, "c": {"known": False}, "d": {"known": True, "enabled": False}}
    t("early_bonus：只数 known 且 enabled，线性衰减，仅 public",
      abs(early_bonus(pe, "public") - ENGINE["EARLY_STRANGER_BONUS"] * (1 - 2 / ENGINE["EARLY_KNOWN_THRESHOLD"])) < 1e-12
      and all(early_bonus(pe, k) == 0.0 for k in ("other_private", "home_bedroom", "public_bath", "private_bath", "garbage"))
      and early_bonus({str(i): {"known": True} for i in range(12)}, "public") == 0.0
      and early_bonus({str(i): {"known": True} for i in range(40)}, "public") == 0.0
      and abs(early_bonus({}, "public") - ENGINE["EARLY_STRANGER_BONUS"]) < 1e-12)
    people_e, hooks_e, _ = build_people(chars, "early")
    pool_e = build_pool(make_snapshot(people_e, hooks_e, "public", 600), fresh_b(), events)
    ref = max(pool_e["known"], pool_e["floor"])
    lim = (events["pool"]["stranger_cap"] + pool_e["early_bonus"]) * ref
    sw = sum(r["pre_scene"] for r in pool_e["rows"] if r["group"] == "stranger")
    t(f"early 公共区生面孔总权 ≤ (cap+加成)×max(熟人, W_floor)（{sw:.2f} ≤ {lim:.2f}）", sw <= lim + 1e-9 and pool_e["early_bonus"] > 0)
    # ---------- v1.2 UX 自测 ----------
    gm = ENGINE["GATE_MULT"]
    t(f"P1-1 分档外门：low {gm['low']:g} < medium {gm['medium']:g} < high {gm['high']:g}；未知档位 / 非字符串按 1.0；结果钳到 [0, 1]",
      gm["low"] < gm["medium"] < gm["high"] and gate_mult("bogus") == 1.0 and gate_mult(None) == 1.0
      and roll_chance(0.0, 1.0, 5.0) == 1.0 and roll_chance(0.5, 1.0, -1.0) == 0.0
      and abs(roll_chance(0.67, 1.0, gm["high"]) - 0.33 * gm["high"]) < 1e-12)
    pm, hm_, plm = build_people(chars, "mid")
    worst = 0.0
    for freq in ("low", "medium", "high", ""):
        s_f = dict(make_snapshot(pm, hm_, "public", 600, plm), frequency=freq)
        slow = build_pool(s_f, fresh_b(), events)
        fast = FastPool(make_snapshot(pm, hm_, "public", 0), events).build(s_f["total"], s_f["time_slot"], fresh_b(), s_f["roaming_here"], frequency=freq, roam_else=s_f.get("roaming_elsewhere"), resting=s_f.get("resting_elsewhere"))
        worst = max(worst, abs(slow["p_roll"] - fast["p_roll"]), abs(slow["total"] - fast["total"]))
    t(f"P1-1 快速路径与权威路径的分档 p_roll 一致（最大误差 {worst:.1e}）", worst < 1e-9)
    # P0-2 撤销记账：Store 账本 Python 镜像（只镜像 _rebuild / today / idle_count(idle_base 分支) / void_pending）
    def _rebuild(s):
        recent, cards_, people_, remote_until = [], {}, {}, -1
        for r in s["records"]:
            if "remote_until" in r:
                remote_until = max(remote_until, int(r["remote_until"]))
            cards_[r["card"]] = max(cards_.get(r["card"], 0), int(r.get("card_until", r["total_mins"])))
            if r["cid"] != "":
                people_[r["cid"]] = max(people_.get(r["cid"], 0), int(r.get("char_until", r["total_mins"])))
                recent.append(r["cid"])
                recent = recent[-10:]
        s.update(recent_cast=recent, card_until=cards_, char_until=people_, remote_until=remote_until)

    def _idle(s, day):
        if not s["records"] or int(s["records"][-1]["day"]) != day:
            return idle_next(0, "new_day") + len(s.get("opening_ticks", {}).get(str(day), []))
        r = s["records"][-1]
        return int(r["idle_base"]) + len(r["idle_ticks"])

    def _void(s, cid):
        for i in range(len(s["records"]) - 1, -1, -1):
            r = s["records"][i]
            if r["cid"] != cid or "left" in r:
                continue
            if r.get("pending") is not True or "opened" in r:
                return False
            del s["records"][i]
            s["visitors"].pop(cid, None)
            _rebuild(s)
            return True
        return False

    led = {"records": [{"total_mins": 7000, "day": 5, "card": "motive_favor", "cid": "char_reimu_th06", "idle_base": 0,
                        "idle_ticks": [{}, {}, {}, {}], "card_until": 7100, "char_until": 7180, "left": {}, "opened": {}}],
           "visitors": {}, "opening_ticks": {}}
    _rebuild(led)
    before = (len([r for r in led["records"] if r["day"] == 5]), _idle(led, 5), dict(led["char_until"]), dict(led["card_until"]), list(led["recent_cast"]))
    led["visitors"]["char_marisa_th06"] = {"sig": 1}
    led["records"].append({"total_mins": 7300, "day": 5, "card": "marisa_borrow_item", "cid": "char_marisa_th06", "idle_base": 0, "idle_ticks": [],
                           "card_until": 7300 + 720, "char_until": 7480, "pending": True, "presence": {"sig": 1}})
    _rebuild(led)
    mid = (len([r for r in led["records"] if r["day"] == 5]), _idle(led, 5), dict(led["char_until"]), dict(led["card_until"]), list(led["recent_cast"]))
    ok_void = _void(led, "char_marisa_th06")
    after = (len([r for r in led["records"] if r["day"] == 5]), _idle(led, 5), dict(led["char_until"]), dict(led["card_until"]), list(led["recent_cast"]))
    led2 = copy.deepcopy(led)
    led2["records"][-1].pop("opened")
    led2["records"][-1].pop("left")
    led2["records"][-1]["pending"] = True
    led3 = copy.deepcopy(led)
    led3["records"].append({"total_mins": 7400, "day": 5, "card": "x", "cid": "char_aya_th09", "idle_base": 0, "idle_ticks": [], "pending": True, "opened": {}})
    t("P0-2 void_pending：拉人后未出场被撤销 → today / idle_count / char_until / card_until / recent_cast 全部回到拉人前；已送达的不撤",
      mid != before and ok_void and after == before and "char_marisa_th06" not in led["visitors"]
      and not _void(led3, "char_aya_th09") and not _void(led, "char_nobody"))
    # P1-2 拥挤口径（镜像 GensokyoDirector._crowd_count / _crowded）
    def _crowd_count(s):
        return sum(1 for c in s["portraits"] if c != s.get("played", "") and c not in (s.get("companions") or []))

    def _crowded(s, limit, total_cap):
        return len(s["portraits"]) >= total_cap or _crowd_count(s) >= limit

    st_ = {"played": "char_me", "companions": ["char_c1", "char_c2"], "portraits": {k: True for k in ["char_me", "char_c1", "char_c2", "n1", "n2"]}}
    st6 = dict(st_, portraits={k: True for k in ["char_me", "char_c1", "char_c2", "n1", "n2", "n3"]})
    lim, cap6 = STORE_DEFAULTS["crowd_limit_public"], STORE_DEFAULTS["crowd_limit_total"]
    t(f"P1-2 拥挤：剔除主角与同行只数其他 NPC（公共 {lim}）；总立绘 ≥ {cap6} 硬拦",
      _crowd_count(st_) == 2 and not _crowded(st_, lim, cap6) and _crowded(st6, lim, cap6)
      and _crowded(dict(st_, played="", companions=[], portraits={str(i): True for i in range(5)}), lim, cap6))
    # P1-4 面板后缀（镜像 director_ui._skip_suffix）
    def _suffix(status, skip):
        if not skip or not (status == "就绪" or status.startswith("余 ")):
            return ""
        why = {"R7 moved": "赶路中", "R6 crowded": "人多稍候", "M1 player_date_window": "赴约保护中"}.get(skip, "")
        if not why and skip[:2] in ("R3", "R4", "R5"):
            why = "敏感场景"
        return f"（{why}）" if why else ""
    t("P1-4 面板原因后缀：余 N 回合 / 就绪才加；访客在场 / 已暂停 / 今日已满 / 空原因 / 未知原因不加（旧文案逐字不变）",
      "余 3 回合" + _suffix("余 3 回合", "R7 moved") == "余 3 回合（赶路中）" and _suffix("就绪", "R6 crowded") == "（人多稍候）"
      and _suffix("就绪", "M1 player_date_window") == "（赴约保护中）" and _suffix("就绪", "R5 reproductive_intimacy") == "（敏感场景）"
      and _suffix("访客在场", "R7 moved") == "" and _suffix("今日已满", "R6 crowded") == "" and _suffix("就绪", "") == ""
      and _suffix("就绪", "cooldown") == "" and _suffix("就绪", "R2 refusal") == "")
    return fails



# ==============================================================================
# v1.2 UX（P1-3）：真实玩家行为流双画像模拟（探索型 / 停留型）
# 口径与 GensokyoDirector.gd 的 PB → GS 两段一一对应：
#   PB：本回合开头若已移动（R7 moved）→ 清场旧地点访客、丢弃待出场签；若拥挤 → 丢弃待出场签（pb_dropped）；
#       否则待出场签在此送达（presented）。丢签时：fix_c 开 → 整条撤销记账（当日次数 / 空闲 / 冷却 / 连庄复原）；
#       fix_c 关 → 幽灵记账（v1.2 Phase 3 现状）。只有带角色的签能撤销，场外动静签被丢仍计数（与代码一致）。
#   GS：本回合曾有导演访客（含刚被清场 / 待出场）→ 不抽也不计空闲；
#       移动回合：arrival_draw 开 → 按新地点照常走红线 / 拥挤 / 抽签；关 → fix_a 开计 1 空闲，关则什么都不计；
#       R2–R5（flow_redline_prob）不计空闲；拥挤回合 fix_a 开计 1 空闲；其余同 simulate_days。
# 拥挤率指「剔除主角与同行后仍拥挤」的回合占比（P1-2 修补后口径）。
# ==============================================================================
FLOW_ENV = {
    "flow_redline_prob": 0.05,  # 纯 R2–R5（空叙事 / 拒答 / 弹幕 / 结局 / 亲密）；移动与拥挤单列
    "scene_mix": [("public", 0.60), ("other_private", 0.17), ("public_bath", 0.10), ("home_bedroom", 0.13)],
    "profiles": {
        "explorer_c10": {"label": "探索型（移动 50% · 拥挤 10%）", "move": 0.50, "crowd": 0.10},
        "explorer_c15": {"label": "探索型（移动 50% · 拥挤 15%）", "move": 0.50, "crowd": 0.15},
        "stayer": {"label": "停留型（移动 20% · 拥挤 10%）", "move": 0.20, "crowd": 0.10},
    },
    "configs": {
        "current": {"label": "现状（Phase 3）", "fix_a": False, "arrival_draw": False, "fix_c": False, "gate": False},
        "a_c": {"label": "A + C", "fix_a": True, "arrival_draw": False, "fix_c": True, "gate": False},
        "a_b_c": {"label": "A + B + C", "fix_a": True, "arrival_draw": True, "fix_c": True, "gate": False},
        "full": {"label": "UX 修补全量（A+B+C+分档外门）", "fix_a": True, "arrival_draw": True, "fix_c": True, "gate": True},
    },
    # 预先锁定的验收线（不按结果回调）
    "explorer_high_presented": (2.0, 2.8),
    "zero_day_drop_ratio": 0.5,     # 全量 ≤ 现状 × 0.5，或绝对值 < 3%
    "zero_day_abs_ok": 3.0,
    "tier_gap_min": 0.4,            # 探索型 medium−low、high−medium 已出场遭遇/天 至少差 0.4
}


def _pick_scene(rng):
    x = rng.random()
    acc = 0.0
    for key, w in FLOW_ENV["scene_mix"]:
        acc += w
        if x < acc:
            return key
    return FLOW_ENV["scene_mix"][-1][0]


def simulate_player_flow(fast_map, plan, pace, days, seed, profile, config):
    prof = FLOW_ENV["profiles"][profile]
    cfg = FLOW_ENV["configs"][config]
    rng = random.Random(seed)
    idle_req, cap = ENGINE["PACE"][pace]
    freq = pace if cfg["gate"] else ""
    b = fresh_b()
    scene = "public"
    # 已出场按「抽中那天」归账（末回合抽中、次日首个 PB 才送达的也算抽中那天），与 store.today() 同口径
    presented_v, presented_all, recorded = [0] * (days + 2), [0] * (days + 2), [0] * (days + 2)
    stats = {"voided": 0, "ghost": 0, "moved": 0, "crowded": 0, "arrival_draws": 0, "ticks_blocked": 0, "over_cap_days": 0}
    visitor, pending = None, None
    for day in range(1, days + 1):
        mins = SIM_ENV["wake_start_mins"]
        idle = idle_next(0, "new_day")
        today = 0
        for _turn in range(1, SIM_ENV["turns_per_day"] + 1):
            mins += rng.randint(*SIM_ENV["mins_per_turn_range"])
            total = day * 1440 + mins
            moved = rng.random() < prof["move"]
            crowded = rng.random() < prof["crowd"]
            red = rng.random() < FLOW_ENV["flow_redline_prob"]
            # ---------- PB ----------
            had_visit = visitor is not None or (pending is not None and bool(pending["row"]["cid"]))
            if moved:
                stats["moved"] += 1
                scene = _pick_scene(rng)
                if visitor is not None:
                    b["char_until"][visitor["cid"]] = total + ENGINE["CHAR_COOLDOWN"]
                    visitor = None
            if pending is not None and (moved or crowded):
                row = pending["row"]
                if cfg["fix_c"] and row["cid"]:
                    stats["voided"] += 1
                    recorded[pending["day"]] -= 1
                    if pending["day"] == day:
                        today, idle = pending["today"], pending["idle"]
                    for k in ("card_until", "char_until"):
                        b[k] = pending["b"][k]
                    b["recent_cast"] = pending["b"]["recent_cast"]
                    if "remote_until" in pending["b"]:
                        b["remote_until"] = pending["b"]["remote_until"]
                    else:
                        b.pop("remote_until", None)
                else:
                    stats["ghost"] += 1
                    if row["cid"]:
                        b["char_until"][row["cid"]] = total + ENGINE["CHAR_COOLDOWN"]
                pending = None
            elif pending is not None:
                row = pending["row"]
                presented_all[pending["day"]] += 1
                if row["cid"]:
                    presented_v[pending["day"]] += 1
                    visitor = {"cid": row["cid"], "turns": 0, "budget": row["budget"]}
                pending = None
            # ---------- GS ----------
            if visitor is not None and not had_visit:
                had_visit = True
            if visitor is not None:
                visitor["turns"] += 1
                p = leave_probability(visitor["turns"], visitor["budget"])
                if p >= 1.0 or (p > 0.0 and rng.random() < p):
                    b["char_until"][visitor["cid"]] = total + ENGINE["CHAR_COOLDOWN"]
                    visitor = None
                continue
            if had_visit:
                continue
            if moved and not cfg["arrival_draw"]:
                if cfg["fix_a"]:
                    idle = idle_next(idle, "idle")
                    stats["ticks_blocked"] += 1
                continue
            if red:
                continue
            if crowded:
                stats["crowded"] += 1
                if cfg["fix_a"]:
                    idle = idle_next(idle, "idle")
                    stats["ticks_blocked"] += 1
                continue
            if pace_block(idle, today, pace):
                idle = idle_next(idle, "idle")
                continue
            rm = roaming_maps(plan or [], SIM_ENV["scenes"][scene]["location"], mins, day, SIM_ENV["scenes"][scene]["sub_spot"]) if plan else {"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}}
            pool = fast_map[scene].build(total, slot_of(mins), b, rm["roaming_here"], frequency=freq,
                                         roam_else=rm["roaming_elsewhere"], resting=rm["resting_elsewhere"])
            res = draw(pool, rng)
            if "pick" not in res:
                idle = idle_next(idle, "idle")
                continue
            stats["arrival_draws"] += moved
            row = res["pick"]
            snap = {"card_until": dict(b["card_until"]), "char_until": dict(b["char_until"]), "recent_cast": list(b["recent_cast"])}
            if "remote_until" in b:
                snap["remote_until"] = b["remote_until"]
            pending = {"row": row, "today": today, "idle": idle, "b": snap, "day": day}
            recorded[day] += 1
            today += 1
            idle = idle_next(idle, "triggered")
            b["card_until"][row["card"]["id"]] = total + int(row["card"]["cooldown_mins"])
            if row.get("remote"):
                b["remote_until"] = total + int(STORE_DEFAULTS["remote"]["cooldown_mins"])
            if row["cid"]:
                b["recent_cast"] = (b["recent_cast"] + [row["cid"]])[-10:]
        # 睡一觉：在场访客按次日起算冷却；待出场签留到次日首个 PB（与真实存档跨天一致）
        if visitor is not None:
            b["char_until"][visitor["cid"]] = day * 1440 + mins + ENGINE["CHAR_COOLDOWN"]
            visitor = None
    pv, pa, rc = presented_v[1:days + 1], presented_all[1:days + 1], recorded[1:days + 1]
    stats["over_cap_days"] = sum(1 for x, y in zip(rc, pv) if x > cap or y > cap)
    stats["pending_at_end"] = 1 if pending is not None else 0
    n = float(days)
    return {"pace": pace, "profile": profile, "config": config, "cap": cap, "days": days,
            "presented": sum(pv) / n, "presented_all": sum(pa) / n, "recorded": sum(rc) / n,
            "recorded_total": sum(rc), "presented_all_total": sum(pa),
            "zero_pct": sum(1 for x in pv if x == 0) / n * 100.0, "max_presented": max(pv), "stats": stats}


def run_flow_suite(chars, events, days, seed, preset="mid"):
    """三画像 × 三档跑「现状 / 全量」；high 档另跑 A+C、A+B+C 做拆解（同一画像同一档位共用种子，便于横比）。"""
    people, hooks, plan = build_people(chars, preset)
    fast_map = {k: FastPool(make_snapshot(people, hooks, k, 0), events) for k, _ in FLOW_ENV["scene_mix"]}
    out = {}
    for pi, profile in enumerate(FLOW_ENV["profiles"]):
        for ki, pace in enumerate(("low", "medium", "high")):
            for config in FLOW_ENV["configs"]:
                if pace != "high" and config not in ("current", "full"):
                    continue
                out[(profile, config, pace)] = simulate_player_flow(fast_map, plan, pace, days, seed + 1000 + pi * 100 + ki, profile, config)
    return out


def flow_checks(flow, check):
    lo_hi = FLOW_ENV["explorer_high_presented"]
    for profile in ("explorer_c10", "explorer_c15"):
        f = flow[(profile, "full", "high")]
        check(10, f"{FLOW_ENV['profiles'][profile]['label']} high 已出场遭遇/天 {lo_hi[0]:g}~{lo_hi[1]:g}", in_range(f["presented"], lo_hi),
              f"{f['presented']:.3f}（现状 {flow[(profile, 'current', 'high')]['presented']:.3f}）")
        for pace in ("low", "medium", "high"):
            cur, new = flow[(profile, "current", pace)], flow[(profile, "full", pace)]
            ok = new["zero_pct"] <= cur["zero_pct"] * FLOW_ENV["zero_day_drop_ratio"] or new["zero_pct"] < FLOW_ENV["zero_day_abs_ok"]
            check(10, f"{FLOW_ENV['profiles'][profile]['label']} {pace} 零遭遇天显著下降（≤ 现状×{FLOW_ENV['zero_day_drop_ratio']:g} 或 < {FLOW_ENV['zero_day_abs_ok']:g}%）",
                  ok, f"{cur['zero_pct']:.2f}% → {new['zero_pct']:.2f}%")
        lo, md, hi = (flow[(profile, "full", p)]["presented"] for p in ("low", "medium", "high"))
        g = FLOW_ENV["tier_gap_min"]
        check(10, f"{FLOW_ENV['profiles'][profile]['label']} 三档梯度 medium−low ≥ {g:g} 且 high−medium ≥ {g:g}",
              md - lo >= g and hi - md >= g, f"low {lo:.3f} / medium {md:.3f} / high {hi:.3f}")
    for pace in ("low", "medium", "high"):
        f = flow[("stayer", "full", pace)]
        check(10, f"停留型 {pace} 受日上限 {f['cap']} 硬兜底（单日记账与已出场均不超上限）",
              f["stats"]["over_cap_days"] == 0 and f["max_presented"] <= f["cap"], f"日均 {f['presented']:.3f}，单日最多 {f['max_presented']}")
    st = [flow[("stayer", "full", p)]["presented"] for p in ("low", "medium", "high")]
    check(10, "停留型三档单调递增", st[0] < st[1] < st[2], " / ".join(f"{x:.3f}" for x in st))
    for key, f in flow.items():
        if key[1] in ("a_c", "a_b_c", "full") and f["stats"]["over_cap_days"]:
            check(10, f"{key} 撤销记账后单日记账仍不超上限", False, str(f["stats"]))
    bad = [k for k, f in flow.items() if k[1] != "current"
           and f["recorded_total"] != f["presented_all_total"] + f["stats"]["ghost"] + f["stats"]["pending_at_end"]]
    v = flow[("explorer_c15", "full", "high")]
    check(10, "撤销记账生效：修补后 记账 = 已出场 + 被丢的场外动静签（带角色的丢签一条不剩）",
          v["stats"]["voided"] > 0 and not bad, f"撤销 {v['stats']['voided']} 次 / 场外动静签被丢 {v['stats']['ghost']} 次" + (f" / 不平 {bad}" if bad else ""))
    cur = flow[("explorer_c15", "current", "high")]
    check(10, "对照：现状存在幽灵记账（记账 > 已出场），证明模型能复现 P0-2",
          cur["recorded"] > cur["presented_all"] + 0.05, f"记账 {cur['recorded']:.3f} vs 见到 {cur['presented_all']:.3f}")


def fmt_flow(flow):
    lines = []
    for profile, prof in FLOW_ENV["profiles"].items():
        lines.append(f"  ── {prof['label']}")
        for config, cfg in FLOW_ENV["configs"].items():
            cells = []
            for pace in ("low", "medium", "high"):
                f = flow.get((profile, config, pace))
                if f is None:
                    cells.append(f"{pace} —（只在 high 档拆解）".ljust(34))
                    continue
                cells.append(f"{pace} 见到 {f['presented']:.2f}/天 零天 {f['zero_pct']:5.2f}% 记账 {f['recorded']:.2f}")
            lines.append(f"    {cfg['label']:24s} | " + " | ".join(cells))
    return lines


def simulate_mixed_days(people, hooks, plan, events, days, seed):
    """真实混合路线评估：主卧 2 + 公共区 18 + 他人私室 5 + 大众浴池 3 + 主卧 2（共 30 回合/天）。"""
    scenes = ["home_bedroom"] * 2 + ["public"] * 18 + ["other_private"] * 5 + ["public_bath"] * 3 + ["home_bedroom"] * 2
    fast_map = {k: FastPool(make_snapshot(people, hooks, k, 0), events) for k in set(scenes)}
    out = {}
    for idx, pace in enumerate(("low", "medium", "high")):
        rng = random.Random(seed + 100 + idx)
        b = fresh_b()
        counts, firsts, seconds = [], [], []
        for day in range(1, days + 1):
            mins = SIM_ENV["wake_start_mins"]
            idle = idle_next(0, "new_day")
            today, visitor = 0, None
            for turn in range(1, len(scenes) + 1):
                mins += rng.randint(*SIM_ENV["mins_per_turn_range"])
                total = day * 1440 + mins
                sc_key = scenes[turn - 1]
                if visitor is not None:
                    visitor["turns"] += 1
                    p = leave_probability(visitor["turns"], visitor["budget"])
                    if p >= 1.0 or (p > 0.0 and rng.random() < p):
                        b["char_until"][visitor["cid"]] = total + ENGINE["CHAR_COOLDOWN"]
                        visitor = None
                    idle = idle_next(idle, "visitor")
                    continue
                if rng.random() < SIM_ENV["redline_block_prob"]:
                    idle = idle_next(idle, "redline")
                    continue
                if pace_block(idle, today, pace):
                    idle = idle_next(idle, "idle")
                    continue
                loc = SIM_ENV["scenes"][sc_key]["location"]
                rm = roaming_maps(plan or [], loc, mins, day, SIM_ENV["scenes"][sc_key]["sub_spot"]) if plan else {"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}}
                pool = fast_map[sc_key].build(total, slot_of(mins), b, rm["roaming_here"], frequency=pace,
                                              roam_else=rm["roaming_elsewhere"], resting=rm["resting_elsewhere"])
                res = draw(pool, rng)
                if "pick" not in res:
                    idle = idle_next(idle, "idle")
                    continue
                row = res["pick"]
                today += 1
                if today == 1:
                    firsts.append(turn)
                elif today == 2:
                    seconds.append(turn)
                b["card_until"][row["card"]["id"]] = total + int(row["card"]["cooldown_mins"])
                idle = idle_next(idle, "triggered")
                if row["cid"]:
                    b["recent_cast"] = (b["recent_cast"] + [row["cid"]])[-10:]
                    visitor = {"cid": row["cid"], "turns": 0, "budget": row["budget"]}
            if visitor is not None:
                b["char_until"][visitor["cid"]] = day * 1440 + mins + ENGINE["CHAR_COOLDOWN"]
            counts.append(today)
        out[pace] = {
            "avg": sum(counts) / days,
            "zero_pct": counts.count(0) / days * 100.0,
            "first": sum(firsts) / len(firsts) if firsts else float("nan"),
            "second": sum(seconds) / len(seconds) if seconds else float("nan"),
        }
    return out


def load_save_people(save_path, chars):
    """从玩家本地存档 JSON（只读）构建真实人际快照，供 --save 个性化预报使用。"""
    raw = json.load(open(save_path, encoding="utf-8"))
    gs = raw.get("game_state", raw) if isinstance(raw, dict) else {}
    met = gs.get("met_characters", [])
    met_set = set(met.keys()) if isinstance(met, dict) else (set(met) if isinstance(met, list) else set())
    first_met = gs.get("first_met_day", {}) if isinstance(gs.get("first_met_day"), dict) else {}
    aff_map = gs.get("affection", {}) if isinstance(gs.get("affection"), dict) else {}
    memos_map = gs.get("char_episodic_memos", {}) if isinstance(gs.get("char_episodic_memos"), dict) else {}
    deep_map = gs.get("char_deep_events", {}) if isinstance(gs.get("char_deep_events"), dict) else {}
    lovers = set()
    for k in ("lover_ids", "spouse_ids"):
        if isinstance(gs.get(k), list):
            lovers.update(x for x in gs[k] if isinstance(x, str))
    for k in ("lover_id", "spouse_id"):
        if isinstance(gs.get(k), str) and gs[k]:
            lovers.add(gs[k])
    people = {}
    for cid, c in chars.items():
        m_list = memos_map.get(cid, [])
        memos_n = len(m_list) if isinstance(m_list, list) else 0
        a_val = aff_map.get(cid, 0.0)
        aff = float(a_val) if is_finite(a_val) else 0.0
        d_val = deep_map.get(cid, 0)
        deep_n = len(d_val) if isinstance(d_val, list) else (int(d_val) if is_finite(d_val) else 0)
        tier = power_tier_of(c.get("power_tier"))
        if tier < 0:
            tier = POWER_TIERS.get(cid, 5)
        people[cid] = {
            "name": cid, "enabled": c.get("enabled", True), "gender": c.get("gender", "female"),
            "close_to": list(c.get("close_to", [])), "bind_node": SIM_ENV["bind_nodes"].get(cid, ""),
            "power_tier": tier,
            "is_lover": cid in lovers, "known": (cid in met_set or cid in first_met),
            "affection": aff, "memos": memos_n, "deep": deep_n,
            "tags": list(c.get("tags", [])), "agenda": list(c.get("agenda", [])),
            "exempt_nodes": list(c.get("exempt_nodes", [])) if isinstance(c.get("exempt_nodes"), list) else [],
            "trait_mult": c.get("trait_stay_mult", 1.0),
        }
    return people, {}, []


# ==============================================================================
# 主程序
# ==============================================================================
def main(argv=None):
    ap = argparse.ArgumentParser(description="gensokyo-director v1.1 事件卡校验与曲线拟合模拟器")
    ap.add_argument("--events", required=True)
    ap.add_argument("--chars", required=True)
    ap.add_argument("--taste-db", default="", help="taste_fallback_db.gd 路径：第 9 组口味桥接检查")
    ap.add_argument("--store", default="", help="store.gd 路径：比对 v1.2 OPTION_DEFAULTS 是否与模拟器同步")
    ap.add_argument("--engine", default="", help="director_engine.gd 路径：比对常量是否与模拟器同步")
    ap.add_argument("--days", type=int, default=SIM_ENV["sim_days"])
    ap.add_argument("--seed", type=int, default=SIM_ENV["rng_seed"])
    ap.add_argument("--w-floor", type=float, default=None, help="临时覆写 W_floor（拟合用；定稿后须写回两边常量）")
    ap.add_argument("--idle-share", type=float, default=None, help="临时覆写 events.json defaults.idle_share（拟合用）")
    ap.add_argument("--fit", action="store_true", help="W_floor 24~60 网格扫描")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--report", default="", help="输出 Markdown 报告路径")
    ap.add_argument("--preset", default="mid", choices=list(SIM_ENV["presets"]), help="卡面概率明细所用预设")
    ap.add_argument("--save", default="", help="可选：玩家真实存档 JSON 路径，输出专属混合路线预报（只读）")
    args = ap.parse_args(argv)

    ev_doc = json.load(open(args.events, encoding="utf-8"))
    char_doc = json.load(open(args.chars, encoding="utf-8"))
    print("=" * 78)
    print(f"gensokyo-director v{TESTER_VERSION} 校验与拟合 | {os.path.basename(args.events)} + {os.path.basename(args.chars)}")
    print("=" * 78)

    code = 0
    if args.engine:
        diffs = engine_sync(args.engine)
        if diffs:
            print("[失败] director_engine.gd 常量与模拟器不同步：")
            for d in diffs:
                print("  ✗", d)
            code = 3
        else:
            print(f"[通过] 与 {os.path.basename(args.engine)} 常量逐项一致（PACE/SCENES/W_FLOOR/ROAM_MULT/STREAK_DECAY/DELTA/…）")

    global TASTE_DB_PATH
    TASTE_DB_PATH = args.taste_db
    if args.store:
        sd = store_sync(args.store)
        if sd:
            print("[失败] store.gd OPTION_DEFAULTS 与模拟器不同步：")
            for d in sd:
                print("  ✗", d)
            code = 3
        else:
            print(f"[通过] 与 {os.path.basename(args.store)} OPTION_DEFAULTS 逐项一致（拥挤度 / 亲密开关 / remote 全部常数与理由池）")

    c_err, c_warn, chars = validate_characters(char_doc)
    fatal, card_err, e_warn, pool_opts, cards, bad_ids = validate_and_resolve_events(ev_doc, set(chars))
    if fatal:
        print("[失败] 事件文件结构/defaults 非法（游戏将整份拒收）：")
        for e in fatal:
            print("  ✗", e)
        sys.exit(1)
    print(f"[加载] 角色 {len(chars)}/{len(char_doc.get('characters', {}))} 名有效；事件卡 {len(cards)}/{len(ev_doc['cards'])} 张有效")
    for e in c_err + card_err:
        print("  ✗", e)
    if bad_ids:
        print(f"  → 被隔离的坏卡: {bad_ids}")
    for w in c_warn + e_warn:
        print("  !", w)
    if not c_err and not card_err:
        print("[通过] 白名单 / 650 字预算 / 空占位符残句 全部通过")
    if args.w_floor is not None:
        ENGINE["W_FLOOR"] = float(args.w_floor)
    if args.idle_share is not None:
        pool_opts["idle_share"] = float(args.idle_share)
        print(f"[覆写] idle_share = {pool_opts['idle_share']:.2f}（内容包原值 {ev_doc.get('defaults', {}).get('idle_share')}）")
    events = {"pool": pool_opts, "cards": cards}

    if args.selftest:
        print("\n[内置自测]")
        fails = selftest(chars, events, ev_doc)
        if fails:
            code = 3

    if args.fit:
        fit_days = min(args.days, 1000)
        print(f"\n[W_floor 网格扫描]（每格 {fit_days} 日完整跑一遍全部硬指标；定稿值再用 --days 全量复核）")
        keep = ENGINE["W_FLOOR"]
        for wf in SIM_ENV["fit_grid"]:
            ENGINE["W_FLOOR"] = float(wf)
            r = run_suite(chars, events, fit_days, args.seed, verbose=False)
            fails = [n for _, n, ok, _ in r["checks"] if not ok]
            m = r["day"]["medium"]
            print(f"  W_floor={wf:>4g} | medium 日均 {m['avg']:.3f} 第1/2次 {m['first']:.2f}/{m['second']:.2f} | "
                  f"私室 {r['presets']['mid']['other_private']['rate']:.2f}% 私汤 {r['presets']['mid']['private_bath']['rate']:.2f}% | "
                  f"FAIL {len(fails)}" + (f"：{fails[:3]}" if fails else ""))
        ENGINE["W_FLOOR"] = keep

    res = run_suite(chars, events, args.days, args.seed)
    print()
    cur = None
    for g, n, ok, v in res["checks"]:
        if g != cur:
            cur = g
            print(f"[硬指标 {g}]")
        print(f"  {'PASS' if ok else 'FAIL'} | {n} | {v}")
    print(f"\n[真实玩家行为流 · 双画像]（mid 预设，{res['flow_days']} 日 / 每格；见到 = 已出场带角色遭遇，记账 = 当日计数）")
    for line in fmt_flow(res["flow"]):
        print(line)
    heads, table = card_table(chars, events, args.preset)
    print(f"\n[卡面占比明细]（{args.preset}，公共区，按时段：{' / '.join(heads)}）")
    for title, cid, vals, status in table:
        print(f"  {title + '（' + cid + '）':38s} " + " ".join(f"{v:6.2f}%" for v in vals) + f"  {status}")
    print(f"\n结论：{'全部硬指标 PASS' if res['pass'] else '存在 FAIL'}（{sum(1 for c in res['checks'] if c[2])}/{len(res['checks'])}）")
    p_mix, h_mix, pl_mix = build_people(chars, args.preset)
    mix = simulate_mixed_days(p_mix, h_mix, pl_mix, events, min(args.days, 1000), args.seed)
    print(f"\n[真实混合路线参考]（{args.preset} 预设：主卧4+大街18+私室5+浴池3，{min(args.days, 1000)} 日）")
    for pace in ("low", "medium", "high"):
        d = mix[pace]
        print(f"  {pace:6s} | 日均 {d['avg']:.3f} | 零事件天 {d['zero_pct']:.2f}% | 第1次 {d['first']:.2f} | 第2次 {d['second']:.2f}")
    if args.save:
        p_sv, h_sv, pl_sv = load_save_people(args.save, chars)
        known_n = sum(1 for p in p_sv.values() if p["known"])
        mix_sv = simulate_mixed_days(p_sv, h_sv, pl_sv, events, min(args.days, 1000), args.seed)
        print(f"\n[真实存档混合路线预报]（{os.path.basename(args.save)}，已相识 {known_n}/{len(p_sv)} 人）")
        for pace in ("low", "medium", "high"):
            d = mix_sv[pace]
            print(f"  {pace:6s} | 日均 {d['avg']:.3f} | 零事件天 {d['zero_pct']:.2f}% | 第1次 {d['first']:.2f} | 第2次 {d['second']:.2f}")
    if args.report:
        meta = {"events": os.path.basename(args.events), "chars": os.path.basename(args.chars), "days": args.days,
                "seed": args.seed, "idle_share": pool_opts["idle_share"], "cap": pool_opts["stranger_cap"]}
        with open(args.report, "w", encoding="utf-8") as fh:
            fh.write(fmt_report(res, meta))
        print(f"报告已写入 {args.report}")
    if code == 0 and not res["pass"]:
        code = 2
    sys.exit(code)


if __name__ == "__main__":
    main()
