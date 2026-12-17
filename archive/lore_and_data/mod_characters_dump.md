# MOD 新增角色清单（运行时 CardDB.characters）

- 日期：2026-12-10
- 来源：游戏 mods/ 下已启用 MOD 挂载后的运行时 `CardDB.characters`。游戏日志与隔离探针一致：角色卡 69 = 原版 37 + MOD 新增 32（Mod扩展 characters 32）。
- 核对：32 张 MOD 卡的运行时字段与 MOD 包内的 32 份 source JSON 逐项一致（0 字段差异）；按 `card_id` 去掉原版 37 人得到本表。
- 来源归属：逐张按 `card_id` 在 MOD 包内的 `mods/characters/`、`mods/*/characters/`、`mods/*/cards/`、`mods/*/char_*.json` 找到对应 JSON，取所在 `.pck` 文件名为来源。
- 范围：只读探针；未改游戏文件或存档；不含本机路径。

| # | 来源 MOD | 角色 ID | 中文名 | 称号（T 档）/种族 | 常驻地点（bind_node · sub_location） | 性格/设定关键词 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 犬走椛MOD.pck | `char_015gjv` | 犬走椛 (Inubashiri Momiji) | T4·上位｜白狼（妖怪） | 妖怪之山 (Youkai Mountain) | 寡言忠诚的白狼妖怪；巡逻一板一眼，被夸会耳朵直抖，不擅闲聊却默默记人习惯。 |
| 2 | 朱鹭子MOD.pck | `char_8ais86` | 雾雨魔理沙 (Marisa Kirisame) | T1·顶尖人类魔法使｜人类魔法使 | —（bind_node 为空） | 空性格占位卡：沿用同名原版角色的名字与称号，未填写性格、地点与偏好。 |
| 3 | 东方沙盒_铃奈庵_小铃与阿求MOD.pck | `char_akyuu` | 稗田阿求 (Hieda no Akyuu) | T5·普通人｜人类（普通人） | 铃奈庵 · 铃奈庵·里间 | 过目不忘的稗田史官；体弱却埋首记录幻想乡历史，爱史料旧抄本与安静书库。 |
| 4 | 东方沙盒_东方风神录DLC.pck | `char_hina_th10` | 键山雏 (Kagiyama Hina) | T3·中坚｜厄神 | 妖怪之山 (Youkai Mountain) · 主区域·妖怪之山山脚的坡道（她总在那里一圈一圈地转） | 替人受厄的厄神；主动吸走别人的霉运，被道谢时认真说这是工作，爱干净护身符。 |
| 5 | 东方沙盒_今泉影狼MOD.pck | `char_kagerou_th14` | 今泉影狼 (Kagerou Imaizumi) | T3·中坚｜人狼 | 迷途竹林 (Bamboo Forest of the Lost) · 主区域·迷途竹林深处的竹丛（竹林里她能嗅到的地方） | 自尊心强的人狼；讨厌被当宠物逗弄，被逼急先低吼亮爪，对方退让便讪讪收手。 |
| 6 | 东方沙盒_东方风神录DLC.pck | `char_kanako_x1` | 八坂神奈子 (Kanako Yasaka) | T1·顶尖｜神明 | 守矢神社 (Moriya Shrine) · 主区域 | 从容的神明；说话慢、爱用比喻，看重信仰与御柱，喜烈酒与山风。 |
| 7 | 茨木华扇.pck | `char_kasen` | 茨木华扇 (Kasen Ibaraki) | T2·独臂仙人｜仙人 | 华扇宫 | 独臂仙人；住仙界宅邸，常下山说教帮忙，爱甜点、茶与听话的动物。 |
| 8 | 地灵殿dlc入口与地图丢失修复.pck | `char_kisume_th11` | 琪斯美 (Kisume) | T4·上位｜桶妖怪 | 地底·风穴入口 | 害羞的桶妖怪；习惯躲进桶里说话，被注视会往下缩，怕被嘲笑「桶妖怪」。 |
| 9 | 地灵殿dlc入口与地图丢失修复.pck | `char_koishi_th11` | 古明地恋 (Komeiji Koishi) | T1·规则系异常｜觉妖怪 | 地灵殿（地底） · 地灵殿·恋的房间 | 闭上第三只眼的觉妖怪；操纵无意识，行动先于自我，好奇心随意游走。 |
| 10 | 东方沙盒_铃奈庵_小铃与阿求MOD.pck | `char_kosuzu` | 本居小铃 (Motoori Kosuzu) | T5·普通人｜人类（普通人） | 铃奈庵 · 铃奈庵·店内 | 旧书店的书痴少女；能读外界书与妖怪书，对文字有近乎贪心的好奇。 |
| 11 | 东方沙盒_秘封俱乐部_莲子与梅莉MOD.pck | `char_merry` | 玛艾露贝莉·赫恩（梅莉） (Maribel Hearn) | T5·外界人类｜外界人类 | 人间之里 (Human Village) · 竹叶旅笼(客栈) | 能看见结界缝隙的外界大学生；直觉敏锐，常在梦中见到陌生地方。 |
| 12 | 东方沙盒_东方风神录DLC.pck | `char_minoriko_th10` | 秋穰子 (Aki Minoriko) | T4·上位｜丰收之神 | 妖怪之山 (Youkai Mountain) · 主区域·妖怪之山山脚的田埂（她总在稻穗与红薯田之间） | 丰收之神；先看有没有人饿着，遇到争执直接塞烤红薯，爱满田稻穗与蒸南瓜。 |
| 13 | 朱鹭子MOD.pck | `char_n7k3uj` | 朱鹭子 | T4·下位｜朱鹭妖怪 | 香霖堂 (Kourindou) · 主场景，场景房间 | 对书有超常执念的朱鹭妖怪；只想读而非强抢，怕生却一聊到书就健谈。 |
| 14 | 东方沙盒_河城荷取MOD.pck | `char_nitori_th09` | 河城荷取 (Nitori Kawashiro) | T2·超妖怪级技工｜河童 | 妖怪之山 (Youkai Mountain) · 主区域·玄武涧（妖怪之山山麓的溪谷、瀑布与水路工坊） | 工程师脑筋的河童技工；遇事先想拆开研究，说话带成本核算，爱机械、水流与黄瓜。 |
| 15 | 地灵殿dlc入口与地图丢失修复.pck | `char_parsee_th11` | 水桥帕露西 (Parsee Mizuhashi) | T3·中坚｜桥姬 | 旧地狱·街道 · 旧地狱·桥姬的桥头 | 坦率承认嫉妒的桥姬；嫉妒一切，爱听人讲幸福事，也爱看人恩爱。 |
| 16 | 东方沙盒_秘封俱乐部_莲子与梅莉MOD.pck | `char_renko` | 宇佐见莲子 (Renko Usami) | T5·外界人类｜外界人类 | 人间之里 (Human Village) · 竹叶旅笼(客栈) | 靠星象定位的外界大学生；爱星空、咖啡与可验证的怪谈，认真记录同伴的梦。 |
| 17 | 地灵殿dlc入口与地图丢失修复.pck | `char_rin_th11` | 火焰猫燐 (Rin Kaenbyou) | T2·强敌｜火焰猫 | 地灵殿（地底） · 地灵殿·灼热地狱遗址 | 嘴硬心软的火焰猫；用「喵」掩饰认真，爱鱼与晒太阳，怕听到有人说觉的坏话。 |
| 18 | 东方沙盒_东方风神录DLC.pck | `char_sanae_x1` | 东风谷早苗 (Sanae Kochiya) | T2·强敌｜现人神 | 守矢神社·参道 (Moriya Sando) · 主区域 | 热情到有点吵的现人神；见谁都先招呼，爱宣传神社、御神酒与现代小物。 |
| 19 | 地灵殿dlc入口与地图丢失修复.pck | `char_satori_th11` | 古明地觉 (Satori Komeiji) | T2·强敌｜觉妖怪 | 地灵殿（地底） · 地灵殿·觉的书斋 | 读心的觉妖怪；把嘴上的漂亮话当没听见，真正动容于心里没说出口的那句。 |
| 20 | 东方沙盒_东方风神录DLC.pck | `char_shizuha_th10` | 秋静叶 (Aki Shizuha) | T4·上位｜红叶之神 | 妖怪之山 (Youkai Mountain) · 主区域·妖怪之山的山腰（能看见整片红叶林的地方） | 从容偷懒的红叶之神；把跑腿交给妹妹，自称赏叶也是工作，爱满山红叶。 |
| 21 | 东方沙盒_东方风神录DLC.pck | `char_suwako_th10` | 泄矢诹访子 (Moriya Suwako) | T1·顶尖｜古神 | 洩矢之国 (Ex Land of Mori) · 主区域 | 装小孩的古神；谈信仰与土地时突然老成，爱青蛙与真心祭拜，绝不吃青蛙。 |
| 22 | 东方天空璋.pck | `char_th16_aunn` | 高丽野阿吽 (Aunn Komano) | T4·守护主场可抗衡 T3 的狛犬｜狛犬 | 博丽神社 (Hakurei Shrine) | 博丽神社的狛犬；由石像显形，爱巡视寺院、被夸不愧狛犬，把香客遗落物归位。 |
| 23 | 东方天空璋.pck | `char_th16_eternity` | 爱塔妮缇·拉尔瓦 (Eternity Larva) | T3·异变暴走时的上位妖精｜妖精 | 雾之湖畔 (Misty Lake) | 温厚的妖精；被异变之力强化后把盛夏繁盛当庆典，爱花蜜与和妖精玩耍。 |
| 24 | 东方天空璋.pck | `char_th16_mai` | 丁礼田舞 (Mai Teireida) | T3·隐岐奈的童子｜童子 | 后户之国（th16_backdoor；无地点卡） | 隐岐奈的童子；与里乃搭档，在背后起舞引出生命力，爱热闹的舞与被师父夸奖。 |
| 25 | 东方天空璋.pck | `char_th16_narumi` | 矢田寺成美 (Narumi Yatadera) | T3·魔法之森的地藏魔法使｜地藏（魔像） | 魔法之森 (Forest of Magic) | 石地藏化成的魔像；在魔法之森为旅人祈福，爱安静森林与听外面的见闻。 |
| 26 | 东方天空璋.pck | `char_th16_nemuno` | 坂田合欢 (Nemuno Sakata) | T3·山中私人领地的山姥｜山姥 | 妖怪之山 (Youkai Mountain) | 独居山中的山姥；说话带乡音直来直去，爱打理仓场晒山货，对懂事的孩子心软。 |
| 27 | 东方天空璋.pck | `char_th16_okina` | 摩多罗隐岐奈 (Okina Matara) | T0·绝对秘神·幻想乡贤者｜秘神 | 后户之国（th16_backdoor；无地点卡） | 在万物背后开门的绝对秘神；幻想乡贤者之一，爱盛大登场与被记住。 |
| 28 | 东方天空璋.pck | `char_th16_satono` | 尔子田里乃 (Satono Nishida) | T3·隐岐奈的童子｜童子 | 后户之国（th16_backdoor；无地点卡） | 隐岐奈的童子；与舞搭档，以背后舞蹈引出精神能量，爱整齐舞步与记笔记。 |
| 29 | 朱鹭子MOD.pck | `char_u4xul0` | 森近霖之助 (Rinnosuke Morichika) | T4·非战斗半妖鉴赏家｜半妖 | —（bind_node 为空） | 空性格占位卡：沿用同名原版角色的名字与称号，未填写性格、地点与偏好。 |
| 30 | 地灵殿dlc入口与地图丢失修复.pck | `char_utsuho_th11` | 灵乌路空 (Utsuho Reiuji) | T1·顶尖｜地狱鸦 | 地灵殿（地底） · 地灵殿·核融合炉 | 说话大声直率的地狱鸦；想到什么说什么，爱亮闪闪的东西与热汤，怕黑。 |
| 31 | 地灵殿dlc入口与地图丢失修复.pck | `char_yamame_th11` | 黑谷山女 (Yamame Kurodani) | T4·上位｜土蜘蛛 | 地底·风穴入口 | 怕被嫌脏的土蜘蛛；先自己说身上有土，爱编织与干燥洞窟，恨被驱赶。 |
| 32 | 地灵殿dlc入口与地图丢失修复.pck | `char_yuugi_th11` | 星熊勇仪 (Yuugi Hoshiguma) | T2·强敌｜鬼 | 旧地狱·街道 · 旧地狱·鬼之酒馆 | 豪爽的鬼；爱喝酒比力气，直来直去，讨厌背后算计与赖账。 |

说明：

- 东方天空璋.pck 另带 `mods/th16/cards/char_lily_th07.json`（原版 char_lily_th07 的调整），ID 属于原版 37，不计入新增。
- `char_8ais86`、`char_u4xul0` 是朱鹭子MOD 自带的空性格占位卡（名字沿用魔理沙/霖之助），CardDB 计入 32，故照录。
- 部分 MOD 卡缺少 `sub_location` / `trade_preference`，完整 JSON 中记 null；朱鹭子MOD 的部分卡 `likes_dislikes_and_habits` 为空对象。
- `bind_node`：`kasen_palace` 取扇 MOD 自带地点卡名（华扇宫）；`th16_backdoor` 无地点卡，按卡面文本标为后户之国；两张占位卡 `bind_node` 为空。
- 称号取 `power_tier` 括号前原文（`_` 显示为 `·`）；种族按原卡文字提炼；常驻地点是卡片绑定地点，不代表全天在场或实际住所。
- 完整原文见 `mod_characters_full.json`，原版 37 人见 `vanilla_characters_full.json`。

