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


func _show_credits() -> void:
	_toast.text = "制作名单：占位，正式版再补。"
	_toast_time = 2.2
	_toast.modulate.a = 1.0


func _quit_game() -> void:
	get_tree().quit()
