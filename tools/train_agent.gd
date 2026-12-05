extends SceneTree

## 训练/压测用：按策略自动玩一局，输出一行结果。
## godot --headless --path . --script res://tools/train_agent.gd
## 环境变量：LEVEL=2|3  STRATEGY=名字  RESERVE=预留粮草

const LEVELS := {
	"1": "res://scenes/game.tscn",
	"2": "res://scenes/game_level2.tscn",
	"3": "res://scenes/game_level3.tscn",
}

var _reserve := 0.0
var _strategy := "mixed"


func _initialize() -> void:
	await process_frame
	var level := OS.get_environment("LEVEL")
	if level == "":
		level = "2"
	_strategy = OS.get_environment("STRATEGY")
	if _strategy == "":
		_strategy = "mixed"
	_reserve = float(OS.get_environment("RESERVE"))

	var game = load(LEVELS.get(level, LEVELS["2"])).instantiate()
	root.add_child(game)
	await process_frame
	game._intro_playing = false
	for child in game.get_children():
		if child is CanvasLayer and (child.layer == 120 or child.layer == 121):
			child.queue_free()
	Engine.time_scale = 60.0

	var next_build := 0.0
	var frames := 0
	while game._elapsed < 730.0 and not game._is_over and frames < 3000:
		await process_frame
		frames += 1
		if game._elapsed >= next_build:
			next_build = game._elapsed + 4.0
			_build(game)

	var win: bool = game._base_hp > 0
	if game.win_needs_morale and game._morale < game.morale_win_threshold:
		win = false
	print("RESULT level=%s strategy=%s reserve=%.0f win=%s base=%d morale=%d kills=%d reached=%d units=%d spawned=%d supplies=%d" % [
		level, _strategy, _reserve, str(win), game._base_hp, int(game._morale),
		game._kills, game._reached, game._unit_nodes.size(), game._spawned_total, int(game._supplies)])
	quit()


func _build(game) -> void:
	var labor := 0
	var counts := {0: 0, 1: 0, 2: 0}
	for unit in game._unit_nodes.values():
		if not is_instance_valid(unit):
			continue
		if unit.unit_type == 3:
			labor += 1
		elif counts.has(unit.unit_type):
			counts[unit.unit_type] += 1

	var order: Array = []
	match _strategy:
		"labor_eco":
			order = ([3] if labor < 4 else []) + [1, 1, 2, 0]
		"rocket_only":
			order = ([3] if labor < 2 else []) + [1]
		"cannon_only":
			order = ([3] if labor < 2 else []) + [2]
		"spear_only":
			order = ([3] if labor < 2 else []) + [0]
		"cheap_wall":
			order = ([3] if labor < 2 else []) + [0, 0, 1]
		"no_units":
			order = []
		_:
			order = ([3] if labor < 4 else []) + [1, 2, 0]

	for type in order:
		var stats: Dictionary = load("res://scripts/unit.gd").STATS[type]
		if game._supplies < game._unit_cost(stats) + _reserve:
			continue
		for cell in game.board.all_cells():
			if game._can_place(cell) and game._try_build(cell, type, false):
				return
