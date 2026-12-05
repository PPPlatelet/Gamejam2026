extends SceneTree

## 第二关整局模拟（单局，逐帧推进）。
## 用法：godot --headless --path . --script res://tools/sim_level2.gd
## 环境变量 SIM_MODE = greedy | safe（默认 greedy）

const SCENE := "res://scenes/game_level2.tscn"


func _initialize() -> void:
	await process_frame
	var mode := OS.get_environment("SIM_MODE")
	if mode == "":
		mode = "greedy"
	var reserve := 0.0 if mode == "greedy" else 30.0
	var tag := "贪心" if mode == "greedy" else "保守"
	var game = load(SCENE).instantiate()
	root.add_child(game)
	await process_frame
	game._intro_playing = false
	for child in game.get_children():
		if child is CanvasLayer and (child.layer == 120 or child.layer == 121):
			child.queue_free()
	Engine.time_scale = 60.0

	var next_build := 0.0
	var next_report := 120.0
	var min_base := 999
	var peak_enemy := 0
	var frames := 0
	while game._elapsed < 730.0 and not game._is_over and frames < 3000:
		await process_frame
		frames += 1
		if game._elapsed >= next_build:
			next_build = game._elapsed + 4.0
			_build(game, reserve)
		peak_enemy = maxi(peak_enemy, game._enemies.size())
		min_base = mini(min_base, game._base_hp)
		if game._elapsed >= next_report:
			if true:
				for e in game._enemies:
					if is_instance_valid(e):
						print("  敌 %s hp%d 走到%s 砸墙%s 完成%s 追击%s 剩余%d" % [
							str(game.board.world_to_cell(e.position)), int(e.hp),
							str(not e.hold_position and not e._done), str(e.hold_position),
							str(e._done), str(e.chasing), e._points.size() - e._index])
			next_report += 120.0
			print("[%s] t=%3d 敌=%2d 兵=%2d 基地=%2d 粮草=%3d 压力=%.2f 击杀=%d 攻上=%d" % [
				tag, int(game._elapsed), game._enemies.size(), game._unit_nodes.size(),
				game._base_hp, int(game._supplies), game._difficulty_pressure(),
				game._kills, game._reached])

	print("[%s] 结算 t=%d 基地=%d(最低 %d) 兵=%d 击杀=%d 攻上=%d 敌峰值=%d 出怪=%d 结果=%s" % [
		tag, int(game._elapsed), game._base_hp, min_base, game._unit_nodes.size(),
		game._kills, game._reached, peak_enemy, game._spawned_total,
		"胜利" if game._base_hp > 0 else "失败"])
	quit()


func _build(game, reserve: float) -> void:
	var labor := 0
	for unit in game._unit_nodes.values():
		if is_instance_valid(unit) and unit.unit_type == 3:
			labor += 1
	for type in ([3] if labor < 4 else []) + [1, 2, 0]:
		var stats: Dictionary = load("res://scripts/unit.gd").STATS[type]
		var cost: float = game._unit_cost(stats)
		if game._supplies < cost + reserve:
			continue
		for cell in game.board.all_cells():
			if game._can_place(cell) and game._try_build(cell, type, false):
				return
