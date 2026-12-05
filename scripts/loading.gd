extends Control

## 加载界面：纯黑底，右下角一行「加载中...」。
##
## 项目主场景。先把真正的开场场景线程加载进来，
## 加载完成后自动切过去；耗时太短时也至少停留一小会儿，避免闪一下。

const NEXT_SCENE := "res://scenes/opening.tscn"
const MIN_SHOW_TIME := 0.6

@onready var _label: Label = $Hint


func _ready() -> void:
	get_tree().root.theme = preload("res://ui/song_theme.tres")
	_label.text = "加载中"
	_animate_dots()
	_load_next.call_deferred()


func _animate_dots() -> void:
	var dots := 0
	while is_inside_tree():
		dots = (dots + 1) % 4
		_label.text = "加载中" + ".".repeat(dots)
		await get_tree().create_timer(0.35).timeout


func _load_next() -> void:
	var started := Time.get_ticks_msec()
	ResourceLoader.load_threaded_request(NEXT_SCENE)
	var status := ResourceLoader.load_threaded_get_status(NEXT_SCENE)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(NEXT_SCENE)

	# 至少显示 MIN_SHOW_TIME 秒
	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	if elapsed < MIN_SHOW_TIME:
		await get_tree().create_timer(MIN_SHOW_TIME - elapsed).timeout

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var packed: PackedScene = ResourceLoader.load_threaded_get(NEXT_SCENE)
		if packed != null:
			get_tree().change_scene_to_packed(packed)
			return
	# 加载失败也兜底跳到场景文件，避免卡在黑屏
	get_tree().change_scene_to_file(NEXT_SCENE)
