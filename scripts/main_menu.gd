extends Control

## 开始菜单 —— 先做占位版，后面按正式视觉再换。
##
## 现在有：缓慢推镜的背景、标题、三个按钮（开始游戏 / 制作名单 / 退出游戏）。
## 点「开始游戏」淡出到黑，再进入 res://scenes/game.tscn。
## 制作名单目前只弹一行占位提示。

const LEVEL_SCENES := ["res://scenes/game.tscn", "res://scenes/game_level2.tscn", "res://scenes/game_level3.tscn"]
const LEVEL_NAMES := ["第一关 · 水寨夜战", "第二关 · 三桥渡河", "第三关 · 反推滩头"]
const BACKGROUND := "res://art/cutscenes/intro.png"
const BASE_ZOOM := 1.04

## 制作名单与鸣谢（点任意处 / Esc 关闭）。
const CREDITS_NAMES := ["月挣零", "潮汐亚龙", "Platelet", "A蝶引梅香", "GJ", "Чэнь Цзяле"]
const THANKS := [
	["林昊天", "指导老师"],
	["Eloise", "意见指导以及组织建议"],
]

@onready var _bg: TextureRect = %Background
@onready var _curtain: ColorRect = %Curtain
@onready var _start_button: Button = %StartButton
@onready var _credits_button: Button = %CreditsButton
@onready var _quit_button: Button = %QuitButton
@onready var _toast: Label = %Toast

var _time := 0.0
var _starting := false
var _toast_time := 0.0
var _level_buttons: Array[Button] = []
var _credits_layer: CanvasLayer


func _ready() -> void:
	Music.play("menu")
	_bg.texture = load(BACKGROUND)
	_fit_background()
	resized.connect(_fit_background)

	_curtain.modulate.a = 1.0
	_toast.modulate.a = 0.0
	var open_tween := create_tween()
	open_tween.tween_property(_curtain, "modulate:a", 0.0, 1.2).set_trans(Tween.TRANS_SINE)

	# 菜单直接做成选关：第一关 / 第二关
	_start_button.text = LEVEL_NAMES[0]
	_start_button.pressed.connect(_on_level_pressed.bind(1))
	_level_buttons.append(_start_button)

	var level2_button: Button = _start_button.duplicate()
	level2_button.name = "Level2Button"
	level2_button.unique_name_in_owner = false
	level2_button.text = LEVEL_NAMES[1]
	_start_button.get_parent().add_child(level2_button)
	_start_button.get_parent().move_child(level2_button, _start_button.get_index() + 1)
	level2_button.pressed.connect(_on_level_pressed.bind(2))
	_level_buttons.append(level2_button)

	var level3_button: Button = _start_button.duplicate()
	level3_button.name = "Level3Button"
	level3_button.unique_name_in_owner = false
	level3_button.text = LEVEL_NAMES[2]
	_start_button.get_parent().add_child(level3_button)
	_start_button.get_parent().move_child(level3_button, level2_button.get_index() + 1)
	level3_button.pressed.connect(_on_level_pressed.bind(3))
	_level_buttons.append(level3_button)

	_credits_button.pressed.connect(_show_credits)
	_quit_button.pressed.connect(_quit_game)
	_apply_lock_state()
	_focus_current_level()


func _process(delta: float) -> void:
	_time += delta
	var zoom := BASE_ZOOM + sin(_time * 0.055) * 0.012
	_bg.scale = Vector2(zoom, zoom)

	if _toast_time > 0.0:
		_toast_time = maxf(0.0, _toast_time - delta)
		_toast.modulate.a = clampf(_toast_time / 0.35, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _credits_layer != null:
			_close_credits()
			return
		_quit_game()


## 按存档刷新三关的锁定状态：第一关常开，其余要上一关通过。
func _apply_lock_state() -> void:
	for i in _level_buttons.size():
		var index := i + 1
		var button: Button = _level_buttons[i]
		var is_open := index <= Progress.unlocked
		button.disabled = false
		button.modulate = Color(1, 1, 1, 1) if is_open else Color(0.62, 0.60, 0.56, 1)
		var suffix := ""
		if not is_open:
			suffix = "　（未解锁）"
		elif Progress.is_cleared(index):
			suffix = "　· 已通关"
		button.text = LEVEL_NAMES[i] + suffix
		button.focus_mode = Control.FOCUS_ALL if is_open else Control.FOCUS_NONE


## 菜单出现时，把焦点放在当前能打的那一关。
func _focus_current_level() -> void:
	var index := clampi(Progress.unlocked, 1, _level_buttons.size())
	_level_buttons[index - 1].grab_focus()


func _on_level_pressed(index: int) -> void:
	if index > Progress.unlocked:
		_toast.text = "先通过第 %d 关" % (index - 1)
		_toast_time = 2.2
		_toast.modulate.a = 1.0
		return
	_start_level(LEVEL_SCENES[index - 1])


func _fit_background() -> void:
	_bg.pivot_offset = size * 0.5


func _start_level(scene_path: String) -> void:
	if _starting:
		return
	_starting = true
	# 从菜单重开时恢复完整剧情
	load("res://scripts/game.gd").skip_story_next = false
	for button in _level_buttons:
		button.disabled = true
	_credits_button.disabled = true
	_quit_button.disabled = true
	var fade := create_tween()
	fade.tween_property(_curtain, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	await fade.finished
	get_tree().change_scene_to_file(scene_path)


## 制作名单：水墨风卡片，点任意处或 Esc 关闭。
func _show_credits() -> void:
	if _credits_layer != null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_credits_layer = layer

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.03, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_credits()
	)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.93, 0.91, 0.85, 0.98)
	style.border_color = Color(0.18, 0.16, 0.13, 0.9)
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 22
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_bottom", 30)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = "制 作 名 单"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", SongFont.make(700.0))
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.13, 0.12, 0.1))
	box.add_child(title)

	var names := Label.new()
	names.text = "\n".join(CREDITS_NAMES)
	names.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_theme_font_override("font", SongFont.make(500.0))
	names.add_theme_font_size_override("font_size", 26)
	names.add_theme_color_override("font_color", Color(0.18, 0.17, 0.15))
	box.add_child(names)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	box.add_child(gap)

	var thanks_title := Label.new()
	thanks_title.text = "感 谢"
	thanks_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thanks_title.add_theme_font_override("font", SongFont.make(700.0))
	thanks_title.add_theme_font_size_override("font_size", 28)
	thanks_title.add_theme_color_override("font_color", Color(0.32, 0.24, 0.16))
	box.add_child(thanks_title)

	for item in THANKS:
		var line := Label.new()
		line.text = "%s　%s" % [item[0], item[1]]
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_font_override("font", SongFont.make(500.0))
		line.add_theme_font_size_override("font_size", 24)
		line.add_theme_color_override("font_color", Color(0.22, 0.2, 0.17))
		box.add_child(line)

	var hint := Label.new()
	hint.text = "点任意处 / Esc 关闭"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", SongFont.make(400.0))
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.4, 0.38, 0.34))
	box.add_child(hint)

	dim.modulate.a = 0.0
	panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(dim, "modulate:a", 1.0, 0.25)
	tween.tween_property(panel, "modulate:a", 1.0, 0.25)


func _close_credits() -> void:
	if _credits_layer == null:
		return
	_credits_layer.queue_free()
	_credits_layer = null


func _quit_game() -> void:
	get_tree().quit()
