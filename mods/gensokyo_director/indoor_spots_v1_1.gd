extends RefCounted
## gensokyo-director v1.1 三态室内地点精确白名单（严格对齐 SPEC.md §3.2）
## 可直接并入 mods/gensokyo_director/world.gd 或由 world.gd preload 引用。

const INDOOR_NODES: Dictionary = {
	"kourindou": true,
	"scarlet_devil_mansion_interior": true,
}

const PRIVATE_ROOMS: Dictionary = {
	"私宅主卧": true,
	"八云紫的方格天顶寝殿": true,
	"蓬莱山辉夜的深闺奥座敷": true,
	"幽幽子的本殿私室": true,
	"蕾米莉亚的馆主私室": true,
	"禁忌地下室": true,
	"巫女后堂起居室": true,
	"铃仙的侍从居室": true,
	"妖梦的侍从居室": true,
	"八云蓝的式神居室": true,
	"咲夜的侍从室": true,
	"美铃的休息室": true,
	"八意永琳的私人书斋与秘药库": true,
	"映姬的彼岸静室": true,
	"地灵殿·觉的书斋": true,
	"地灵殿·恋的房间": true,
}

const PRIVATE_KEYWORDS: Array[String] = [
	"私室", "卧室", "主卧", "寝室", "闺房", "寝殿",
]

const BATH_SPOTS_PUBLIC: Dictionary = {
	"村中汤屋·大众浴池": true,
	"山麓秘汤野温泉": true,
}

const BATH_SPOTS_PRIVATE: Dictionary = {
	"村中汤屋·贷切私汤": true,
	"私宅汤池": true,
}

const BATH_SPOTS_INDOOR: Dictionary = {
	"村中汤屋·大众浴池": true,
	"村中汤屋·贷切私汤": true,
	"私宅汤池": true,
	"山麓秘汤野温泉": true,
	"村中汤屋": true,
}

const LODGING_INDOOR_SPOTS: Dictionary = {
	"永远亭客卿居室": true,
	"白玉楼客卿居室": true,
	"八云古宅客卿房": true,
	"神社偏院厢房": true,
	"红魔馆二楼客房": true,
	"旅笼客房": true,
	"私宅客用厢房": true,
	"私宅偏房": true,
	"私宅厨房": true,
	"私宅茶室与书阁": true,
	"私宅长子房": true,
	"私宅次子房": true,
}

const PUBLIC_INDOOR_SPOTS: Dictionary = {
	"香霖堂店内": true,
	"寺子屋": true,
	"寺子屋后堂书斋": true,
	"竹叶旅笼(客栈)": true,
	"万屋杂货农具铺": true,
	"鹤屋吴服店(裁缝)": true,
	"雀桥团子茶屋与食堂": true,
	"村口豆腐坊": true,
	"村长宅邸": true,
	"蓬莱药局诊疗室与药膳房": true,
	"白玉楼本殿回廊与厨房": true,
	"艮之境·古宅客堂与膳房": true,
	"橙的遮风旧屋与冬日被炉": true,
	"一楼大厅与厨房": true,
	"地下大图书馆": true,
	"二楼红毯长廊": true,
	"雾雨魔法店": true,
	"玛格特洛依德邸": true,
	"林间空地的奇怪木屋": true,
	"竹林隐居小屋": true,
	"琪露诺的小冰屋": true,
	"废弃洋馆": true,
	"花田深处的洋馆": true,
	"小町的渡口木屋": true,
	"文文的山腰取材室": true,
	"是非曲直厅大殿": true,
	"华扇宫正殿": true,
	"铃奈庵·店内": true,
	"铃奈庵·里间": true,
	"鬼之酒馆": true,
	"地灵殿·大厅": true,
}

const OUTDOOR_EXPLICIT_SPOTS: Dictionary = {
	"我的私宅院落": true,
}

const INDOOR_LIGHT_HINT: String = "此刻在室内，按她的性格与能力自然进场，不要无交代直接站在屋里。"

static func is_bath_same_gender_spot(sub_spot: String) -> bool:
	var s := sub_spot.strip_edges()
	return BATH_SPOTS_PUBLIC.has(s) or BATH_SPOTS_PRIVATE.has(s)

static func classify_indoor_state(node_id: String, sub_spot: String) -> String:
	var s := sub_spot.strip_edges()
	if s == "" or s == "主区域":
		return "indoor" if INDOOR_NODES.has(node_id) else "outdoor"
	if OUTDOOR_EXPLICIT_SPOTS.has(s):
		return "outdoor"
	if PRIVATE_ROOMS.has(s) or BATH_SPOTS_INDOOR.has(s) or LODGING_INDOOR_SPOTS.has(s) or PUBLIC_INDOOR_SPOTS.has(s):
		return "indoor"
	for kw: String in PRIVATE_KEYWORDS:
		if s.find(kw) != -1:
			return "indoor"
	return "unknown"
