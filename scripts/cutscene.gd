extends Control

## 剧情插画片段：一张水墨插画 + 底部两行台词，点击 / 空格翻页，Esc 跳过。
##
## 用法：
##   var card = CUTSCENE.instantiate()
##   add_child(card)
##   card.play("l2_start")       # 键名见 scripts/cutscene_data.gd
##   await card.finished

signal finished

const DATA := preload("res://scripts/cutscene_data.gd")

## 开局介绍只在本次运行里播一次
static var intro_played := false

@onready var _art: TextureRect = $Art
@onready var _title: Label = $ArtTitle
@onready var _speaker: Label = $Panel/Margin/VBox/Speaker
@onready var _text: Label = $Panel/Margin/VBox/Text
@onready var _page: Label = $Page
@onready var _hint: Label = $Panel/Margin/VBox/Hint

var _pages: Array = []
var _index := 0
var _done := false


func play(key: String) -> void:
	var seg: Dictionary = DATA.SEGMENTS.get(key, {})
	if seg.is_empty():
		finish()
		return
	_title.text = str(seg.get("title", ""))
	var tex := load(str(seg.get("image", ""))) as Texture2D
	if tex != null:
		_art.texture = tex
	_pages = seg.get("pages", [])
	_index = 0
	_show_page()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


func _show_page() -> void:
	if _pages.is_empty():
		finish()
		return
	var page: Dictionary = _pages[_index]
	_speaker.text = str(page.get("speaker", ""))
	_text.text = str(page.get("text", ""))
	_page.text = "%d / %d" % [_index + 1, _pages.size()]


func advance() -> void:
	if _done:
		return
	_index += 1
	if _index >= _pages.size():
		finish()
	else:
		_show_page()


func finish() -> void:
	if _done:
		return
	_done = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	await tween.finished
	finished.emit()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_hint.modulate.a = 0.7


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		finish()
		return
	if event is InputEventMouseButton and event.pressed:
		advance()
	elif event is InputEventKey and event.pressed and not event.echo:
		advance()
