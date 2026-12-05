extends Node

## 关卡进度存档：每通过一关写一次 user://progress.json；另外记录新手保护。
##
##   Progress.unlocked            已解锁到第几关（1~3）
##   Progress.complete_level(n)   记录第 n 关通关
##   Progress.easy_mode           新手保护：敌人攻击力永久 ×0.7
##   Progress.note_loss()         输了的时候调用；三关都通过过就不再降难度
##   Progress.reset()             清空（调试用）

const PATH := "user://progress.json"
const LEVEL_COUNT := 3
## 新手保护倍率
const EASY_ATTACK_MULT := 0.7

var unlocked := 1
var clears: Dictionary = {}
var easy_mode := false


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
	easy_mode = bool(data.get("easy_mode", false))
	var raw = data.get("clears", {})
	if typeof(raw) == TYPE_DICTIONARY:
		clears = raw


func save() -> void:
	var data := {"unlocked": unlocked, "clears": clears, "easy_mode": easy_mode}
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


## 三关是否都通过过（通过过就不再触发降难度）。
func all_cleared() -> bool:
	for i in range(1, LEVEL_COUNT + 1):
		if not is_cleared(i):
			return false
	return true


## 输了一局：还没打通全部三关的话，开永久新手保护。
func note_loss() -> void:
	if easy_mode or all_cleared():
		return
	easy_mode = true
	save()


## 当前敌人攻击力倍率。
func attack_multiplier() -> float:
	return EASY_ATTACK_MULT if easy_mode else 1.0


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
	easy_mode = false
	save()
