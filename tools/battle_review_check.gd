extends SceneTree

var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)

func battle(width: int):
	var game = load("res://scenes/game.tscn").instantiate()
	game.fixed_columns = width
	game.obstacle_count = 0
	game.skip_story_next = true
	root.add_child(game)
	return game

func check_width(width: int) -> void:
	var game = battle(width)
	var board = game.board
	# H2 is removed from the authored 18-column map. I2 is explicitly restored.
	check(board.is_removed(Vector2i(7, 1)), "H2 at width %d" % width)
	check(not board.is_removed(Vector2i(8, 1)), "I2 at width %d" % width)
	for spawn in board.spawn_cells:
		var count: int = game._enemies.size()
		game._spawn_enemy(0, spawn)
		check(game._enemies.size() == count + 1, "spawn %s at width %d" % [spawn, width])
		if game._enemies.size() > count:
			var enemy = game._enemies.back()
			for step in 12000:
				if enemy._done:
					break
				enemy._walk(0.05)
			check(enemy.sieging, "arrival %s at width %d" % [spawn, width])
	game.free()

func check_orders(game) -> void:
	var board = game.board
	var unreachable := Vector2i(14, 5)
	for cell in board.neighbors(unreachable):
		board.block(cell, "obstacle")
	var command: float = game._command
	var supplies: float = game._supplies
	var before: Dictionary = board.blocked.duplicate()
	check(not game._can_place(unreachable), "preview rejects isolated deployment")
	check(not game._try_build(unreachable, 0, true), "deployment needs a route from base")
	check(game._command == command and game._supplies == supplies and board.blocked == before and game._unit_nodes.is_empty(), "failed deployment has no side effects")
	var origin := Vector2i(8, 3)
	var goal := Vector2i(10, 3)
	board.block(Vector2i(9, 3), "obstacle")
	var route: Array = board.find_path(origin, goal)
	check(route.size() == 4, "three-step detour fixture")
	if not game._try_build(origin):
		check(false, "initial unit")
		return
	var unit = game._unit_nodes[origin]
	game._command = 2 * game.move_cost_per_cell
	before = board.blocked.duplicate()
	check(not game._can_drop(origin, goal) and not game._try_move_unit(origin, goal), "cannot pay for detour")
	check(board.blocked == before and not unit.is_moving(), "unaffordable order preserves unit")
	game._command = 3 * game.move_cost_per_cell
	check(game._can_drop(origin, goal) and game._try_move_unit(origin, goal), "exact balance pays for detour")
	check(is_zero_approx(game._command) and unit._step_points.size() == 3, "charged for three traversed edges")

func check_dock(game) -> void:
	var origin := Vector2i(8, 3)
	var dock := Vector2i(5, 2)
	if not game._try_build(origin) or not game._try_move_unit(origin, dock):
		check(false, "order to F3 dock")
		return
	var unit = game._unit_nodes[dock]
	unit.hp -= 10
	var hp: float = unit.hp
	game._refresh_dock_ui()
	game._on_dock_repair()
	game._repair_at_base(0.25)
	check(unit.hp == hp and not game._dock_panel.visible, "no repair before docking")
	var spawn := Vector2i(15, 1)
	game._spawn_enemy(0, spawn)
	check(game._enemies.size() == 1 and not game._enemies[0].hold_position, "enemy uses open dock while F3 is reserved")
	var board = game.board
	var route: Array = game._objective_path(spawn)
	check(not route.is_empty() and route.back() != dock and game.base_cells.has(route.back()), "alternate route reaches a base cell")
	for step in 1000:
		if not unit.is_moving():
			break
		unit._advance_step(0.05)
	game._refresh_dock_ui()
	game._supplies = game.REPAIR_COST
	game._on_dock_repair()
	game._repair_at_base(1.0)
	check(unit.hp > hp and is_zero_approx(game._supplies), "prepaid repair continues at zero balance")
	game._supplies = game.REPAIR_COST
	game._on_dock_repair()
	check(game._supplies == game.REPAIR_COST, "repeat click cannot charge twice")

func check_chase(game) -> void:
	var board = game.board
	var origin := Vector2i(8, 3)
	var target := Vector2i(12, 3)
	var pocket := Vector2i(11, 3)
	if not game._try_build(target):
		check(false, "chase target")
		return
	for cell in board.neighbors(pocket):
		if cell != target:
			board.block(cell, "obstacle")
	game._spawn_enemy(0, Vector2i(15, 1))
	var enemy = game._enemies[0]
	enemy.position = board.cell_center(origin)
	enemy.vision_range = 30.0
	game._update_chasing(0.3)
	check(enemy.chasing and enemy.chase_target_cell == target, "locks stationary target")
	check(enemy.chase_cell != pocket and board.hex_distance(enemy.chase_cell, target) == 1, "selects reachable neighbor")
	check(not enemy._points.is_empty() and board.world_to_cell(enemy._points[-1]) == enemy.chase_cell, "chase replaced old route")

func check_land_routes() -> void:
	var game = load("res://scenes/game_level2.tscn").instantiate()
	game.skip_story_next = true
	root.add_child(game)
	var board = game.board
	var start := Vector2i(4, 7)
	var destination := Vector2i(8, 3)
	check(game._try_build(start, 0, true), "deploy on the land staging cell")
	game._supplies = 100
	check(game._can_place(destination) and game._try_build(destination, 0, true), "reinforcements can leave occupied staging cell")
	check(board.is_blocked(start), "staging unit keeps reservation")
	var blocked := Vector2i(5, 9)
	var before: Dictionary = board.blocked.duplicate()
	for x in range(12, 18):
		var spawn := Vector2i(x, 9)
		var preview: Array = game._objective_path(spawn, blocked)
		board.block(blocked, "unit")
		check(preview == game._objective_path(spawn) and not preview.has(blocked), "preview agrees with occupied F10")
		board.unblock(blocked)
		var count: int = game._enemies.size()
		game._spawn_enemy(0, spawn, "下")
		check(game._enemies.size() == count + 1, "southern entry %s" % spawn)
	check(board.blocked == before, "preview keeps board intact")
	game.free()

class PracticeTarget extends Node2D:
	var hits := 0
	var damage := 0.0
	var slowed := false

	func take_damage(amount: float) -> void:
		hits += 1
		damage += amount

	func apply_slow(_factor: float, _duration: float) -> void:
		slowed = true

func check_spear(level: int, fps: int) -> void:
	var game = load("res://scenes/game_level%d.tscn" % level).instantiate()
	game.skip_story_next = true
	root.add_child(game)
	var cell := Vector2i(8, 3)
	if not game._try_build(cell, 0):
		check(false, "deploy spear in level %d" % level)
		game.free()
		return
	var unit = game._unit_nodes[cell]
	var far := PracticeTarget.new()
	unit.get_parent().add_child(far)
	far.add_to_group("enemies")
	far.position = unit.position + Vector2(2.0, 0.0)
	unit._process(1.0 / fps)
	check(far.slowed and far.hits == 0, "only slow beyond spear reach")
	var near := PracticeTarget.new()
	unit.get_parent().add_child(near)
	near.add_to_group("enemies")
	near.position = game.board.cell_center(cell + Vector2i(1, 0))
	var children: int = unit.get_parent().get_child_count()
	for frame in 3 * fps:
		unit._process(1.0 / fps)
	var damage := 6.0 if level == 2 else 8.0
	check(near.hits == 3 and is_equal_approx(near.damage, 3 * damage), "spear cadence/damage level %d at %d FPS" % [level, fps])
	check(far.hits == 0 and unit.get_parent().get_child_count() == children, "single-target melee without shells")
	game.free()

func check_release_edges() -> void:
	var retry = load("res://scenes/game.tscn").instantiate()
	retry.retry_next = true
	root.add_child(retry)
	check(not retry.tutorial_lines.is_empty() and retry.find_child("Tutorial", true, false) == null, "retry bypasses configured tutorial")
	var intro = retry.find_child("LevelIntro", true, false)
	check(intro != null, "retry starts level introduction")
	if intro != null:
		intro._tween.kill()
		for frame in 900:
			if not retry._intro_playing:
				break
			await process_frame
		check(not retry._intro_playing, "watchdog restores battle after stalled intro")
	retry.free()
	var game = battle(18)
	for cell in game.board.spawn_cells:
		game.board.block(cell, "unit")
	game._spawn_enemy(0)
	check(game._enemies.is_empty(), "fully occupied entrances skip this spawn")
	var open_entry: Vector2i = game.board.spawn_cells.back()
	game.board.unblock(open_entry)
	game._spawn_enemy(0, game.board.spawn_cells.front())
	check(game._enemies.size() == 1, "blocked entry redirects to an open entrance")
	if not game._enemies.is_empty():
		check(game.board.world_to_cell(game._enemies[0]._points[1]) == open_entry, "uses registered entry")
	game.free()

	game = load("res://scenes/game_level3.tscn").instantiate()
	game.retry_next = true
	root.add_child(game)
	check(game._hp_bar == null, "morale objective omits dock health bar")
	game._morale = 200
	check(game._morale == 100, "morale upper bound")
	game._morale = -20
	check(game._morale == 0, "morale lower bound")
	game._morale = 60
	for i in 2:
		game._spawn_enemy(0)
		game._enemies.back().position = game.board.cell_center(game.board.base_cell)
	game._update_leak_cells()
	game._update_leak_cells()
	check(game._reached == 2 and game._morale == 36 and game._enemies.size() == 2 and game._kills == 0, "two simultaneous leaks each cost morale once")
	var hp_before: int = game._base_hp
	game._update_siege(10.0)
	check(game._base_hp < hp_before, "third level attackers keep damaging the base")
	game._stats_panel.show()
	game._refresh_panel()
	check(game._stats_panel._value_labels["morale_goal"].text == "36 / 55", "stats show current morale and target")
	game.free()

	var enemy = load("res://scripts/enemy.gd").new()
	enemy.setup(PackedVector2Array([Vector2.ONE]), 1.0)
	check(enemy._done and enemy.position == Vector2.ONE, "single-point route before ready")
	enemy.free()
	var dev = root.get_node("Dev")
	dev._toggle()
	dev._cycle_speed()
	dev._cycle_speed()
	check(Engine.time_scale == 10, "debug speed reaches x10")
	dev._toggle()
	check(Engine.time_scale == 1 and dev._speed_button.text == "时间 ×1", "closing resets speed and control")


func _run() -> void:
	await check_release_edges()
	for level in [2, 3]:
		for fps in [30, 60, 144]:
			check_spear(level, fps)
	check_land_routes()
	for width in [17, 18, 26]:
		check_width(width)
	var game = battle(18)
	check_orders(game)
	game.free()
	game = battle(18)
	check_dock(game)
	game.free()
	game = battle(18)
	check_chase(game)
	game.free()
	game = battle(18)
	await process_frame
	await process_frame
	var tutorial = game.find_child("Tutorial", true, false)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(8, 8)
	var motion := InputEventMouseMotion.new()
	motion.position = click.position
	root.push_input(motion, true)
	root.push_input(click, true)
	check(tutorial != null and tutorial._done, "click on tutorial backdrop")
	for frame in 800:
		if not game._intro_playing:
			break
		await process_frame
	check(not game._intro_playing, "tutorial proceeds into battle")
	game._enter_place_mode(0)
	game._place_drag_held = false
	await create_timer(2.1).timeout
	check(game._placing and game._board_view.show_grid, "placement grid survives two seconds")
	check(not game._ghost_unit.is_in_group("units"), "ghost excluded from combat")
	for button: BaseButton in game._place_buttons.values():
		var xform := button.get_global_transform_with_canvas()
		for local in [Vector2.ONE, button.size * 0.5, button.size - Vector2.ONE]:
			check(game._point_over_unit_buttons(xform * local), "button hit at center and edges")
	game.free()
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	check(menu.get_node("%StartButton").get_theme_font("font") == SongFont.FONT_FILE, "bundled menu font")
	menu.free()
	var panel = load("res://scenes/stats_panel.tscn").instantiate()
	root.add_child(panel)
	check(panel.get_node("Panel/Margin/VBox/Message").get_theme_font("font") == SongFont.FONT_FILE, "bundled stats font")
	panel.free()
	print("BATTLE_REVIEW_FAILED" if failed else "BATTLE_REVIEW_OK")
	quit(1 if failed else 0)
