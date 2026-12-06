extends Control

## 关卡开场：不再用卷轴。
## 黑幕先盖住画面，再淡出露出网格和基地；停留一会儿后，网格和基地高亮一起淡出，
## 然后才放开游戏计时。点击 / 空格 / 回车 / Esc 可以跳过。
##
## 由 game.gd 在开局时套一层 CanvasLayer 实例化；播放期间 game._process 不推进，
## 所以 15 分钟从这段开场结束之后才开始算。

signal finished

const FADE_IN := 1.4
const HOLD := 0.9
const FADE_OUT := 1.5
const SKIP_FADE := 0.25

var _board_view
var _veil: ColorRect
var _tween: Tween
var _finishing := false
var _emitted := false


## 在 add_child 之前调用，把棋盘视图交给开场。
func setup(board_view) -> void:
	_board_view = board_view


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_veil = ColorRect.new()
	_veil.color = Color(0.015, 0.02, 0.025, 1.0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 1.0
	add_child(_veil)

	var watchdog := Timer.new()
	watchdog.one_shot = true
	add_child(watchdog)
	watchdog.timeout.connect(_emit_finished)
	watchdog.start(12.0)
	_play()


func _input(event: InputEvent) -> void:
	if _finishing or _emitted:
		return
	var skip := false
	if event is InputEventMouseButton and event.pressed:
		skip = true
	elif event is InputEventKey and event.pressed and not event.echo:
		skip = event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
	if skip:
		_finish()


func _play() -> void:
	if _board_view == null:
		_finish()
		return

	# 网格和基地高亮先亮着，黑幕淡出时正好露出来。
	_board_view.show_grid = true
	_board_view.grid_alpha = 1.0
	_board_view.base_glow = 1.0
	_board_view.queue_redraw()

	_tween = create_tween()
	_tween.tween_property(_veil, "modulate:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(HOLD)
	_tween.tween_property(_board_view, "grid_alpha", 0.0, FADE_OUT).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_board_view, "base_glow", 0.0, FADE_OUT).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_emit_finished)


## 跳过时不再等完整节奏：快速把黑幕、网格、基地高亮收掉。
func _finish() -> void:
	if _finishing or _emitted:
		return
	_finishing = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var quick := create_tween()
	quick.tween_property(_veil, "modulate:a", 0.0, SKIP_FADE)
	if _board_view != null:
		quick.parallel().tween_property(_board_view, "grid_alpha", 0.0, SKIP_FADE)
		quick.parallel().tween_property(_board_view, "base_glow", 0.0, SKIP_FADE)
	quick.tween_callback(_emit_finished)


func _emit_finished() -> void:
	if _emitted:
		return
	_emitted = true
	finished.emit()
	queue_free()
