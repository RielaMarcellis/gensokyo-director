# 游戏内嵌 CardDB.characters 角色卡字段与全角色清单

- 日期：2026-12-10
- 数据源：从游戏可执行文件内嵌的 PCK 挂载项目后，在 Godot 4.7.2 headless 中实例化 `CardDB` 并读取 `CardDB.characters`（启动完成后读取）。
- 规模：共 37 张角色卡。另与 PCK 内 `data/characters/*.json` 的 37 份角色卡逐项比对：ID、`card_id`、全部顶层字段与值 37/37 一致，0 差异。
- 范围：只读探针；未改动游戏文件或存档。本文不含本机路径、账号或存档信息。

## 1. 字段清单

### 1.1 全角色共有字段（37/37）

| 字段 | 类型 | 覆盖 | 含义 |
| --- | --- | --- | --- |
| `card_id` | String | 37/37 | 角色卡 ID，与字典键及 data/characters 文件名一致（如 char_reimu_th06） |
| `card_type` | String | 37/37 | 固定为 "character" |
| `name` | String | 37/37 | 角色名（中文，部分附罗马字） |
| `appearance` | String | 37/37 | 外貌描写 |
| `bind_node` | String | 37/37 | 绑定地点 node_id，取 17 个地点之一 |
| `power_tier` | String | 37/37 | "T?_称号（能力/定位说明）"；T 档前缀照录原文 |
| `persona_rules` | Array[String] | 37/37 | 性格与设定规则条目，每卡多条纯文本 |
| `likes_dislikes_and_habits` | Dictionary | 37/37 | 子键 likes / dislikes / daily_habits，均为 String |
| `trade_preference` | String | 37/37 | 交易偏好文本 |

`likes_dislikes_and_habits` 的三个子键在 37 张卡中全部存在：`likes`、`dislikes`、`daily_habits`，值均为 String。

### 1.2 非全员字段

| 字段 | 类型 | 覆盖 | 说明 |
| --- | --- | --- | --- |
| `affection_stage_caps` | Dictionary | 36/37 | 好感阶段上限；键名形如 cap_20_labor、cap_45_money（随角色不同）；缺 `char_rumia_th06` |
| `affection_attitude_tiers` | Dictionary | 36/37 | 好感态度档位；键名形如 minus_35_to_minus_50_nemesis、0_to_19_stranger、85_to_100_devotion；缺 `char_rumia_th06` |
| `spellcard_and_combat_rules` | Dictionary | 36/37 | 符卡与战斗规则；常见子键 preferred_stat、signature_spellcards（随角色不同）；缺 `char_rinnosuke_th06` |
| `sub_location` | String | 31/37 | 卡内子地点/具体场所的文本描述；缺 `char_daiyousei_th06`、`char_meiling_th06`、`char_reimu_th06`、`char_rinnosuke_th06`、`char_rumia_th06`、`char_yuuka_th06` |

### 1.3 单卡专属字段（33 个 1/37，另有 1 个 2/37）

这些字段只出现在个别角色卡上，是逐卡写的机制/剧情块；键名与键内结构随角色不同。

| 字段 | 类型 | 拥有角色（ID） |
| --- | --- | --- |
| `affection_deduction_and_grudge` | Dictionary | 露米娅 (Rumia)（`char_rumia_th06`） |
| `bakeneko_and_shikigami_mechanics` | Dictionary | 橙 (Chen)（`char_chen_th07`） |
| `bamboo_patience_and_interactions` | Dictionary | 藤原妹红 (Fujiwara no Mokou)（`char_mokou_th06`） |
| `basement_entry_and_survival_check` | Dictionary | 芙兰朵露·斯卡蕾特 (Flandre Scarlet)（`char_flandre_th06`） |
| `boundary_and_meta_mechanics` | Dictionary | 八云紫 (Yukari Yakumo)（`char_yukari_th07`） |
| `bunbunmaru_press_and_wind_mechanics` | Dictionary | 射命丸文 (Aya Shameimaru)（`char_aya_th09`） |
| `crime_and_pocketwatch_red_line` | String | 十六夜咲夜 (Izayoi Sakuya)（`char_sakuya_th06`） |
| `dark_thread_mechanics` | Dictionary | 十六夜咲夜 (Izayoi Sakuya)（`char_sakuya_th06`） |
| `doll_atelier_and_magician_ascension_mechanics` | Dictionary | 爱丽丝·玛格特洛依德 (Alice Margatroid)（`char_alice_th07`） |
| `escape_and_interaction_rules` | Dictionary | 琪露诺 (Cirno)（`char_cirno_th06`） |
| `eternity_blessing_and_neet_princess_mechanics` | Dictionary | 蓬莱山辉夜 (Kaguya Houraisan)（`char_kaguya_th08`） |
| `fatal_flower_red_line` | String | 风见幽香 (Yuuka Kazami)（`char_yuuka_th06`） |
| `half_phantom_and_gardener_mechanics` | Dictionary | 魂魄妖梦 (Youmu Konpaku)（`char_youmu_th07`） |
| `hourai_medicine_and_ascension_mechanics` | Dictionary | 八意永琳 (Eirin Yagokoro)（`char_eirin_th08`） |
| `identity_based_interactions` | Dictionary | 上白泽慧音 (Keine Kamishirasawa)（`char_keine_th06`） |
| `interaction_and_red_lines` | Dictionary | 博丽灵梦 (Reimu Hakurei)（`char_reimu_th06`） |
| `izakaya_and_night_blindness_mechanics` | Dictionary | 米斯蒂娅·萝蕾拉 (Mystia Lorelei)（`char_mystia_th08`） |
| `jyouhari_mirror_and_jizo_heart_mechanics` | Dictionary | 四季映姬 (Shikieiki Yamaxanadu)（`char_eiki_th09`） |
| `library_red_line` | String | 帕秋莉·诺蕾姬 (Patchouli Knowledge)（`char_patchouli_th06`） |
| `lunar_deserter_and_wavelength_mechanics` | Dictionary | 铃仙·优昙华院·因幡 (Reisen Udongein Inaba)（`char_reisen_th08`） |
| `ninetails_and_aburaage_mechanics` | Dictionary | 八云蓝 (Ran Yakumo)（`char_ran_th07`） |
| `oni_drinking_and_density_mechanics` | Dictionary | 伊吹萃香 (Suika Ibuki)（`char_suika_th075`） |
| `poison_body_and_forsaken_memory_mechanics` | Dictionary | 梅蒂欣·梅兰可莉 (Medicine Melancholy)（`char_medicine_th09`） |
| `progressive_interaction_unlocks` | Dictionary | 露米娅 (Rumia)（`char_rumia_th06`） |
| `red_line_punishment` | String | 红美铃 (Hong Meiling)（`char_meiling_th06`） |
| `red_lines_and_ex_easter_egg` | Dictionary | 露米娅 (Rumia)（`char_rumia_th06`） |
| `saigyou_ayakashi_and_gourmet_mechanics` | Dictionary | 西行寺幽幽子 (Yuyuko Saigyouji)（`char_yuyuko_th07`） |
| `shinigami_slacking_and_distance_mechanics` | Dictionary | 小野塚小町 (Komachi Onozuka)（`char_komachi_th09`） |
| `spring_warmth_and_yuuka_synergy` | Dictionary | 莉莉霍瓦特 (Lily White)（`char_lily_th07`） |
| `theft_and_crime_escalation` | Dictionary | 森近霖之助 (Rinnosuke Morichika)（`char_rinnosuke_th06`） |
| `theft_and_reverse_scale` | Dictionary | 雾雨魔理沙 (Marisa Kirisame)（`char_marisa_th06`） |
| `vampire_wrath_red_line` | String | 蕾米莉亚·斯卡蕾特 (Remilia Scarlet)（`char_remilia_th06`） |
| `visit_and_repeat_patience` | String | 露米娅 (Rumia)（`char_rumia_th06`） |
| `dark_thread_clues` | Dictionary | 红美铃 (Hong Meiling)（`char_meiling_th06`）、蕾米莉亚·斯卡蕾特 (Remilia Scarlet)（`char_remilia_th06`） |

### 1.4 指定类别核对

- **性格：有。** `persona_rules`（Array[String]，37/37）逐条写性格与设定；`likes_dislikes_and_habits`、`trade_preference` 也承载性格侧面。
- **标签：无。** 全字段并集里没有 `tags`/`labels` 之类的键；37 张卡逐卡检查也没有 `tags`。
- **阵营：无独立字段。** 没有 `faction`/`camp`/阵营键；文本里出现的隶属关系（如是非曲直厅、红魔馆、永远亭、白玉楼）只是叙述，不是可取值字段。
- **种族：无独立字段。** 没有 `race`/`species` 键；种族与身份写在 `power_tier`、`persona_rules` 等文本里（如“魔法使”“鸦天狗”“阎魔”）。
- **常驻地点：有。** `bind_node`（String，37/37）是地点 node_id；31/37 另有 `sub_location` 文本子地点。`bind_node` 是卡片绑定地点，不等于全天在场或实际住所。
- **日程/偏好：无结构化日程字段。** `likes_dislikes_and_habits.daily_habits` 是文本作息描述（部分卡含 `06:00~17:59` 之类时间窗）；`likes`/`dislikes`/`trade_preference` 是偏好文本；没有 timetable/schedule 这类结构化时间表键。
- **其他结构化块：** `affection_stage_caps`、`affection_attitude_tiers`、`spellcard_and_combat_rules` 是键值文本块，不是数值表；单卡专属字段同理。

字段并集共 47 个：37/37 的 9 个，36/37 的 3 个，31/37 的 1 个，2/37 的 1 个，1/37 的 33 个。

## 2. 全部 37 张角色卡

| # | 角色 ID | 中文名 | 称号（T 档）/种族 | 常驻地点（bind_node · sub_location） | 性格/设定关键词 |
| --- | --- | --- | --- | --- | --- |
| 1 | `char_alice_th07` | 爱丽丝·玛格特洛依德 (Alice Margatroid) | T1·七色的人偶师｜魔法使（人类修行而成） | 魔法之森 (Forest of Magic) · 玛格特洛依德邸 (Margatroid Mansion) | 寡言独居的人偶师；怕输要面子、从不使出全力；收集古董人偶与魔法书。 |
| 2 | `char_aya_th09` | 射命丸文 (Aya Shameimaru) | T1·传统的幻想记者｜鸦天狗 | 妖怪之山 (Youkai Mountain) · 主区域·山麓树海与玄武涧溪谷 | 头脑机敏的鸦天狗记者；对强者恭谨、对弱者强硬，爱八卦，信奉没事件就自己制造事件。 |
| 3 | `char_chen_th07` | 橙 (Chen) | T3·八云蓝的化猫式神｜化猫（式神） | 迷途之家 (Mayohiga) · 主区域·红鸟居与荒村猫乐园 | 孩子气的化猫式神；单纯好动，想当猫群首领却总失败，怕水，爱木天蓼与烤鱼。 |
| 4 | `char_cirno_th06` | 琪露诺 (Cirno) | T3·湖畔妖精领袖｜妖精 | 雾之湖畔 (Misty Lake) · 湖畔不融小冰屋 (Cirno's Igloo) | 自称最强的湖畔妖精；莽撞好战、头脑简单，爱冻青蛙与甜刨冰，睡觉时碰她会冻伤。 |
| 5 | `char_daiyousei_th06` | 大妖精 (Daiyousei) | T3·上位自然妖精｜妖精 | 雾之湖畔 (Misty Lake) | 温柔谨慎的上位妖精；常替冒失同伴收拾残局，察觉危险就拉着同伴逃跑。 |
| 6 | `char_eiki_th09` | 四季映姬 (Shikieiki Yamaxanadu) | T0·乐园的最高裁判长｜阎魔（原·地藏） | 三途河畔 (Sanzu River) · 彼岸花原与是非曲直厅外庭 | 公正严谨的说教型阎魔；原为地藏，爱唠叨却句句为对方着想，休假时也温柔待人。 |
| 7 | `char_eirin_th08` | 八意永琳 (Eirin Yagokoro) | T0·规格外绝凶｜月之贤者 | 永远亭 (Eientei) · 蓬莱药局诊疗室与药膳房 | 深不可测的月之贤者兼药师；亲切诊治、不重药费，因缺少地上常识而言行难懂。 |
| 8 | `char_flandre_th06` | 芙兰朵露·斯卡蕾特 (Flandre Scarlet) | T0·毁灭一切的禁忌恶魔之妹｜吸血鬼 | 红魔馆内部 (Scarlet Devil Mansion Interior) · 最深层·禁忌地下室 (Forbidden Deep Basement) | 自愿宅居地下室的吸血鬼之妹；天真好奇、极爱姐姐，握拳即可粉碎万物。 |
| 9 | `char_kaguya_th08` | 蓬莱山辉夜 (Kaguya Houraisan) | T1·永远与须臾的蓬莱公主｜月之公主 | 永远亭 (Eientei) · 蓬莱山辉夜的深闺奥座敷 | 骄奢悠闲的蓬莱公主；好客健谈、爱炫耀秘宝与盆栽，熬夜打游戏，常找妹红决斗。 |
| 10 | `char_keine_th06` | 上白泽慧音 (Keine Kamishirasawa) | T2·上位半兽守护者｜半白泽 | 人间之里 (Human Village) · 寺子屋 (Terakoya School) | 固执认真的半白泽女教师；极重礼数，讨厌不打招呼的人，对捣乱学生施头槌。 |
| 11 | `char_koakuma_th06` | 小恶魔 (Koakuma) | T3·低阶使魔类恶魔｜恶魔（使魔） | 红魔馆内部 (Scarlet Devil Mansion Interior) · 地下大图书馆 (Underground Great Library) | 任性爱恶作剧的低阶恶魔；在红魔馆完全自由，常冲动行事，喜欢捉弄迷路生客。 |
| 12 | `char_komachi_th09` | 小野塚小町 (Komachi Onozuka) | T2·三途河的引航人｜死神 | 三途河畔 (Sanzu River) · 主区域·中有之道与三途河渡口 | 阳光豪迈的地狱死神；爱聊天说笑、专业磨洋工，常溜去晒太阳睡午觉，怕被上司抓包。 |
| 13 | `char_letty_th07` | 蕾蒂·霍瓦特洛克 (Letty Whiterock) | T3·冬之遗忘物｜雪女（妖怪） | 雾之湖畔 (Misty Lake) · 主区域 | 只在冬天活跃的雪女妖怪；寒冬令她幸福，春天一到便忧郁，躲进阴处睡过春夏秋三季。 |
| 14 | `char_lily_th07` | 莉莉霍瓦特 (Lily White) | T4·上位·运送春天的妖精｜妖精 | 妖怪之山 (Youkai Mountain) · 主区域·山麓树海与玄武涧溪谷 | 纯真无害的报春妖精；察觉初春征兆就兴奋地撒庆贺弹幕，经过处春暖花开。 |
| 15 | `char_lunasa_th07` | 露娜萨·普莉兹姆利巴 (Lunasa Prismriver) | T3·骚灵乐团领队兼小提琴手｜骚灵 | 雾之湖畔 (Misty Lake) · 废弃洋馆 (Abandoned Western Mansion) | 冷静少言的骚灵乐团领队；优等生类型，讨厌拐弯抹角，坦率老实易被骗，被逼急会大吵。 |
| 16 | `char_lyrica_th07` | 莉莉卡·普莉兹姆利巴 (Lyrica Prismriver) | T3·骚灵乐团键盘手｜骚灵 | 雾之湖畔 (Misty Lake) · 废弃洋馆 (Abandoned Western Mansion) | 聪明世故的骚灵键盘手；最像人类、最好沟通，爱省力占便宜，常怂恿姐姐出头。 |
| 17 | `char_marisa_th06` | 雾雨魔理沙 (Marisa Kirisame) | T1·顶尖人类魔法使｜人类魔法使 | 魔法之森 (Forest of Magic) · 雾雨魔法店 (Kirisame Magic Shop) | 爽朗洒脱的人类魔法使；爱开玩笑又本性正直，收集魔导书，热衷高火力魔法。 |
| 18 | `char_medicine_th09` | 梅蒂欣·梅兰可莉 (Medicine Melancholy) | T3·小小的甜蜜毒药｜妖怪（人偶） | 无名之丘 (Nameless Hill) · 主区域·丘麓荒径与外围花畔 | 稚嫩偏执的人偶妖怪；讨厌人类、念叨解放人偶，不知手下留情，爱铃兰与甜点。 |
| 19 | `char_meiling_th06` | 红美铃 (Hong Meiling) | T2·万能型华人武术妖怪｜妖怪（武术家） | 红魔馆正门 (Scarlet Devil Mansion Gate) | 亲切健谈的红魔馆门卫；爱摸鱼午睡，只要不硬闯就不袭击人，喜欢肉包与漫画。 |
| 20 | `char_merlin_th07` | 梅露兰·普莉兹姆利巴 (Merlin Prismriver) | T3·骚灵乐团小号手｜骚灵 | 雾之湖畔 (Misty Lake) · 废弃洋馆 (Abandoned Western Mansion) | 开朗到狂躁的骚灵小号手；情绪起伏剧烈，爱祭典与 C 位演出，偶尔冒出电波台词。 |
| 21 | `char_mokou_th06` | 藤原妹红 (Fujiwara no Mokou) | T1·蓬莱不死人｜蓬莱人 | 迷途竹林 (Bamboo Forest of the Lost) · 竹林隐居小屋 (Mokou's Hut) | 沉默慢热的蓬莱人；独居竹林、对生人绝口不提身世，爱听旅人讲家常与炭烤竹笋。 |
| 22 | `char_mystia_th08` | 米斯蒂娅·萝蕾拉 (Mystia Lorelei) | T3·夜雀妖怪兼烧烤屋台老板娘｜夜雀妖怪 | 兽道 (Beast Path) · 夜雀的红灯笼屋台 (Mystia's Lamprey Cart) | 图财不害命的夜雀歌姬；夜间用歌声令人夜盲，诱客买烤八目鳗，爱赚钱与听众。 |
| 23 | `char_patchouli_th06` | 帕秋莉·诺蕾姬 (Patchouli Knowledge) | T1·红魔馆的头脑·七曜大魔女｜魔女（魔法使） | 红魔馆内部 (Scarlet Devil Mansion Interior) · 地下大图书馆 (Underground Great Library) | 阴沉少言的七曜魔女；足不出户、求知欲极强，偏信书本，爱古书与红茶。 |
| 24 | `char_ran_th07` | 八云蓝 (Ran Yakumo) | T1·八云紫的九尾狐式神｜九尾狐（式神） | 迷途之家 (Mayohiga) · 艮之境·古宅客堂与膳房 | 温和稳重的九尾狐式神；知礼守信、耻于偷盗，替主人包揽杂务，爱油炸豆腐与算学。 |
| 25 | `char_reimu_th06` | 博丽灵梦 (Reimu Hakurei) | T0·规格外绝凶｜人类（巫女） | 博丽神社 (Hakurei Shrine) | 悠闲散漫的乐天巫女；讨厌修行，凭强运直觉行事，爱塞钱、茶点与热闹宴会。 |
| 26 | `char_reisen_th08` | 铃仙·优昙华院·因幡 (Reisen Udongein Inaba) | T2·狂气的赤眼月兔｜月兔 | 永远亭 (Eientei) · 蓬莱药局诊疗室与药膳房 | 稳重老实的月兔劳模；永远亭的常识人吐槽役，常被捉弄，压力大，怕陷阱。 |
| 27 | `char_remilia_th06` | 蕾米莉亚·斯卡蕾特 (Remilia Scarlet) | T0·永远鲜红的幼月·红魔馆之主｜吸血鬼 | 红魔馆内部 (Scarlet Devil Mansion Interior) · 二楼馆主室与露台 (Second Floor Chamber & Balcony) | 幼稚任性的红魔馆之主；高傲自我中心、好奇心旺盛，死不承认睡棺材，重收藏与红茶。 |
| 28 | `char_rinnosuke_th06` | 森近霖之助 (Rinnosuke Morichika) | T4·非战斗半妖鉴赏家｜半妖 | 香霖堂 (Kourindou) | 淡定旁观的半妖店主；足不出户、眼力毒辣，爱推演道具哲学，固定阅读天狗的报纸。 |
| 29 | `char_rumia_th06` | 露米娅 (Rumia) | T3·低阶食人妖怪｜妖怪 | 兽道 (Beast Path) | 呆头呆脑的食人妖怪；爱摆十字姿势说『是～这～样～吗～』，看人先想能不能吃。 |
| 30 | `char_sakuya_th06` | 十六夜咲夜 (Izayoi Sakuya) | T1·完美潇洒的时间女仆长｜人类 | 红魔馆内部 (Scarlet Devil Mansion Interior) · 一楼大厅、宴会厅与厨房 (Main Hall & Kitchen) | 潇洒干练的人类女仆长；包吃住便满足，操纵时间，偶有天然脱线冷幽默。 |
| 31 | `char_suika_th075` | 伊吹萃香 (Suika Ibuki) | T0·小小的百鬼夜行｜鬼族 | 博丽神社 (Hakurei Shrine) · 主区域 | 开朗豪迈的鬼；嗜酒好宴会与光明正大的比试，爱捉弄人，兴头上自称本大爷。 |
| 32 | `char_tewi_th08` | 因幡帝 (Tewi Inaba) | T3·幸运的古参腹黑白兔｜妖怪兔 | 永远亭 (Eientei) · 主区域·永远亭正门与捣药中庭 | 奸诈狡猾的妖怪兔首领；爱挖坑恶作剧与开运生意，冲动且毫无内疚感。 |
| 33 | `char_wriggle_th08` | 莉格露·奈特巴格 (Wriggle Nightbug) | T3·暗中蠢动的光之虫｜萤火虫妖怪 | 太阳花田 (Garden of the Sun) · 主区域 | 傻乎乎的萤火虫妖怪；自称虫王吓唬人，为虫族地位不平，怕冷，爱树汁蜜糖。 |
| 34 | `char_youmu_th07` | 魂魄妖梦 (Youmu Konpaku) | T2·半人半灵的二刀流剑士｜半人半灵 | 冥界·白玉楼 (Hakugyokurou) · 白玉楼枯山水庭院与樱庭 | 率直死板的半人半灵剑士；认真刻苦、禁不起玩笑，怕鬼故事与黑暗，酒量极差。 |
| 35 | `char_yukari_th07` | 八云紫 (Yukari Yakumo) | T0·规格外绝凶｜妖怪（贤者） | 迷途之家 (Mayohiga) · 八云紫的方格天顶寝殿 | 神出鬼没的妖怪贤者；优雅外表下行为难测，深爱并守护幻想乡，昼睡夜游。 |
| 36 | `char_yuuka_th06` | 风见幽香 (Yuuka Kazami) | T0·妖怪中的妖怪｜妖怪 | 太阳花田 (Garden of the Sun) | 绅士优雅的远古大妖怪；极少离开花田，以四季花开为目标，爱顶级红茶与不屈的强者。 |
| 37 | `char_yuyuko_th07` | 西行寺幽幽子 (Yuyuko Saigyouji) | T0·规格外绝凶｜亡灵 | 冥界·白玉楼 (Hakugyokurou) · 白玉楼本殿回廊与厨房 | 笑眯眯的亡灵大小姐；慢性子、说话云山雾罩，实则大智若愚，爱美食美酒与逗弄妖梦。 |

说明：

- `称号` 取 `power_tier` 括号前的原文（`_` 显示为 `·`）；T0~T4 为原卡战力量级前缀，原文另以 T5 指凡人档。
- `种族` 是从卡片原文提炼的身份描述，不是字段取值；`阵营` 无原生字段，故表中不列。
- `常驻地点` 由 `bind_node` 对应 17 个地点的 `node_id`→`name` 映射得到；`·` 后为 `sub_location` 原文（无则省略）。这是卡片绑定地点，不代表全天在场或实际住所。
- 性格/设定关键词为一行摘要，每条只取该卡原文可支撑的内容；完整原文见 `persona_rules` 等字段。

