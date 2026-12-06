extends CanvasLayer

## 开发者面板：任意界面同时按 G + J 打开 / 关闭。
##
## 跳关、解锁存档、秒杀/判负、加资源、调时间倍率、刷怪、看运行时信息。

const LEVELS := [
	["第一关", "res://scenes/game.tscn"],
	["第二关", "res://scenes/game_level2.tscn"],
	["第三关", "res://scenes/game_level3.tscn"],
]
const MENU := "res://scenes/main_menu.tscn"
const SPEEDS := [1.0, 3.0, 10.0]

var _panel: Panel
var _info: Label
var _keys := {}
var _latched := false
var _speed_index := 0
var _speed_button: Button


func _ready() -> void:
	layer = 250
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func _build() -> void:
	_panel = Panel.new()
	_panel.position = Vector2(60, 60)
	_panel.size = Vector2(430, 420)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.94, 0.92, 0.86, 0.97)
	style.border_color = Color(0.18, 0.16, 0.13, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 18
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "开发者面板"
	title.add_theme_font_override("font", SongFont.make(700.0))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.12, 0.11, 0.1))
	box.add_child(title)

	_info = Label.new()
	_info.add_theme_font_override("font", SongFont.make(400.0))
	_info.add_theme_font_size_override("font_size", 16)
	_info.add_theme_color_override("font_color", Color(0.25, 0.23, 0.2))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info)

	_add_label(box, "跳关", true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	for i in LEVELS.size():
		var b := _make_button(str(LEVELS[i][0]))
		b.pressed.connect(_jump_level.bind(i))
		row.add_child(b)

	_add_label(box, "存档", true)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	box.add_child(row2)
	var unlock := _make_button("解锁全部")
	unlock.pressed.connect(_unlock_all)
	row2.add_child(unlock)
	var reset := _make_button("清空存档")
	reset.pressed.connect(_reset_save)
	row2.add_child(reset)
	var easy := _make_button("新手保护")
	easy.pressed.connect(_toggle_easy.bind(easy))
	row2.add_child(easy)

	_add_label(box, "对局", true)
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 6)
	box.add_child(row3)
	var win := _make_button("直接胜利")
	win.pressed.connect(_force_win)
	row3.add_child(win)
	var lose := _make_button("直接失败")
	lose.pressed.connect(_force_lose)
	row3.add_child(lose)

	var row4 := HBoxContainer.new()
	row4.add_theme_constant_override("separation", 6)
	box.add_child(row4)
	var res := _make_button("粮草+100")
	res.pressed.connect(_add_supplies)
	row4.add_child(res)
	var cmd := _make_button("指挥+50")
	cmd.pressed.connect(_add_command)
	row4.add_child(cmd)

	var row5 := HBoxContainer.new()
	row5.add_theme_constant_override("separation", 6)
	box.add_child(row5)
	var speed := _make_button("时间 ×1")
	_speed_button = speed
	speed.pressed.connect(_cycle_speed.bind(speed))
	row5.add_child(speed)
	var spawn := _make_button("刷怪")
	spawn.pressed.connect(_spawn_enemy)
	row5.add_child(spawn)

	var back := _make_button("返回主菜单")
	back.pressed.connect(_goto_menu)
	box.add_child(back)

	_add_label(box, "调试用：G + J 关闭", false)
	call_deferred("_fit_panel")


## 面板高度按内容收紧，避免底下留白或溢出。
func _fit_panel() -> void:
	var margin := _panel.get_child(0) as Control
	if margin == null:
		return
	var needed: float = margin.get_combined_minimum_size().y + 44.0
	_panel.size = Vector2(430, needed)


func _add_label(parent: Node, text: String, section := false) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", SongFont.make(600.0 if section else 400.0))
	label.add_theme_font_size_override("font_size", 20 if section else 16)
	label.add_theme_color_override("font_color", Color(0.15, 0.14, 0.12) if section else Color(0.3, 0.28, 0.25))
	parent.add_child(label)


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_override("font", SongFont.make(600.0))
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(0.93, 0.9, 0.82))
	b.add_theme_color_override("font_hover_color", Color(1, 0.97, 0.9))
	b.add_theme_color_override("font_pressed_color", Color(0.8, 0.77, 0.7))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.12, 0.1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.27, 0.24, 0.2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", normal)
	return b


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var code: int = event.keycode
		if code == KEY_G or code == KEY_J:
			_keys[code] = event.pressed
			var both: bool = _keys.get(KEY_G, false) and _keys.get(KEY_J, false)
			if both and not _latched:
				_latched = true
				_toggle()
				get_viewport().set_input_as_handled()
			elif not both:
				_latched = false


func _process(_delta: float) -> void:
	if not visible:
		return
	var scene := get_tree().current_scene
	var name := scene.scene_file_path.get_file() if scene != null else "-"
	var game = _current_game()
	var extra := ""
	if game != null:
		extra = "\n时间 %d 秒 · 粮草 %d · 指挥 %d · 兵 %d · 敌 %d · 击杀 %d" % [
			int(game._elapsed), int(game._supplies), int(game._command),
			game._unit_nodes.size(), game._enemies.size(), game._kills]
	_info.text = "场景：%s\nFPS：%d · 时间倍率 ×%.0f%s" % [name, Engine.get_frames_per_second(), Engine.time_scale, extra]


func _toggle() -> void:
	visible = not visible
	if visible:
		Engine.time_scale = 1.0
	else:
		# 关闭面板时把时间倍率复位，避免 ×10 悄悄留在游戏里
		Engine.time_scale = 1.0
		_speed_index = 0
		if _speed_button != null:
			_speed_button.text = "时间 ×1"


func _current_game():
	var scene := get_tree().current_scene
	if scene == null:
		return null
	if scene.has_method("_level_index"):
		return scene
	return null


func _jump_level(index: int) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(str(LEVELS[index][1]))


func _unlock_all() -> void:
	Progress.unlocked = 3
	Progress.save()


func _reset_save() -> void:
	var game = _current_game()
	if game != null and game.has_method("_reset_progress"):
		game._reset_progress()
	else:
		Progress.reset()


func _toggle_easy(button: Button) -> void:
	Progress.easy_mode = not Progress.easy_mode
	Progress.save()
	button.text = "新手保护 开" if Progress.easy_mode else "新手保护 关"


func _force_win() -> void:
	var game = _current_game()
	if game != null:
		game._win()


func _force_lose() -> void:
	var game = _current_game()
	if game != null:
		game._base_hp = 0
		game._lose_morale()


func _add_supplies() -> void:
	var game = _current_game()
	if game != null:
		game._supplies = minf(game._supplies + 100.0, game.supplies_max)


func _add_command() -> void:
	var game = _current_game()
	if game != null:
		game._command = minf(game._command + 50.0, game.command_max)


func _cycle_speed(button: Button) -> void:
	_speed_index = (_speed_index + 1) % SPEEDS.size()
	Engine.time_scale = SPEEDS[_speed_index]
	button.text = "时间 ×%d" % int(Engine.time_scale)


func _spawn_enemy() -> void:
	var game = _current_game()
	if game != null:
		game._spawn_enemy()


func _goto_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MENU)
