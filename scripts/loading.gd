extends Control

## 加载界面：纯黑底，右下角一行「加载中...」。
##
## 项目主场景。先把真正的开场场景线程加载进来，
## 加载完成后自动切过去；耗时太短时也至少停留一小会儿，避免闪一下。

const NEXT_SCENE := "res://scenes/opening.tscn"
const MIN_SHOW_TIME := 0.6

@onready var _label: Label = $Hint


var _started_at: int
var _last_dots := -1
var _requested := false


func _ready() -> void:
	get_tree().root.theme = preload("res://ui/song_theme.tres")
	_started_at = Time.get_ticks_msec()
	_requested = ResourceLoader.load_threaded_request(NEXT_SCENE) == OK


func _process(_delta: float) -> void:
	var elapsed := (Time.get_ticks_msec() - _started_at) / 1000.0
	var dots := int(elapsed / 0.35) % 4
	if dots != _last_dots:
		_last_dots = dots
		_label.text = "加载中" + ".".repeat(dots + 1)
	if elapsed < MIN_SHOW_TIME:
		return
	if _requested and ResourceLoader.load_threaded_get_status(NEXT_SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	if _requested:
		var packed: PackedScene = ResourceLoader.load_threaded_get(NEXT_SCENE)
		_requested = false
		if packed != null:
			get_tree().change_scene_to_packed(packed)
			return
	get_tree().change_scene_to_file(NEXT_SCENE)


func _exit_tree() -> void:
	if _requested:
		ResourceLoader.load_threaded_get(NEXT_SCENE)
