extends RefCounted
## 只替代游戏宿主；令牌、红线、选卡、文件读写都由生产脚本执行。

class Bus extends Node:
	var version: String = "2.0"
	var disabled: bool = false
	var hooks: Dictionary = {}
	var unregisters: int = 0

	func get_bus_version() -> String:
		return version

	func is_mod_disabled(id: String) -> bool:
		return disabled and id == "GensokyoDirector"

	func register_pb_turn_hook(id: String, callback: Callable, priority: int) -> void:
		hooks.pb = [id, callback, priority]

	func register_gs_turn_hook(id: String, callback: Callable, priority: int) -> void:
		hooks.gs = [id, callback, priority]

	func unregister_mod_hooks(id: String) -> void:
		if id == "GensokyoDirector":
			hooks.clear()
			unregisters += 1

class Cards extends Node:
	var characters: Dictionary = {"char_aya_th09": {"name": "射命丸文", "power_tier": "T1"}}

class World extends Node:
	var player_name: String = "测试甲"
	var character_bio: String = "合成世界甲"
	var character_created: Variant = true
	var played_canon_id: String = ""
	var companion_ids: Variant = []
	var active_portraits: Variant = {}
	var day: Variant = 1
	var time_mins: Variant = 480
	var recent_history: Variant = ["开场"]
	var current_node: String = "human_village"
	var current_sub_spot: String = ""
	var scene_presence_overrides: Variant = null
	var memory_hooks: Variant = []
	var met_characters: Variant = []
	var first_met_day: Variant = {}
	var char_episodic_memos: Variant = {}
	var char_deep_events: Variant = {}
	var affection: Variant = {}
	var lover_id: String = ""
	var lover_ids: Array = []
	var spouse_id: String = ""
	var spouse_ids: Array = []
	var danmaku_state: Dictionary = {}

	func get_location_display_name(id: String) -> String:
		return "馆主私室" if id == "test_inner" else id

class ScheduleAPI extends Node:
	var arrivals: Array = []
	var accept_arrival: bool = true
	var write_gs: bool = false
	var arrival_reply: Variant = null

	func try_sync_npc_arrival(ids: Array[String]) -> Variant:
		arrivals.append(ids.duplicate())
		if accept_arrival and write_gs:
			var table: Dictionary = get_node("/root/GameState").get("scene_presence_overrides")
			for cid: String in ids:
				table[cid] = {"node": "合成到场地点", "reason": "合成到场缘由", "sub_spot": "", "until_total_mins": 2130}
		return arrival_reply

class Schedule extends ScheduleAPI:
	var scene_presence_overrides: Dictionary = {"other": {"node": "外部安排"}}
	var write_sm: bool = true
	var daily_roam_plan: Dictionary = {}
	var active_rumors: Array = []
	var sick_npcs: Dictionary = {}
	var grudge_npcs: Array = []

	func try_sync_npc_arrival(ids: Array[String]) -> Variant:
		var reply: Variant = super(ids)
		if accept_arrival and write_sm:
			for cid: String in ids:
				scene_presence_overrides[cid] = {"node": "human_village", "until_total_mins": 2100}
		return reply
