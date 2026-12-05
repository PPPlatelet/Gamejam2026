extends Node

## 关卡进度存档：每通过一关写一次 user://progress.json。
##
##   Progress.unlocked            已解锁到第几关（1~3）
##   Progress.complete_level(n)   记录第 n 关通关
##   Progress.reset()             清空（调试用）

const PATH := "user://progress.json"
const LEVEL_COUNT := 3

var unlocked := 1
var clears: Dictionary = {}


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var text := FileAccess.get_file_as_string(PATH)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return
	unlocked = clampi(int(data.get("unlocked", 1)), 1, LEVEL_COUNT)
	var raw = data.get("clears", {})
	if typeof(raw) == TYPE_DICTIONARY:
		clears = raw


func save() -> void:
	var data := {"unlocked": unlocked, "clears": clears}
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "  "))
	file.close()


## 第 index 关（1 起）通关：解锁下一关并记录成绩。
func complete_level(index: int, stats: Dictionary = {}) -> void:
	clears[str(index)] = stats
	unlocked = maxi(unlocked, mini(LEVEL_COUNT, index + 1))
	save()


func is_cleared(index: int) -> bool:
	return clears.has(str(index))


## 第 index 关的场景路径（1 起）。
func level_scene(index: int) -> String:
	match clampi(index, 1, LEVEL_COUNT):
		2:
			return "res://scenes/game_level2.tscn"
		3:
			return "res://scenes/game_level3.tscn"
		_:
			return "res://scenes/game.tscn"


func reset() -> void:
	unlocked = 1
	clears = {}
	save()
