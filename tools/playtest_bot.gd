extends SceneTree

## 整局自动试玩机器人：沿敌人路线布防，用来跑数值与找 bug。
##
##   LEVEL=1/2/3  STRATEGY=mixed/rocket/cannon/labor  RESERVE=0
##
## 输出一行 RESULT，便于批量比较。

var game
var base: Vector2i
var path_cells: Array[Vector2i] = []
var strategy := "mixed"
var target_units := 16


func _pick_type() -> Array:
	match strategy:
		"rocket":
			return [1]
		"cannon":
			return [2]
		"labor":
			return [3, 1]
		"wall":
			return [0]
		_:
			return [1, 2]


func _can_afford(type: int) -> bool:
	var stats: Dictionary = load("res://scripts/unit.gd").STATS[type]
	return game._supplies >= game._unit_cost(stats) and game._command >= float(stats.get("command_cost", 0.0))


func _place_next() -> bool:
	for cell in path_cells:
		if not game._can_place(cell):
			continue
		for type in _pick_type():
			if _can_afford(type) and game._try_build(cell, type, false):
				return true
	return false


func _initialize() -> void:
	await process_frame
	var level := OS.get_environment("LEVEL")
	if level == "":
		level = "1"
	strategy = OS.get_environment("STRATEGY")
	if strategy == "":
		strategy = "mixed"
	var scene := "res://scenes/game.tscn"
	if level == "2":
		scene = "res://scenes/game_level2.tscn"
	elif level == "3":
		scene = "res://scenes/game_level3.tscn"

	load("res://scripts/game.gd").skip_story_next = true
	game = load(scene).instantiate()
	root.add_child(game)
	await create_timer(0.8).timeout
	for c in game.get_children():
		if c is CanvasLayer and c.layer >= 120 and c.layer <= 122:
			c.queue_free()
	game._intro_playing = false

	base = game.board.base_cell
	for cell in game.board.spawn_cells:
		var path: Array = game.board.find_path(cell, base)
		for i in range(2, path.size() - 1, 2):
			if not path_cells.has(path[i]):
				path_cells.append(path[i])

	Engine.time_scale = 150.0
	var last_build := -10.0
	var wall := 0.0
	while game._elapsed < game.match_seconds + 2.0 and not game._is_over and wall < 420.0:
		await create_timer(0.2).timeout
		wall += 0.2
		if game._elapsed - last_build > 2.0:
			last_build = game._elapsed
			if game._unit_nodes.size() < target_units:
				_place_next()
	Engine.time_scale = 1.0

	var win: bool = game.victory
	print("RESULT level=%s strategy=%s win=%s t=%d base=%d morale=%d kills=%d reached=%d units=%d spawned=%d supplies=%d" % [
		level, strategy, str(win), int(game._elapsed), int(game._base_hp), int(game._morale),
		game._kills, game._reached, game._unit_nodes.size(), game._spawned_total, int(game._supplies)])
	quit()
