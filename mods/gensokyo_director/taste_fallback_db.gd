extends RefCounted
## v1.2 M3 内置口味补充库：由 T1-1 的 taste_fallback_db.json（2026-12-12 修复终版，原型已全部换成官方标准标签）原样生成（只保留口味与酒水喜好列，没有酒水厌恶列）。
## 数据来源：夜雀食堂官方稀客 44 人 + 研究阶段补写 23 人（source = custom_supplement，属设定推测）。
## 注意：本字面量须保持 JSON 兼容，card_tester.py --taste-db 会直接解析比对。改数据请改 JSON 后重新生成本文件。

const DB := {
	"schema_version": "1.2",
	"archetype_defaults": {
		"嗜酒": {
			"likes_food": [
				"下酒",
				"咸",
				"重油"
			],
			"dislikes_food": [
				"甜"
			],
			"likes_drinks": [
				"高酒精",
				"烧酒",
				"清酒"
			]
		},
		"吃货": {
			"likes_food": [
				"饱腹",
				"肉",
				"家常"
			],
			"dislikes_food": [
				"小巧"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精"
			]
		},
		"文艺雅趣": {
			"likes_food": [
				"和风",
				"清淡",
				"甜",
				"小巧"
			],
			"dislikes_food": [
				"重油",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"古典",
				"清酒"
			]
		},
		"孩童心智": {
			"likes_food": [
				"甜",
				"果味",
				"小巧"
			],
			"dislikes_food": [
				"辣",
				"重油"
			],
			"likes_drinks": [
				"无酒精",
				"甘",
				"可加冰"
			]
		},
		"default": {
			"likes_food": [
				"家常",
				"和风",
				"清淡"
			],
			"dislikes_food": [
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加热"
			]
		}
	},
	"id_alias_map": {
		"丁礼田舞": "char_th16_mai",
		"上白泽慧音": "char_keine_th06",
		"东风谷早苗": "char_sanae_x1",
		"今泉影狼": "char_kagerou_th14",
		"伊吹萃香": "char_suika_th075",
		"八云紫": "char_yukari_th07",
		"八云蓝": "char_ran_th07",
		"八坂神奈子": "char_kanako_x1",
		"八意永琳": "char_eirin_th08",
		"十六夜咲夜": "char_sakuya_th06",
		"博丽灵梦": "char_reimu_th06",
		"古明地恋": "char_koishi_th11",
		"古明地觉": "char_satori_th11",
		"四季映姬": "char_eiki_th09",
		"因幡帝": "char_tewi_th08",
		"坂田合欢": "char_th16_nemuno",
		"大妖精": "char_daiyousei_th06",
		"宇佐见莲子": "char_renko",
		"射命丸文": "char_aya_th09",
		"小恶魔": "char_koakuma_th06",
		"小野塚小町": "char_komachi_th09",
		"尔子田里乃": "char_th16_satono",
		"帕秋莉": "char_patchouli_th06",
		"摩多罗隐岐奈": "char_th16_okina",
		"星熊勇仪": "char_yuugi_th11",
		"本居小铃": "char_kosuzu",
		"朱鹭子": "char_n7k3uj",
		"梅蒂欣": "char_medicine_th09",
		"梅露兰": "char_merlin_th07",
		"梅露兰·普莉兹姆利巴": "char_merlin_th07",
		"森近霖之助": "char_rinnosuke_th06",
		"橙": "char_chen_th07",
		"水桥帕露西": "char_parsee_th11",
		"河城荷取": "char_nitori_th09",
		"泄矢诹访子": "char_suwako_th10",
		"火焰猫燐": "char_rin_th11",
		"灵乌路空": "char_utsuho_th11",
		"爱丽丝": "char_alice_th07",
		"爱塔妮缇": "char_th16_eternity",
		"爱塔妮缇·拉尔瓦": "char_th16_eternity",
		"犬走椛": "char_015gjv",
		"玛艾露贝莉": "char_merry",
		"玛艾露贝莉·赫恩（梅莉）": "char_merry",
		"琪斯美": "char_kisume_th11",
		"琪露诺": "char_cirno_th06",
		"矢田寺成美": "char_th16_narumi",
		"秋穰子": "char_minoriko_th10",
		"秋静叶": "char_shizuha_th10",
		"稗田阿求": "char_akyuu",
		"米斯蒂娅": "char_mystia_th08",
		"米斯蒂娅·萝蕾拉": "char_mystia_th08",
		"红美铃": "char_meiling_th06",
		"芙兰朵露": "char_flandre_th06",
		"茨木华扇": "char_kasen",
		"莉格露": "char_wriggle_th08",
		"莉莉卡": "char_lyrica_th07",
		"莉莉卡·普莉兹姆利巴": "char_lyrica_th07",
		"莉莉霍瓦特": "char_lily_th07",
		"蓬莱山辉夜": "char_kaguya_th08",
		"蕾米莉亚": "char_remilia_th06",
		"蕾蒂": "char_letty_th07",
		"蕾蒂·霍瓦特洛克": "char_letty_th07",
		"藤原妹红": "char_mokou_th06",
		"西行寺幽幽子": "char_yuyuko_th07",
		"铃仙": "char_reisen_th08",
		"键山雏": "char_hina_th10",
		"雾雨魔理沙": "char_marisa_th06",
		"露娜萨": "char_lunasa_th07",
		"露娜萨·普莉兹姆利巴": "char_lunasa_th07",
		"露米娅": "char_rumia_th06",
		"风见幽香": "char_yuuka_th06",
		"高丽野阿吽": "char_th16_aunn",
		"魂魄妖梦": "char_youmu_th07",
		"黑谷山女": "char_yamame_th11"
	},
	"profiles": {
		"char_015gjv": {
			"likes_food": [
				"大份",
				"肉",
				"重油",
				"下酒",
				"山珍"
			],
			"dislikes_food": [
				"素",
				"清淡",
				"猎奇"
			],
			"likes_drinks": [
				"中酒精",
				"高酒精",
				"直饮"
			],
			"source": "mystia_official"
		},
		"char_akyuu": {
			"likes_food": [
				"流行喜爱",
				"高级",
				"清淡",
				"和风",
				"甜",
				"文化底蕴",
				"汤羹"
			],
			"dislikes_food": [
				"流行厌恶",
				"重油",
				"咸",
				"灼热"
			],
			"likes_drinks": [
				"可加热",
				"清酒"
			],
			"source": "mystia_official"
		},
		"char_alice_th07": {
			"likes_food": [
				"家常",
				"高级",
				"西式",
				"甜",
				"文化底蕴"
			],
			"dislikes_food": [
				"肉",
				"重油",
				"饱腹",
				"猎奇"
			],
			"likes_drinks": [
				"低酒精",
				"西洋酒",
				"现代"
			],
			"source": "mystia_official"
		},
		"char_aya_th09": {
			"likes_food": [
				"流行喜爱",
				"肉",
				"家常",
				"下酒",
				"和风",
				"招牌",
				"适合拍照"
			],
			"dislikes_food": [
				"流行厌恶",
				"西式"
			],
			"likes_drinks": [
				"高酒精",
				"可加冰",
				"烧酒",
				"提神"
			],
			"source": "mystia_official"
		},
		"char_chen_th07": {
			"likes_food": [
				"流行喜爱",
				"肉",
				"水产",
				"重油",
				"甜",
				"烧烤"
			],
			"dislikes_food": [
				"流行厌恶",
				"素",
				"灼热",
				"猎奇"
			],
			"likes_drinks": [
				"水果",
				"辛"
			],
			"source": "mystia_official"
		},
		"char_cirno_th06": {
			"likes_food": [
				"流行厌恶",
				"甜",
				"适合拍照",
				"凉爽",
				"猎奇"
			],
			"dislikes_food": [
				"流行喜爱",
				"昂贵",
				"下酒",
				"文化底蕴"
			],
			"likes_drinks": [
				"可加冰",
				"水果",
				"甘"
			],
			"source": "mystia_official"
		},
		"char_daiyousei_th06": {
			"likes_food": [
				"清淡",
				"甜",
				"凉爽",
				"小巧",
				"果味"
			],
			"dislikes_food": [
				"灼热",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加冰",
				"直饮",
				"甘",
				"气泡"
			],
			"source": "mystia_official"
		},
		"char_eiki_th09": {
			"likes_food": [
				"素",
				"清淡",
				"和风",
				"文化底蕴",
				"小巧",
				"家常"
			],
			"dislikes_food": [
				"重油",
				"猎奇",
				"昂贵"
			],
			"likes_drinks": [
				"无酒精",
				"可加热",
				"古典",
				"苦"
			],
			"source": "custom_supplement"
		},
		"char_eirin_th08": {
			"likes_food": [
				"流行喜爱",
				"家常",
				"传说",
				"文化底蕴",
				"梦幻",
				"特产",
				"毒"
			],
			"dislikes_food": [
				"重油",
				"生"
			],
			"likes_drinks": [
				"低酒精",
				"中酒精",
				"可加冰",
				"清酒",
				"直饮",
				"甘",
				"古典"
			],
			"source": "mystia_official"
		},
		"char_flandre_th06": {
			"likes_food": [
				"生",
				"招牌",
				"适合拍照",
				"灼热",
				"猎奇",
				"不可思议",
				"辣"
			],
			"dislikes_food": [],
			"likes_drinks": [
				"中酒精",
				"高酒精",
				"可加热",
				"水果",
				"辛"
			],
			"source": "mystia_official"
		},
		"char_hina_th10": {
			"likes_food": [
				"和风",
				"家常",
				"清淡",
				"汤羹",
				"素",
				"实惠"
			],
			"dislikes_food": [
				"猎奇",
				"灼热"
			],
			"likes_drinks": [
				"无酒精",
				"可加热",
				"甘",
				"古典"
			],
			"source": "custom_supplement"
		},
		"char_kagerou_th14": {
			"likes_food": [
				"流行喜爱",
				"肉",
				"家常",
				"山珍",
				"和风",
				"适合拍照",
				"凉爽"
			],
			"dislikes_food": [
				"灼热"
			],
			"likes_drinks": [
				"中酒精",
				"可加冰",
				"清酒",
				"直饮"
			],
			"source": "mystia_official"
		},
		"char_kaguya_th08": {
			"likes_food": [
				"流行喜爱",
				"传说",
				"和风",
				"文化底蕴",
				"不可思议"
			],
			"dislikes_food": [
				"流行厌恶",
				"大份",
				"招牌",
				"猎奇"
			],
			"likes_drinks": [
				"清酒",
				"古典",
				"现代"
			],
			"source": "mystia_official"
		},
		"char_kanako_x1": {
			"likes_food": [
				"高级",
				"传说",
				"山珍",
				"肉",
				"下酒",
				"和风",
				"力量涌现"
			],
			"dislikes_food": [
				"实惠",
				"小巧"
			],
			"likes_drinks": [
				"高酒精",
				"清酒",
				"烧酒",
				"直饮",
				"辛",
				"古典"
			],
			"source": "custom_supplement"
		},
		"char_kasen": {
			"likes_food": [
				"家常",
				"下酒",
				"和风",
				"文化底蕴"
			],
			"dislikes_food": [
				"实惠",
				"生",
				"辣"
			],
			"likes_drinks": [
				"中酒精",
				"直饮",
				"古典"
			],
			"source": "mystia_official"
		},
		"char_keine_th06": {
			"likes_food": [
				"流行喜爱",
				"素",
				"家常",
				"清淡",
				"和风",
				"中华",
				"文化底蕴"
			],
			"dislikes_food": [
				"流行厌恶",
				"大份",
				"重油",
				"咸"
			],
			"likes_drinks": [
				"烧酒",
				"清酒",
				"利口酒"
			],
			"source": "mystia_official"
		},
		"char_kisume_th11": {
			"likes_food": [
				"小巧",
				"凉爽",
				"清淡",
				"素",
				"菌类"
			],
			"dislikes_food": [
				"大份",
				"灼热",
				"燃起来了"
			],
			"likes_drinks": [
				"无酒精",
				"可加冰",
				"直饮"
			],
			"source": "custom_supplement"
		},
		"char_koakuma_th06": {
			"likes_food": [
				"肉",
				"传说",
				"下酒",
				"西式",
				"甜",
				"烧烤",
				"辣"
			],
			"dislikes_food": [
				"清淡"
			],
			"likes_drinks": [
				"高酒精",
				"可加热",
				"辛",
				"提神"
			],
			"source": "mystia_official"
		},
		"char_koishi_th11": {
			"likes_food": [
				"流行厌恶",
				"咸",
				"甜",
				"生",
				"猎奇",
				"不可思议",
				"梦幻"
			],
			"dislikes_food": [],
			"likes_drinks": [
				"高酒精",
				"烧酒",
				"苦",
				"气泡"
			],
			"source": "mystia_official"
		},
		"char_komachi_th09": {
			"likes_food": [
				"烧烤",
				"肉",
				"下酒",
				"饱腹",
				"家常",
				"实惠"
			],
			"dislikes_food": [
				"小巧",
				"清淡"
			],
			"likes_drinks": [
				"高酒精",
				"烧酒",
				"啤酒",
				"直饮"
			],
			"source": "custom_supplement"
		},
		"char_kosuzu": {
			"likes_food": [
				"甜",
				"和风",
				"小巧",
				"文化底蕴",
				"家常",
				"不可思议"
			],
			"dislikes_food": [
				"重油",
				"汤羹"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加热",
				"甘",
				"水果"
			],
			"source": "custom_supplement"
		},
		"char_letty_th07": {
			"likes_food": [
				"凉爽",
				"甜",
				"小巧",
				"梦幻",
				"清淡"
			],
			"dislikes_food": [
				"灼热",
				"辣",
				"烧烤"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加冰",
				"甘"
			],
			"source": "custom_supplement"
		},
		"char_lily_th07": {
			"likes_food": [
				"甜",
				"果味",
				"小巧",
				"适合拍照",
				"梦幻",
				"素"
			],
			"dislikes_food": [
				"凉爽",
				"猎奇",
				"重油"
			],
			"likes_drinks": [
				"无酒精",
				"水果",
				"甘",
				"气泡"
			],
			"source": "custom_supplement"
		},
		"char_lunasa_th07": {
			"likes_food": [
				"西式",
				"清淡",
				"文化底蕴",
				"小巧",
				"家常"
			],
			"dislikes_food": [
				"猎奇",
				"辣",
				"燃起来了"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加热",
				"苦",
				"古典"
			],
			"source": "custom_supplement"
		},
		"char_lyrica_th07": {
			"likes_food": [
				"西式",
				"甜",
				"实惠",
				"小巧",
				"适合拍照",
				"不可思议"
			],
			"dislikes_food": [
				"昂贵",
				"重油"
			],
			"likes_drinks": [
				"低酒精",
				"鸡尾酒",
				"气泡",
				"现代",
				"甘"
			],
			"source": "custom_supplement"
		},
		"char_marisa_th06": {
			"likes_food": [
				"流行喜爱",
				"传说",
				"重油",
				"和风",
				"灼热",
				"菌类"
			],
			"dislikes_food": [
				"流行厌恶",
				"猎奇"
			],
			"likes_drinks": [
				"低酒精",
				"可加冰"
			],
			"source": "mystia_official"
		},
		"char_medicine_th09": {
			"likes_food": [
				"甜",
				"招牌",
				"适合拍照",
				"凉爽",
				"菌类",
				"小巧",
				"梦幻",
				"毒"
			],
			"dislikes_food": [
				"文化底蕴"
			],
			"likes_drinks": [
				"无酒精",
				"水果",
				"甘",
				"苦"
			],
			"source": "mystia_official"
		},
		"char_meiling_th06": {
			"likes_food": [
				"流行喜爱",
				"肉",
				"饱腹",
				"中华",
				"力量涌现"
			],
			"dislikes_food": [
				"流行厌恶",
				"西式",
				"猎奇",
				"果味"
			],
			"likes_drinks": [
				"可加热",
				"古典",
				"提神"
			],
			"source": "mystia_official"
		},
		"char_merlin_th07": {
			"likes_food": [
				"西式",
				"甜",
				"燃起来了",
				"大份",
				"适合拍照",
				"梦幻"
			],
			"dislikes_food": [
				"清淡",
				"小巧"
			],
			"likes_drinks": [
				"低酒精",
				"中酒精",
				"气泡",
				"水果",
				"甘",
				"提神"
			],
			"source": "custom_supplement"
		},
		"char_merry": {
			"likes_food": [
				"甜",
				"西式",
				"梦幻",
				"汤羹",
				"家常",
				"适合拍照"
			],
			"dislikes_food": [
				"猎奇",
				"辣",
				"生"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加热",
				"水果",
				"甘",
				"现代"
			],
			"source": "custom_supplement"
		},
		"char_minoriko_th10": {
			"likes_food": [
				"实惠",
				"家常",
				"饱腹",
				"甜",
				"烧烤"
			],
			"dislikes_food": [
				"重油",
				"山珍",
				"海味",
				"酸"
			],
			"likes_drinks": [
				"低酒精",
				"水果",
				"甘"
			],
			"source": "mystia_official"
		},
		"char_mokou_th06": {
			"likes_food": [
				"灼热",
				"果味",
				"烧烤",
				"辣",
				"燃起来了"
			],
			"dislikes_food": [
				"昂贵",
				"高级",
				"不可思议"
			],
			"likes_drinks": [
				"烧酒",
				"辛",
				"苦"
			],
			"source": "mystia_official"
		},
		"char_mystia_th08": {
			"likes_food": [
				"烧烤",
				"水产",
				"家常",
				"实惠",
				"下酒",
				"招牌"
			],
			"dislikes_food": [
				"肉",
				"猎奇"
			],
			"likes_drinks": [
				"低酒精",
				"中酒精",
				"可加热",
				"水果",
				"甘"
			],
			"source": "custom_supplement"
		},
		"char_n7k3uj": {
			"likes_food": [
				"实惠",
				"小巧",
				"清淡",
				"家常",
				"文化底蕴"
			],
			"dislikes_food": [
				"昂贵",
				"重油",
				"烧烤"
			],
			"likes_drinks": [
				"无酒精",
				"可加热",
				"直饮",
				"苦"
			],
			"source": "custom_supplement"
		},
		"char_nitori_th09": {
			"likes_food": [
				"水产",
				"高级",
				"下酒",
				"咸",
				"招牌",
				"猎奇"
			],
			"dislikes_food": [
				"素",
				"山珍",
				"文化底蕴"
			],
			"likes_drinks": [
				"中酒精",
				"高酒精",
				"清酒",
				"直饮"
			],
			"source": "mystia_official"
		},
		"char_parsee_th11": {
			"likes_food": [
				"流行厌恶",
				"肉",
				"咸",
				"鲜",
				"果味",
				"辣",
				"酸"
			],
			"dislikes_food": [
				"流行喜爱",
				"甜"
			],
			"likes_drinks": [
				"无酒精",
				"可加热",
				"直饮",
				"辛",
				"苦"
			],
			"source": "mystia_official"
		},
		"char_patchouli_th06": {
			"likes_food": [
				"高级",
				"西式",
				"甜",
				"适合拍照",
				"梦幻"
			],
			"dislikes_food": [
				"咸",
				"生",
				"灼热",
				"猎奇"
			],
			"likes_drinks": [
				"鸡尾酒",
				"利口酒",
				"气泡"
			],
			"source": "mystia_official"
		},
		"char_ran_th07": {
			"likes_food": [
				"大份",
				"高级",
				"传说",
				"重油",
				"山珍",
				"和风",
				"力量涌现",
				"不可思议"
			],
			"dislikes_food": [
				"水产",
				"清淡",
				"灼热",
				"小巧"
			],
			"likes_drinks": [
				"中酒精",
				"高酒精",
				"可加热",
				"清酒",
				"辛",
				"气泡",
				"提神"
			],
			"source": "mystia_official"
		},
		"char_reimu_th06": {
			"likes_food": [
				"流行喜爱",
				"实惠",
				"高级",
				"饱腹",
				"甜",
				"不可思议"
			],
			"dislikes_food": [
				"流行厌恶",
				"昂贵",
				"下酒"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加热"
			],
			"source": "mystia_official"
		},
		"char_reisen_th08": {
			"likes_food": [
				"家常",
				"山珍",
				"海味",
				"中华",
				"甜",
				"小巧",
				"特产"
			],
			"dislikes_food": [
				"昂贵",
				"不可思议"
			],
			"likes_drinks": [
				"高酒精",
				"可加热",
				"烧酒",
				"啤酒",
				"苦"
			],
			"source": "mystia_official"
		},
		"char_remilia_th06": {
			"likes_food": [
				"流行喜爱",
				"高级",
				"传说",
				"西式",
				"甜",
				"生"
			],
			"dislikes_food": [
				"实惠",
				"咸",
				"辣",
				"酸"
			],
			"likes_drinks": [
				"高酒精",
				"西洋酒",
				"水果",
				"甘",
				"古典"
			],
			"source": "mystia_official"
		},
		"char_renko": {
			"likes_food": [
				"西式",
				"家常",
				"实惠",
				"饱腹",
				"不可思议"
			],
			"dislikes_food": [
				"昂贵",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"苦",
				"提神",
				"现代"
			],
			"source": "custom_supplement"
		},
		"char_rin_th11": {
			"likes_food": [
				"流行喜爱",
				"水产",
				"海味",
				"鲜",
				"甜",
				"猎奇",
				"梦幻"
			],
			"dislikes_food": [
				"生",
				"灼热"
			],
			"likes_drinks": [
				"低酒精",
				"清酒",
				"水果"
			],
			"source": "mystia_official"
		},
		"char_rinnosuke_th06": {
			"likes_food": [
				"流行喜爱",
				"家常",
				"饱腹",
				"鲜"
			],
			"dislikes_food": [
				"流行厌恶",
				"重油",
				"下酒",
				"猎奇"
			],
			"likes_drinks": [
				"烧酒",
				"啤酒"
			],
			"source": "mystia_official"
		},
		"char_rumia_th06": {
			"likes_food": [
				"流行喜爱",
				"肉",
				"饱腹",
				"生",
				"招牌",
				"猎奇"
			],
			"dislikes_food": [
				"流行厌恶",
				"昂贵",
				"下酒"
			],
			"likes_drinks": [
				"苦",
				"气泡"
			],
			"source": "mystia_official"
		},
		"char_sakuya_th06": {
			"likes_food": [
				"西式",
				"肉",
				"高级",
				"水产",
				"中华",
				"小巧"
			],
			"dislikes_food": [
				"灼热",
				"重油"
			],
			"likes_drinks": [
				"无酒精",
				"西洋酒",
				"古典",
				"提神"
			],
			"source": "custom_supplement"
		},
		"char_sanae_x1": {
			"likes_food": [
				"流行喜爱",
				"家常",
				"和风",
				"甜",
				"适合拍照",
				"梦幻"
			],
			"dislikes_food": [
				"重油",
				"生",
				"灼热",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"清酒",
				"直饮",
				"水果",
				"甘",
				"苦",
				"气泡",
				"现代"
			],
			"source": "mystia_official"
		},
		"char_satori_th11": {
			"likes_food": [
				"家常",
				"甜",
				"力量涌现",
				"小巧",
				"梦幻",
				"特产"
			],
			"dislikes_food": [
				"大份",
				"肉",
				"山珍",
				"灼热",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"苦",
				"气泡",
				"提神"
			],
			"source": "mystia_official"
		},
		"char_shizuha_th10": {
			"likes_food": [
				"实惠",
				"甜",
				"凉爽",
				"力量涌现",
				"文化底蕴"
			],
			"dislikes_food": [
				"肉",
				"重油",
				"辣",
				"酸"
			],
			"likes_drinks": [
				"可加热",
				"清酒",
				"辛",
				"苦"
			],
			"source": "mystia_official"
		},
		"char_suika_th075": {
			"likes_food": [
				"流行喜爱",
				"肉",
				"下酒",
				"和风",
				"力量涌现",
				"小巧"
			],
			"dislikes_food": [
				"流行厌恶",
				"重油"
			],
			"likes_drinks": [
				"高酒精",
				"直饮"
			],
			"source": "mystia_official"
		},
		"char_suwako_th10": {
			"likes_food": [
				"家常",
				"和风",
				"实惠",
				"特产",
				"重油",
				"甜"
			],
			"dislikes_food": [
				"昂贵",
				"高级",
				"水产"
			],
			"likes_drinks": [
				"低酒精",
				"清酒",
				"甘",
				"古典"
			],
			"source": "custom_supplement"
		},
		"char_tewi_th08": {
			"likes_food": [
				"流行喜爱",
				"传说",
				"甜",
				"凉爽",
				"小巧",
				"梦幻"
			],
			"dislikes_food": [
				"流行厌恶",
				"重油",
				"山珍",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"水果",
				"甘"
			],
			"source": "mystia_official"
		},
		"char_th16_aunn": {
			"likes_food": [
				"和风",
				"家常",
				"饱腹",
				"肉",
				"实惠"
			],
			"dislikes_food": [
				"猎奇",
				"辣"
			],
			"likes_drinks": [
				"无酒精",
				"可加热",
				"甘"
			],
			"source": "custom_supplement"
		},
		"char_th16_eternity": {
			"likes_food": [
				"甜",
				"果味",
				"小巧",
				"梦幻",
				"素",
				"适合拍照"
			],
			"dislikes_food": [
				"凉爽",
				"猎奇",
				"辣"
			],
			"likes_drinks": [
				"无酒精",
				"水果",
				"甘",
				"气泡"
			],
			"source": "custom_supplement"
		},
		"char_th16_mai": {
			"likes_food": [
				"肉",
				"大份",
				"甜",
				"燃起来了",
				"力量涌现"
			],
			"dislikes_food": [
				"清淡",
				"素"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"气泡",
				"甘",
				"提神"
			],
			"source": "custom_supplement"
		},
		"char_th16_narumi": {
			"likes_food": [
				"清淡",
				"山珍",
				"和风",
				"文化底蕴",
				"特产"
			],
			"dislikes_food": [
				"重油",
				"饱腹"
			],
			"likes_drinks": [
				"低酒精",
				"中酒精",
				"可加冰",
				"直饮",
				"古典"
			],
			"source": "mystia_official"
		},
		"char_th16_nemuno": {
			"likes_food": [
				"山珍",
				"菌类",
				"家常",
				"饱腹",
				"实惠",
				"咸",
				"烧烤"
			],
			"dislikes_food": [
				"西式",
				"昂贵",
				"小巧"
			],
			"likes_drinks": [
				"中酒精",
				"高酒精",
				"烧酒",
				"直饮",
				"辛"
			],
			"source": "custom_supplement"
		},
		"char_th16_okina": {
			"likes_food": [
				"传说",
				"高级",
				"和风",
				"文化底蕴",
				"不可思议",
				"力量涌现"
			],
			"dislikes_food": [
				"实惠",
				"家常"
			],
			"likes_drinks": [
				"高酒精",
				"清酒",
				"古典",
				"直饮",
				"甘"
			],
			"source": "custom_supplement"
		},
		"char_th16_satono": {
			"likes_food": [
				"和风",
				"清淡",
				"小巧",
				"素",
				"文化底蕴",
				"甜"
			],
			"dislikes_food": [
				"重油",
				"大份",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"低酒精",
				"可加热",
				"提神",
				"苦"
			],
			"source": "custom_supplement"
		},
		"char_utsuho_th11": {
			"likes_food": [
				"肉",
				"重油",
				"咸",
				"灼热",
				"力量涌现",
				"辣"
			],
			"dislikes_food": [
				"清淡",
				"菌类"
			],
			"likes_drinks": [
				"中酒精",
				"可加热",
				"鸡尾酒"
			],
			"source": "mystia_official"
		},
		"char_wriggle_th08": {
			"likes_food": [
				"肉",
				"甜",
				"生",
				"猎奇"
			],
			"dislikes_food": [
				"素",
				"清淡",
				"凉爽"
			],
			"likes_drinks": [
				"低酒精",
				"可加冰"
			],
			"source": "mystia_official"
		},
		"char_yamame_th11": {
			"likes_food": [
				"流行喜爱",
				"鲜",
				"甜",
				"生",
				"适合拍照",
				"猎奇"
			],
			"dislikes_food": [
				"重油",
				"咸",
				"灼热"
			],
			"likes_drinks": [
				"低酒精",
				"中酒精",
				"啤酒",
				"甘"
			],
			"source": "mystia_official"
		},
		"char_youmu_th07": {
			"likes_food": [
				"家常",
				"清淡",
				"鲜",
				"力量涌现"
			],
			"dislikes_food": [
				"重油",
				"咸",
				"猎奇"
			],
			"likes_drinks": [
				"无酒精",
				"可加热",
				"水果"
			],
			"source": "mystia_official"
		},
		"char_yukari_th07": {
			"likes_food": [
				"家常",
				"高级",
				"传说",
				"适合拍照",
				"凉爽",
				"猎奇",
				"汤羹"
			],
			"dislikes_food": [
				"饱腹",
				"菌类"
			],
			"likes_drinks": [
				"中酒精",
				"高酒精",
				"烧酒",
				"古典"
			],
			"source": "mystia_official"
		},
		"char_yuugi_th11": {
			"likes_food": [
				"流行喜爱",
				"大份",
				"传说",
				"下酒",
				"和风",
				"招牌",
				"力量涌现",
				"燃起来了"
			],
			"dislikes_food": [
				"素",
				"猎奇",
				"小巧"
			],
			"likes_drinks": [
				"高酒精",
				"清酒",
				"啤酒",
				"古典"
			],
			"source": "mystia_official"
		},
		"char_yuuka_th06": {
			"likes_food": [
				"流行喜爱",
				"高级",
				"传说",
				"清淡",
				"西式",
				"不可思议",
				"梦幻",
				"特产"
			],
			"dislikes_food": [
				"饱腹",
				"和风",
				"咸",
				"灼热"
			],
			"likes_drinks": [
				"鸡尾酒",
				"西洋酒",
				"利口酒",
				"现代"
			],
			"source": "mystia_official"
		},
		"char_yuyuko_th07": {
			"likes_food": [
				"大份",
				"肉",
				"水产",
				"高级",
				"传说",
				"饱腹",
				"和风",
				"中华"
			],
			"dislikes_food": [
				"素",
				"清淡",
				"小巧"
			],
			"likes_drinks": [
				"高酒精",
				"可加冰",
				"鸡尾酒"
			],
			"source": "mystia_official"
		}
	}
}
