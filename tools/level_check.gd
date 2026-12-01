extends SceneTree

## 关卡剧本自检：出兵表 + 字幕时间表。
##
## 用法：
##   godot --headless --path <工程根目录> --script res://tools/level_check.gd
##
## 会打印每一波的时间、格子、数量、持续时长，以及每组字幕的排队总时长；
## 发现未知兵种、重复 id、超出 15 分钟、字幕队列压到下一组等问题会标 WARN / ERROR。
## 只读脚本，不会改游戏数据。

const WAVES_SCRIPT := preload("res://scripts/spawn_waves.gd")
const LINES_SCRIPT := preload("res://scripts/story_lines.gd")

const TOTAL_SECONDS := 900.0
const COLUMNS := 18
const ROWS := 10
const SPAWN_GAP := 0.35
const KNOWN_ENEMIES := ["sword", "charge", "bomb", "small", "倭刀船", "冲锋船", "炸弹船", "倭寇小船"]
const KNOWN_WHEN := ["start", "time", "spawn", "kills", "reached", "base_hp", "units", "supplies", "unit_died", "game_over"]
const KNOWN_WHERE := ["top", "center", "bottom", "left", "right"]

var _warnings := 0
var _errors := 0


func _initialize() -> void:
	print("")
	print("========== 关卡剧本自检 ==========")
	_check_waves()
	_check_captions()
	print("----------------------------------")
	print("WARN=%d  ERROR=%d" % [_warnings, _errors])
	if _errors > 0:
		print("LEVEL_CHECK_FAILED")
		quit(1)
	else:
		print("LEVEL_CHECK_OK")
		quit(0)


func _check_waves() -> void:
	print("")
	print("【出兵表】")
	var total_ships := 0
	var seen_times := {}
	for index in WAVES_SCRIPT.WAVES.size():
		var wave: Dictionary = WAVES_SCRIPT.WAVES[index]
		var time := float(wave.get("time", 0.0))
		var cell_data = wave.get("cell", null)
		var cell := Vector2i(-1, -1)
		if cell_data is Array and cell_data.size() >= 2:
			cell = Vector2i(int(cell_data[0]), int(cell_data[1]))
			if cell.x < 0 or cell.x >= COLUMNS or cell.y < 0 or cell.y >= ROWS:
				_error("第 %d 波 cell=%s 越界（棋盘是 %d 列 × %d 行，从 0 开始）" % [index + 1, str(cell_data), COLUMNS, ROWS])
		elif cell_data is String:
			cell = _cell_from_label(cell_data)
			if cell.x < 0 or cell.y < 0:
				_error("第 %d 波 cell=\"%s\" 写法看不懂，要像 \"P2\" 这样（列 A~R、行 1~10）" % [index + 1, str(cell_data)])
			elif cell.x >= COLUMNS or cell.y >= ROWS:
				_error("第 %d 波 cell=\"%s\" 越界（棋盘是 %d 列 × %d 行，从 0 开始）" % [index + 1, str(cell_data), COLUMNS, ROWS])
		elif cell_data != null:
			_error("第 %d 波 cell 要写成 \"P2\" 或 [列, 行]，现在是 %s" % [index + 1, str(cell_data)])
		else:
			_warn("第 %d 波没写 cell，会用 Game.spawn_cell（[15,1] = P2）" % [index + 1])

		if time < 0.0:
			_error("第 %d 波 time=%.1f 小于 0" % [index + 1, time])
		if time >= TOTAL_SECONDS:
			_error("第 %d 波 time=%.1f 已经超过一局时长 %.1f" % [index + 1, time, TOTAL_SECONDS])
		if seen_times.has(time):
			_warn("第 %d 波和第 %d 波都在 %.1f 秒，会同时触发、交错出怪" % [index + 1, seen_times[time], time])
		else:
			seen_times[time] = index + 1

		var spec = wave.get("spawn", {})
		if not spec is Dictionary:
			_error("第 %d 波 spawn 必须是字典，例如 {\"sword\": 4}" % [index + 1])
			continue
		var count := 0
		var detail := PackedStringArray()
		for key in spec:
			if not KNOWN_ENEMIES.has(str(key)):
				_error("第 %d 波有未知兵种 \"%s\"（可用：sword / charge / bomb，或中文名）" % [index + 1, str(key)])
				continue
			var n := int(spec[key])
			if n <= 0:
				_warn("第 %d 波 \"%s\": %d，实际会因为 maxi(1, …) 出 1 艘；不需要就删掉这个键" % [index + 1, str(key), n])
			count += maxi(1, n)
			detail.append("%s×%d" % [str(key), maxi(1, n)])
		var duration := maxf(0.0, float(count - 1) * SPAWN_GAP)
		var end_time := time + duration
		total_ships += count
		var cell_text := "默认" if cell == Vector2i(-1, -1) else "%s [%d,%d]" % [_cell_label(cell), cell.x, cell.y]
		print("  %s  %-12s  %2d 艘  %5.2fs  %s" % [_mmss(time), cell_text, count, duration, " ".join(detail)])
		if count > 0 and end_time > TOTAL_SECONDS:
			_error("第 %d 波出到 %.1f 秒，越过 %.0f 秒的胜利点" % [index + 1, end_time, TOTAL_SECONDS])
	print("  共 %d 波，%d 艘敌船；全部按 wave_scale=1.0 计算。" % [WAVES_SCRIPT.WAVES.size(), total_ships])


func _check_captions() -> void:
	print("")
	print("【字幕表】")
	var time_groups := {}
	var ids := {}
	var event_count := 0
	for index in LINES_SCRIPT.LINES.size():
		var line: Dictionary = LINES_SCRIPT.LINES[index]
		var id := str(line.get("id", ""))
		var where := str(line.get("where", "bottom"))
		var text := str(line.get("text", ""))
		var seconds := float(line.get("seconds", 5.0))
		var when = line.get("when", {})
		var when_type := str(when.get("type", "")) if when is Dictionary else ""

		if id.is_empty():
			_error("第 %d 条字幕没有 id" % [index + 1])
		elif ids.has(id):
			_error("字幕 id 重复：\"%s\"（第 %d 条和第 %d 条）" % [id, ids[id], index + 1])
		else:
			ids[id] = index + 1

		if text.strip_edges().is_empty():
			_error("第 %d 条字幕（%s）text 为空" % [index + 1, id])
		if seconds < 1.5:
			_warn("第 %d 条字幕（%s）seconds=%.1f，淡入淡出会占掉大部分时间，建议 ≥ 3" % [index + 1, id, seconds])
		if not KNOWN_WHERE.has(where):
			_error("第 %d 条字幕（%s）where=\"%s\" 不认识" % [index + 1, id, where])
		var at = line.get("at", null)
		if at is Array and at.size() >= 2:
			var ax := float(at[0])
			var ay := float(at[1])
			if ax < 0.0 or ax > 1.0 or ay < 0.0 or ay > 1.0:
				_warn("第 %d 条字幕（%s）at=%s 超出 0~1" % [index + 1, id, str(at)])

		if when_type.is_empty():
			_error("第 %d 条字幕（%s）没有 when，永远不会触发" % [index + 1, id])
		elif not KNOWN_WHEN.has(when_type):
			_error("第 %d 条字幕（%s）when.type=\"%s\" 不认识" % [index + 1, id, when_type])
		elif when_type == "time":
			var time := float(when.get("seconds", 0.0))
			if time < 0.0 or time > TOTAL_SECONDS:
				_error("第 %d 条字幕（%s）time=%.1f 不在 0~%.0f 内" % [index + 1, id, time, TOTAL_SECONDS])
			if not time_groups.has(time):
				time_groups[time] = {"n": 0, "seconds": 0.0, "ids": PackedStringArray()}
			time_groups[time].n += 1
			time_groups[time].seconds += seconds
			time_groups[time].ids.append(id)
		else:
			event_count += 1
			if when_type == "game_over":
				_warn("第 %d 条字幕（%s）用 game_over 触发；失败瞬间会暂停，实际基本播不出来" % [index + 1, id])

	print("  共 %d 条字幕，其中时间轴 %d 条、事件触发 %d 条。" % [LINES_SCRIPT.LINES.size(), _count_time_lines(), event_count])

	var times := time_groups.keys()
	times.sort()
	for i in times.size():
		var time: float = times[i]
		var group: Dictionary = time_groups[time]
		var end_time: float = time + float(group.seconds)
		print("  %s  %d 条  %5.1fs  播到 %s" % [_mmss(time), int(group.n), float(group.seconds), _mmss(end_time)])
		if end_time > TOTAL_SECONDS:
			_error("这组字幕播到 %.1f 秒，越过 %.0f 秒的胜利点" % [end_time, TOTAL_SECONDS])
		if i + 1 < times.size():
			var next_time: float = times[i + 1]
			if end_time > next_time:
				_warn("这组字幕会排到下一组（%.0f 秒）之后，下一组要等 %.1f 秒才轮到" % [next_time, end_time - next_time])

	if event_count > 0:
		_warn("有 %d 条事件字幕（首杀/丢船/基地低血等），它们会和定时字幕共用队列；战斗激烈时可能把定时字幕顶后" % event_count)


func _count_time_lines() -> int:
	var count := 0
	for line in LINES_SCRIPT.LINES:
		var when = line.get("when", {})
		if when is Dictionary and str(when.get("type", "")) == "time":
			count += 1
	return count


## "P2" 这种格子编号 → 坐标；用法和 game.gd 的 _cell_from_label 一致。
func _cell_from_label(text: String) -> Vector2i:
	var cleaned := text.strip_edges().to_upper()
	var column := 0
	var row_text := ""
	for i in cleaned.length():
		var ch := cleaned[i]
		if ch >= "A" and ch <= "Z":
			column = column * 26 + (ch.unicode_at(0) - 64)
		elif ch >= "0" and ch <= "9":
			row_text += ch
	if column <= 0 or row_text.is_empty():
		return Vector2i(-1, -1)
	return Vector2i(column - 1, int(row_text) - 1)


func _cell_label(cell: Vector2i) -> String:
	var label := ""
	var value := cell.x
	while true:
		label = String.chr(65 + value % 26) + label
		value = int(value / 26.0) - 1
		if value < 0:
			break
	return "%s%d" % [label, cell.y + 1]


func _mmss(seconds: float) -> String:
	var total := maxi(0, int(round(seconds)))
	return "%02d:%02d" % [int(total / 60.0), total % 60]


func _warn(message: String) -> void:
	_warnings += 1
	print("  WARN  " + message)


func _error(message: String) -> void:
	_errors += 1
	print("  ERROR " + message)
