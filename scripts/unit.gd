class_name Unit
extends Node2D

## 三种船（占位图：三个颜色的方块）。
##   哨船：不攻击，范围内减速敌人（牵制），血最厚。
##   火箭船：射速快、单体伤害，命中后持续燃烧。
##   炮船：射速慢、范围伤害，有概率一击必杀。

signal died(unit: Unit)
signal move_finished

enum Type { SENTRY, ROCKET, CANNON, LABOR }

const STATS := {
	Type.SENTRY: {
		"name": "哨船",
		"color": Color(0.28, 0.55, 0.88),
		"cost": 3.0,
		"command_cost": 0.0,
		"morale_loss": 3.0,
		"hp": 200.0,
		"range": 2.6,
		"attack": 0.0,
		"interval": 1.2,
		"slow": 0.55,
		"move_speed": 0.56,     # 约 3.1 秒一格，全场最快
		"desc": "不攻击 · 范围内敌人减速 45%",
	},
	Type.ROCKET: {
		"name": "火箭船",
		"color": Color(0.92, 0.52, 0.26),
		"cost": 21.0,
		"command_cost": 0.0,
		"morale_loss": 12.0,
		"hp": 55.0,
		"range": 5.2,
		"attack": 5.2,
		"interval": 1.2,
		"burn_dps": 3.0,
		"burn_time": 4.0,
		"move_speed": 0.3464,   # 5 秒一格
		"desc": "单体 · 命中后燃烧 4 秒（每秒 3 点）",
	},
	Type.LABOR: {
		"name": "民夫",
		"color": Color(0.45, 0.62, 0.42),
		"cost": 8.0,
		"command_cost": 1.0,
		"morale_loss": 3.0,
		"hp": 80.0,
		"range": 2.0,
		"attack": 0.0,
		"interval": 0.0,
		"move_speed": 0.30,
		"desc": "不攻击 · 粮草产出 +30%（最多 +120%）",
	},
	Type.CANNON: {
		"name": "炮船",
		"color": Color(0.58, 0.47, 0.78),
		"cost": 16.0,
		"command_cost": 0.0,
		"morale_loss": 8.0,
		"hp": 55.0,
		"range": 3.5,
		"attack": 14.2,
		"interval": 2.6,
		"aoe_radius": 1.3,
		"instakill": 0.0,
		"move_speed": 0.2794,   # 6.2 秒一格
		"desc": "范围伤害 · 输出低于火箭船",
	},
}

const PROJECTILE_SCENE := preload("res://scenes/entities/projectile.tscn")
const FX_SMOKE := preload("res://assets/fx/smoke.png")
## 每种船一张图。
const SHIP_TEXTURES := {
	Type.SENTRY: preload("res://assets/ships/sentry.png"),
	Type.ROCKET: preload("res://assets/ships/rocket.png"),
	Type.CANNON: preload("res://assets/ships/cannon.png"),
	Type.LABOR: preload("res://art/units/static/labor.png"),
}
## 船在棋盘上的显示宽度（格）。
const SHIP_WIDTHS := {
	Type.SENTRY: 1.55,
	Type.ROCKET: 1.85,
	Type.CANNON: 1.95,
	Type.LABOR: 1.75,
}
## 船体（船壳）对准格子的竖向偏移：新船图桅杆很高，要把船体往上提。
## 血条高度：小船贴得近一点，大船在高处。
const SHIP_BAR_Y := {
	Type.SENTRY: -0.70,
	Type.ROCKET: -1.85,
	Type.CANNON: -1.90,
	Type.LABOR: -1.05,
}
const SHIP_Y_OFFSETS := {
	Type.SENTRY: -0.05,
	Type.ROCKET: -0.52,
	Type.CANNON: -0.58,
	Type.LABOR: -0.10,
}
const STEP_TRAVEL_SPEED := 4.5   # 单位/秒，逐格移动的行进速度
const STEP_PAUSE := 0.0          # 不停顿，连续滑行

var unit_type := Type.SENTRY
var stats: Dictionary = {}
var cost := 0.0
var max_hp := 100.0
var hp := 100.0

var _cooldown := 0.0
var _thrust_offset := Vector2.ZERO
var _moving := false
var _stepping := false
var _step_points := PackedVector2Array()
var _step_index := 0
var _step_wait := 0.0
var _step_speed := STEP_TRAVEL_SPEED
var _held := false
var _dead := false
var _flash_time := 0.0
var _stun_time := 0.0
var _burn_time := 0.0
var _burn_dps := 0.0
var _ship: Sprite2D
## 外观风格：ship = 船（第一关），infantry = 步兵逐帧动画（第二关）
var art_style := "ship"
var anim_id := ""
var _ship_base_y := -0.05
## 步兵立绘的基础缩放（呼吸效果的基准）
var _ship_base_scale := Vector2.ONE
## 各兵种立绘的目标高度（格）：长矛兵带长枪，需要更高才不会显小
const INFANTRY_HEIGHTS := {"spear": 2.05, "musket": 1.6, "cannon": 1.85, "labor": 1.65}
## 立绘默认朝向（true = 面朝右）
var _art_faces_right := true
var _bar_y := -0.70
## 士气倍率：由 game.gd 每帧写入（0.65 ~ 1.20）。
var morale_mult := 1.0
## 全局阶段倍率：最后 2 分钟我方攻击力降到最低。
var game_attack_mult := 1.0
var _tier := 4
var _bob_time := 0.0
## 正在航行时，起点格到这里为止一直保持占用（不允许别人借道）。
var travel_origin := Vector2i(-1, -1)
## 被拖动时敌人不索敌、不攻击。
var being_dragged := false
## 是否受“中间隔着单位就打不到”的限制（第一关船战开，第二关步兵关）
var line_of_sight := true
## 关卡给额外加的近战伤害 / 射程（第二关的长矛兵用）
var bonus_attack := 0.0
var bonus_range := 0.0
## 正在船坞维修：回血期间不开火、不开光环。
var repairing := false
## 放置时的虚影：不进 units 组，敌人不会索敌它。
var is_ghost := false


func _ready() -> void:
	if not is_ghost:
		add_to_group("units")
	_ship = Sprite2D.new()
	_ship.centered = true
	_ship.position = Vector2(0.0, -0.05)
	add_child(_ship)
	_refresh_ship(true)
	if art_style == "infantry":
		_build_infantry_sprite()


func setup(type: Type) -> void:
	unit_type = type
	stats = STATS[type]
	cost = stats.cost
	max_hp = stats.hp
	hp = max_hp
	_step_speed = stats.get("move_speed", STEP_TRAVEL_SPEED)
	_refresh_ship(true)
	queue_redraw()


## 血量挡位：4 = 满血，1 = 快沉了。
func _tier_for_hp() -> int:
	if max_hp <= 0.0:
		return 1
	return clampi(ceili(hp / max_hp * 4.0), 1, 4)


## 把某个目录下的 frame_xxx.png 读进 SpriteFrames 的一个动画里。
func _load_anim_frames(frames: SpriteFrames, anim_name: String, pattern: String) -> int:
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, 12.0)
	frames.set_animation_loop(anim_name, true)
	var index := 0
	while index < 64:
		var path := pattern % index
		if not ResourceLoader.exists(path):
			break
		var tex := load(path) as Texture2D
		if tex == null:
			break
		frames.add_frame(anim_name, tex)
		index += 1
	return index


## 步兵：用 art/units/static/<id>.png 的静态立绘。
func _build_infantry_sprite() -> void:
	if anim_id == "" or _ship == null:
		return
	var tex := _static_unit_texture(anim_id)
	if tex == null:
		return
	_ship.texture = tex
	_art_faces_right = anim_id == "musket" or anim_id == "cannon"
	_ship.flip_h = not _art_faces_right
	var target_height: float = float(INFANTRY_HEIGHTS.get(anim_id, 1.6))
	var factor := target_height / maxf(1.0, float(tex.get_height()))
	_ship.scale = Vector2(factor, factor)
	_ship_base_scale = Vector2(factor, factor)
	_ship_base_y = -0.1
	_ship.position = Vector2(0.0, _ship_base_y)
	_bar_y = -target_height * 0.72


func _static_unit_texture(id: String) -> Texture2D:
	var path := "res://art/units/static/" + id + ".png"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## 换上对应的船图，按格宽缩放。
func _refresh_ship(force := false) -> void:
	if _ship == null:
		return
	if art_style == "infantry":
		return
	var tier := _tier_for_hp()
	if not force and tier == _tier and _ship.texture != null:
		return
	_tier = tier
	var texture: Texture2D = SHIP_TEXTURES.get(unit_type)
	if texture == null:
		return
	_ship.texture = texture
	var width: float = SHIP_WIDTHS.get(unit_type, 1.6)
	var factor := width / maxf(1.0, float(texture.get_width()))
	_ship.scale = Vector2(factor, factor)
	_ship_base_y = SHIP_Y_OFFSETS.get(unit_type, -0.05)
	_bar_y = SHIP_BAR_Y.get(unit_type, -0.70)
	_ship.position = Vector2(0.0, _ship_base_y)


## 攻击力随挡位变化：1 档 = 50%，4 档 = 100%。
func _damage_multiplier() -> float:
	return 0.5 + 0.5 * float(_tier - 1) / 3.0


## 维修：返回实际回复量。
func repair(amount: float) -> float:
	var missing := max_hp - hp
	if missing <= 0.0:
		return 0.0
	var healed := minf(amount, missing)
	hp += healed
	_refresh_ship(true)
	queue_redraw()
	return healed


func _process(delta: float) -> void:
	if _dead:
		return
	if being_dragged:
		modulate = Color(1, 1, 1, 0.45)
	_bob_time += delta

	if _ship != null:
		if art_style == "infantry":
			# 步兵：轻微呼吸感（上下小幅浮动 + 极轻的缩放起伏），不摇摆
			_thrust_offset = _thrust_offset.move_toward(Vector2.ZERO, delta * 2.0)
			_ship.position = Vector2(0.0, _ship_base_y + sin(_bob_time * 2.1) * 0.03) + _thrust_offset
			_ship.rotation = 0.0
			var breathe := 1.0 + sin(_bob_time * 2.1) * 0.012
			_ship.scale = _ship_base_scale * breathe
		else:
			# 水面摇晃：上下浮 + 轻微横摆 + 小幅侧倾
			_ship.position.y = _ship_base_y + sin(_bob_time * 2.2) * 0.02
			_ship.position.x = sin(_bob_time * 0.85) * 0.02
			_ship.rotation = sin(_bob_time * 1.35) * 0.035
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0:
			modulate = Color.WHITE
	if _burn_time > 0.0:
		_burn_time -= delta
		_apply_damage(_burn_dps * delta, false)
		queue_redraw()
		if _dead:
			return
	var stunned := _stun_time > 0.0
	if stunned:
		_stun_time -= delta
	if _stepping:
		# 逐格移动中也会走到下面的攻击逻辑：移动时照样能开火。
		_advance_step(delta)
	elif _held:
		# 被玩家按住的单位不开火；普通平移（_moving）不拦
		return
	if stunned:
		# 眩晕只停开火/光环，不停移动
		return
	if repairing:
		# 维修中不开火、不开光环
		return

	if unit_type == Type.SENTRY:
		_apply_slow_aura()
		if _effective_attack() <= 0.0:
			return
	if _effective_attack() <= 0.0:
		# 民夫这类不攻击的单位：不进入开火循环
		return

	_cooldown -= delta
	if _cooldown <= 0.0:
		var target = _find_target()
		if target != null:
			_fire(target)


func _apply_slow_aura() -> void:
	var radius: float = stats.range
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if position.distance_to(enemy.position) <= radius:
			enemy.apply_slow(stats.slow, 0.15)


## 目标和炮口之间有没有别的我方船挡着。
func _line_blocked(target) -> bool:
	if not line_of_sight:
		return false
	var from := global_position
	var to: Vector2 = target.global_position
	var direction := to - from
	var length := direction.length()
	if length < 0.05:
		return false
	var forward := direction / length
	var perpendicular := Vector2(-forward.y, forward.x)
	# 我方船、敌方船都算遮挡：谁的炮弹都怕中间隔着一条船
	for group_name in ["units", "enemies"]:
		for other in get_tree().get_nodes_in_group(group_name):
			if other == self or other == target or not is_instance_valid(other):
				continue
			if other.get("being_dragged") == true:
				continue
			var offset: Vector2 = other.global_position - from
			var along := offset.dot(forward)
			if along <= 0.2 or along >= length - 0.3:
				continue
			if absf(offset.dot(perpendicular)) < 0.8:
				return true
	return false


## 找一个射程内、而且炮线没被友军挡住的敌人；被挡住就打不了。
func _effective_attack() -> float:
	return float(stats.get("attack", 0.0)) + bonus_attack


func _effective_range() -> float:
	if unit_type == Type.SENTRY:
		return bonus_range
	return float(stats.range)


func _find_target():
	var best = null
	var best_distance: float = _effective_range()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var distance: float = position.distance_to(enemy.position)
		if distance > best_distance and not is_equal_approx(distance, best_distance):
			continue
		if _line_blocked(enemy):
			continue
		best = enemy
		best_distance = distance
	return best


func _fire(target) -> void:
	_cooldown = stats.interval
	var angle: float = (target.position - position).angle()
	var damage: float = _effective_attack() * _damage_multiplier() * morale_mult * game_attack_mult
	if unit_type == Type.SENTRY:
		var direction := position.direction_to(target.position)
		_thrust_offset = direction * 0.22
		if _ship != null and not is_zero_approx(direction.x):
			_ship.flip_h = (direction.x > 0.0) != _art_faces_right
		target.take_damage(damage)
		return
	var projectile = PROJECTILE_SCENE.instantiate()
	if unit_type == Type.ROCKET:
		projectile.setup_rocket(target, damage, stats.burn_dps, stats.burn_time)
		# 火矢离弦：弓弦 + 引信嘶响
		Sfx.play("rocket")
	else:
		projectile.setup_shell(target, damage, float(stats.get("aoe_radius", 0.0)), float(stats.get("instakill", 0.0)))
		# 炮船 / 火炮兵：炮口爆响
		Sfx.play("cannon")
	get_parent().add_child(projectile)
	projectile.position = position
	projectile.rotation = angle


func take_damage(amount: float) -> void:
	_apply_damage(amount, true)


func _apply_damage(amount: float, flash: bool) -> void:
	if _dead or being_dragged:
		return
	hp = maxf(0.0, hp - amount)
	_refresh_ship()
	if flash and not being_dragged:
		_flash_time = 0.10
		modulate = Color(1.6, 1.6, 1.6)
	queue_redraw()
	if hp <= 0.0:
		_die()


## 被倭刀船眩晕：一定时间内不攻击、不开光环。
func stun(duration: float) -> void:
	_stun_time = maxf(_stun_time, duration)


## 持续伤害（倭刀船 / 炸弹船点燃）。
func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_time = maxf(_burn_time, duration)


func _die() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("units")
	died.emit(self)
	# 沉船反馈：墨烟 + 缩小旋转淡出
	Fx.play(get_parent(), position, FX_SMOKE, 2.2, 0.5, 0.6)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(0.7, 0.7), 0.6)
	tween.tween_property(self, "rotation", 0.22, 0.6)
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(queue_free)


## 平移到新位置；途中不能开火。
func move_to(target_position: Vector2, duration: float) -> void:
	_moving = true
	var tween := create_tween()
	tween.tween_property(self, "position", target_position, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_on_move_finished)


## 沿一串格子中心逐格移动：走一格 → 停 STEP_PAUSE 秒 → 走下一格。
func move_through(points: PackedVector2Array, speed := -1.0) -> void:
	if points.is_empty():
		return
	_stepping = true
	_moving = false
	_step_points = points
	_step_index = 0
	_step_wait = 0.0
	if speed > 0.0:
		_step_speed = speed


func _advance_step(delta: float) -> void:
	if _step_wait > 0.0:
		_step_wait -= delta
		return
	if _step_index >= _step_points.size():
		_finish_step()
		return
	var target := _step_points[_step_index]
	var to_target := target - position
	# 朝向行进方向（船图默认朝左，向右走时水平翻转）
	if absf(to_target.x) > 0.05:
		if art_style == "infantry":
			# 立绘默认朝向不同：默认朝右的就反过来
			_ship.flip_h = (to_target.x > 0.0) != _art_faces_right
		else:
			_ship.flip_h = to_target.x > 0.0
	var step := _step_speed * delta
	if to_target.length() <= step:
		position = target
		_step_index += 1
		if _step_index >= _step_points.size():
			_finish_step()
		else:
			_step_wait = STEP_PAUSE
	else:
		position += to_target.normalized() * step


func _finish_step() -> void:
	_stepping = false
	_step_points = PackedVector2Array()
	_step_index = 0
	_step_wait = 0.0
	move_finished.emit()


func is_moving() -> bool:
	return _moving or _stepping


func _on_move_finished() -> void:
	_moving = false
	move_finished.emit()


## 被拖动 / 从基地滑出期间抓住单位：不找目标、不开火。
func set_held(value: bool) -> void:
	_held = value


func _draw() -> void:
	if _dead:
		return

	# 血条
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-0.45, _bar_y, 0.90, 0.09), Color(0.0, 0.0, 0.0, 0.42))
	var bar_color := Color(0.36, 0.80, 0.42)
	if ratio <= 0.25:
		bar_color = Color(0.90, 0.25, 0.20)
	elif ratio <= 0.5:
		bar_color = Color(0.95, 0.70, 0.25)
	draw_rect(Rect2(-0.45, _bar_y, 0.90 * ratio, 0.09), bar_color)

	# 燃烧中的火焰（DoT 表现）
	if _burn_time > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		for i in 3:
			var fx := sin(t * 9.0 + i * 2.1) * 0.22
			var fy := -0.50 - i * 0.12
			draw_circle(Vector2(fx, fy), 0.09, Color(1.0, 0.55 + 0.15 * sin(t * 8.0 + i), 0.12, 0.55))
