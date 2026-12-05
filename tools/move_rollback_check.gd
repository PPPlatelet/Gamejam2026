extends SceneTree

var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)

func _run() -> void:
	load("res://scripts/game.gd").skip_story_next = true
	change_scene_to_file("res://scenes/game_level3.tscn")
	await scene_changed
	var game = current_scene
	var origin := Vector2i(8, 3)
	var destination := Vector2i(11, 3)
	var enclosed := Vector2i(14, 5)
	for cell in game.board.neighbors(enclosed):
		game.board.block(cell, "unit")
	if not game._try_build(origin, 0, false):
		printerr("Could not deploy test unit")
		quit(1)
		return
	var previous: Dictionary = game.board.blocked.duplicate()
	var command: float = game._command
	check(not game._try_move_unit(origin, enclosed), "stationary order rejected")
	check(game.board.blocked == previous and game._command == command, "stationary rollback")
	if not game._try_move_unit(origin, destination):
		printerr("Could not start test route")
		quit(1)
		return
	var unit = game._unit_nodes[destination]
	for step in 600:
		unit._advance_step(0.05)
		if game.board.world_to_cell(unit.position) != origin:
			break
	var middle: Vector2i = game.board.world_to_cell(unit.position)
	check(middle != origin and middle != destination, "unit is between reservations")
	previous = game.board.blocked.duplicate()
	command = game._command
	check(not game._try_move_unit(destination, enclosed), "mid-move order rejected")
	check(game.board.blocked == previous and game._command == command and unit.travel_origin == origin, "mid-move rollback")
	for step in 2000:
		if not unit.is_moving():
			break
		unit._advance_step(0.05)
	check(game.board.world_to_cell(unit.position) == destination and game._unit_nodes.get(destination) == unit, "original destination reached")
	check(not game.board.is_blocked(middle) and not game.board.is_blocked(origin) and game.board.is_blocked(destination), "only destination remains reserved")
	print("MOVE_ROLLBACK_FAILED" if failed else "MOVE_ROLLBACK_OK")
	quit(1 if failed else 0)
