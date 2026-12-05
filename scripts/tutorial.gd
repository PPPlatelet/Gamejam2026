extends Control

## 关卡开始前的教程卡片：标题 + 几条要点 + 操作提示。
## 点任意处 / 空格 / 回车 / 「开始」按钮 关闭；播放期间游戏计时不推进。

signal finished

@onready var _panel: PanelContainer = $Center/Panel
@onready var _title: Label = $Center/Panel/Margin/VBox/Title
@onready var _list: VBoxContainer = $Center/Panel/Margin/VBox/Lines
@onready var _footer: Label = $Center/Panel/Margin/VBox/Footer
@onready var _start: Button = $Center/Panel/Margin/VBox/Start

var _done := false


func setup(title: String, lines: Array, footer := "左键拖拽放置 · 右键取消 · P 显示敌人路线") -> void:
	_title.text = title
	_footer.text = footer
	for child in _list.get_children():
		child.queue_free()
	for line in lines:
		var label := Label.new()
		label.text = "· " + str(line)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(620, 0)
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
		_list.add_child(label)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_start.pressed.connect(_close)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


func _gui_input(event: InputEvent) -> void:
	# 点击卡片以外的空白区域也能关闭（根节点铺满全屏，负责接这一下）
	if _done:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_close()


func _close() -> void:
	if _done:
		return
	_done = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	await tween.finished
	finished.emit()
