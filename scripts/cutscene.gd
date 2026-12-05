extends Control

## 剧情播放器：一张图 + 底部台词，可带音效。点击 / 空格翻页，Esc 跳过。
##
## 两种数据：
##   scripts/cutscene_data.gd  → 序章的历史蒙太奇（7 段）
##   scripts/vn_chapters.gd    → 《桥洞里有明天》五章（带素材站图片与音效）
##
## 用法：
##   var card = CUTSCENE_SCENE.instantiate()
##   add_child(card)
##   card.play("ch1")
##   await card.finished

signal finished
## Esc 主动跳过时额外发一次，序章用它一次性退出全部片段
signal skipped

const DATA := preload("res://scripts/cutscene_data.gd")
const CHAPTERS := preload("res://scripts/vn_chapters.gd")

## 历史蒙太奇只在本次运行里播一次
static var intro_played := false

@onready var _art: TextureRect = $Art
@onready var _title: Label = $ArtTitle
@onready var _speaker: Label = $Panel/Margin/VBox/Speaker
@onready var _text: Label = $Panel/Margin/VBox/Text
@onready var _page: Label = $Page
@onready var _hint: Label = $Panel/Margin/VBox/Hint
@onready var _audio: AudioStreamPlayer = $Audio

var _pages: Array = []
var _index := 0
var _done := false
var _skipped := false
var _last_image := ""


func play(key: String) -> void:
	var pages: Array = []
	var image := ""
	var title := ""
	if CHAPTERS.CHAPTERS.has(key):
		var chapter: Dictionary = CHAPTERS.CHAPTERS[key]
		pages = chapter.get("pages", [])
		title = str(chapter.get("title", ""))
	else:
		var seg: Dictionary = DATA.SEGMENTS.get(key, {})
		image = str(seg.get("image", ""))
		title = str(seg.get("title", ""))
		pages = seg.get("pages", [])
	_title.text = title
	if image != "":
		_set_image(image)
	_pages = pages
	_index = 0
	_show_page()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


func _set_image(path: String) -> void:
	if path == _last_image:
		return
	_last_image = path
	var tex := load(path) as Texture2D
	if tex != null:
		_art.texture = tex


func _show_page() -> void:
	if _pages.is_empty():
		finish()
		return
	var page: Dictionary = _pages[_index]
	if page.has("image"):
		_set_image(str(page["image"]))
	_speaker.text = str(page.get("speaker", ""))
	_text.text = str(page.get("text", ""))
	_page.text = "%d / %d" % [_index + 1, _pages.size()]
	if page.has("sfx"):
		var stream := load(str(page["sfx"])) as AudioStream
		if stream != null:
			_audio.stream = stream
			_audio.play()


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
	_audio.stop()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	await tween.finished
	finished.emit()
	if _skipped:
		skipped.emit()


func _skip() -> void:
	if _done:
		return
	_skipped = true
	finish()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_hint.modulate.a = 0.8


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_skip()
		return
	if event is InputEventMouseButton and event.pressed:
		advance()
	elif event is InputEventKey and event.pressed and not event.echo:
		advance()
