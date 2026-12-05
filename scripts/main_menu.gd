extends Control

## 开始菜单 —— 先做占位版，后面按正式视觉再换。
##
## 现在有：缓慢推镜的背景、标题、三个按钮（开始游戏 / 制作名单 / 退出游戏）。
## 点「开始游戏」淡出到黑，再进入 res://scenes/game.tscn。
## 制作名单目前只弹一行占位提示。

const LEVEL_SCENES := ["res://scenes/game.tscn", "res://scenes/game_level2.tscn", "res://scenes/game_level3.tscn"]
const LEVEL_NAMES := ["第一关 · 水寨夜战", "第二关 · 三桥渡河", "第三关 · 反推滩头"]
const BACKGROUND := "res://opening/02_shattered_land.png"
const BASE_ZOOM := 1.04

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
	_start_button.pressed.connect(_start_level.bind(LEVEL_SCENES[0]))
	_level_buttons.append(_start_button)

	var level2_button: Button = _start_button.duplicate()
	level2_button.name = "Level2Button"
	level2_button.unique_name_in_owner = false
	level2_button.text = LEVEL_NAMES[1]
	_start_button.get_parent().add_child(level2_button)
	_start_button.get_parent().move_child(level2_button, _start_button.get_index() + 1)
	level2_button.pressed.connect(_start_level.bind(LEVEL_SCENES[1]))
	_level_buttons.append(level2_button)

	var level3_button: Button = _start_button.duplicate()
	level3_button.name = "Level3Button"
	level3_button.unique_name_in_owner = false
	level3_button.text = LEVEL_NAMES[2]
	_start_button.get_parent().add_child(level3_button)
	_start_button.get_parent().move_child(level3_button, level2_button.get_index() + 1)
	level3_button.pressed.connect(_start_level.bind(LEVEL_SCENES[2]))
	_level_buttons.append(level3_button)

	_credits_button.pressed.connect(_show_credits)
	_quit_button.pressed.connect(_quit_game)
	_start_button.grab_focus()


func _process(delta: float) -> void:
	_time += delta
	var zoom := BASE_ZOOM + sin(_time * 0.055) * 0.012
	_bg.scale = Vector2(zoom, zoom)

	if _toast_time > 0.0:
		_toast_time = maxf(0.0, _toast_time - delta)
		_toast.modulate.a = clampf(_toast_time / 0.35, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_quit_game()


func _fit_background() -> void:
	_bg.pivot_offset = size * 0.5


func _start_level(scene_path: String) -> void:
	if _starting:
		return
	_starting = true
	for button in _level_buttons:
		button.disabled = true
	_credits_button.disabled = true
	_quit_button.disabled = true
	var fade := create_tween()
	fade.tween_property(_curtain, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	await fade.finished
	get_tree().change_scene_to_file(scene_path)


func _show_credits() -> void:
	_toast.text = "制作名单：占位，正式版再补。"
	_toast_time = 2.2
	_toast.modulate.a = 1.0


func _quit_game() -> void:
	get_tree().quit()
