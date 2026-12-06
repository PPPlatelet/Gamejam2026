class_name Enemy
extends Node2D

## 敌人：沿格子中心连成的折线前进，有血量；会被减速、燃烧，也会伤害附近的单位。
##
## 三种类型：
##   倭刀船   —— 基础敌人，近战命中会眩晕目标并造成持续伤害。
##   冲锋船   —— 给 5 格内的敌人加移速和攻速；能打到我方单位时停下单体攻击。
##   炸弹船   —— 远程抛掷，落点范围伤害 + 点燃。

signal reached_base(enemy: Enemy)
signal died(enemy: Enemy)

const HexBoardClass := preload("res://scripts/hex_board.gd")
const BOOM_SCENE := preload("res://scenes/entities/boom.tscn")
const FX_SMOKE := preload("res://assets/fx/smoke.png")
const FX_BURST := preload("res://assets/fx/burst.png")
const BOMB_PROJECTILE := preload("res://scripts/bomb_projectile.gd")
const FIRE_ARROW_SCRIPT := preload("res://scripts/fire_arrow.gd")
## 贴图里船体的实际宽度（像素，按 alpha 包围盒量出来的），
## 用它算缩放，燃烧图和原图的大小才能一致。
const TEXTURE_CONTENT_WIDTHS := {
	"res://assets/enemies/sword.png": 1100.0,
	"res://assets/enemies/charge.png": 1108.0,
	"res://assets/enemies/bomb.png": 1118.0,
	"res://art/enemies/burning_sword.png": 688.0,
	"res://art/enemies/burning_charge.png": 826.0,
	"res://art/enemies/burning_bomb.png": 654.0,
}

## 中燃烧（DoT）时换成的着火贴图
const BURNING_TEXTURES := {
	Type.SWORD: preload("res://art/enemies/burning_sword.png"),
	Type.CHARGE: preload("res://art/enemies/burning_charge.png"),
	Type.BOMB: preload("res://art/enemies/burning_bomb.png"),
}

enum Type { SWORD, CHARGE, BOMB }

const TEXTURES := {
	Type.SWORD: preload("res://assets/enemies/sword.png"),
	Type.CHARGE: preload("res://assets/enemies/charge.png"),
	Type.BOMB: preload("res://assets/enemies/bomb.png"),
}
## 各船在棋盘上的显示宽度（格）。
## 第二关的陆战敌人：浪人 / 长枪兵 / 弓箭手
const LAND_TEXTURES := {
	0: preload("res://art/enemies/units/ronin.png"),
	1: preload("res://art/enemies/units/spearman.png"),
	2: preload("res://art/enemies/units/archer.png"),
}
const LAND_HEIGHTS := {0: 2.00, 1: 2.10, 2: 2.00}
## 陆战关的显示名（数值仍沿用船的配置）
const LAND_NAMES := {0: "浪人", 1: "长枪兵", 2: "弓箭手"}

const TARGET_WIDTHS := {
	Type.SWORD: 1.95,
	Type.CHARGE: 2.05,
	Type.BOMB: 2.2,
}
## 船体对准格子的竖向偏移（桅杆高，船体往上提）。
const SPRITE_Y_OFFSETS := {
	Type.SWORD: -0.55,
	Type.CHARGE: -0.6,
	Type.BOMB: -0.65,
}

const STATS := {
	Type.SWORD: {
		"name": "倭刀船",
		"hp": 45.0,
		"speed": 0.1200,   # 6 秒一格
		"damage": 30.0,
		"interval": 5.0,
		"range": 0.7,
		"vision": 14.0,
		"stun": 0.4,
		"bleed_dps": 0.0,
		"bleed_time": 0.0,
		"color": Color(0.95, 0.45, 0.42),
		"scale": 1.1,
	},
	Type.CHARGE: {
		"name": "冲锋船",
		"hp": 60.0,
		"speed": 0.19,     # 约 5.3 秒一格
		"damage": 6.0,
		"interval": 1.0,
		"range": 2.5,
		"vision": 14.0,
		"buff_radius_cells": 5.0,   # 5 格内给友军加 buff
		"buff_move": 1.5,
		"buff_attack": 1.5,
		"color": Color(1.0, 0.76, 0.36),
		"scale": 1.15,
	},
	Type.BOMB: {
		"name": "炸弹船",
		"hp": 50.0,
		"speed": 0.16,     # 约 6.3 秒一格
		"damage": 0.0,
		"interval": 2.8,
		"range": 2.6,
		"vision": 12.0,
		"explode_range": 3.3,
		"explode_damage": 24,
		"explode_radius": 2.3,
		"ignite_dps": 0.0,
		"ignite_time": 0.0,
		"color": Color(0.45, 0.40, 0.52),
		"scale": 1.3,
	},
}

const BAR_WIDTH := 0.82
const BAR_HEIGHT := 0.10
const BAR_TOP := -0.64
## 每走到一格后停下等多久，再走下一格。
const PAUSE_PER_CELL := 0.0

var enemy_type := Type.SWORD
var display_name := "倭刀船"
var speed_cells := 0.1667
var speed := 2.6                    # 单位 / 秒（1 单位 = 六边形半径）
var max_hp := 55.0
var hp := 55.0
var attack_damage := 8.0
var attack_interval := 1.0
var attack_range := 2.1

var stun_time := 0.0
var bleed_dps := 0.0
var bleed_time := 0.0
var explode_range := 0.0
var explode_damage := 0.0
var explode_radius := 0.0
var ignite_dps := 0.0
var ignite_time := 0.0
var buff_radius := 0.0
var buff_move := 1.0
var buff_attack := 1.0

var counts_as_kill := true
## 从哪个方向进场（下 / 右下 / 右），用来维持每边至少 2 个。
var spawn_group := ""
## 已经抵达基地、正在持续攻击基地。
var sieging := false
## true 时用陆战立绘（第二关），false 用船图
var use_land_art := false
## 倭刀船近战射程下限（第一关 0 = 用原始 0.7，第二关 2.0 才能打到相邻格）
var melee_reach := 0.0
## 路被堵死时贴着城墙砸墙：停在原地一直打附近的我方单位
var hold_position := false
## 动态难度：由 game.gd 在生成时写入（我方船越多、越到后期，伤害越高）。
var attack_mult := 1.0
## 索敌视野：远大于攻击范围（看得远、打得近）。
var vision_range := 6.0
## 正在集结（我方挤成一团时，先集合再进攻）。
var gathering := false
var _burning_visual := false
var waypoint := Vector2i(-1, -1)

var _points := PackedVector2Array()
var _index := 0
var _done := false
var _dead := false
var _flash_time := 0.0
var _burn_time := 0.0
var _burn_dps := 0.0
var _slow_factor := 1.0
var _slow_time := 0.0
var _attack_timer := 0.0
## 正在追我方单位（全图索敌）。
var chasing := false
var chase_cell := Vector2i(-1, -1)
var _wait_time := 0.0
var _jitter := 0.0
var _buff_move_now := 1.0
var _buff_attack_now := 1.0
var _buff_time := 0.0
var _tint := Color.WHITE
var _size := 1.0
var _texture: Texture2D
var _target_width := 2.3
var _base_sprite_scale := Vector2.ONE
var _bob_time := 0.0
var _sprite_y_offset := 0.0

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	add_to_group("enemies")
	_base_sprite_scale = _sprite.scale


## 按类型设置血量、速度、攻击和特性。要在 add_child 之前调用。
func configure(type: Type) -> void:
	enemy_type = type
	var data: Dictionary = STATS[type]
	display_name = LAND_NAMES.get(type, data.name) if use_land_art else data.name
	speed_cells = data.speed
	max_hp = data.hp
	hp = max_hp
	attack_damage = data.get("damage", 0.0)
	attack_interval = data.get("interval", 1.0)
	vision_range = float(data.get("vision", 6.0))
	attack_range = float(data.get("range", 2.1))
	# 近战射程下限由关卡决定：第一关保持原始 0.7，第二关可放宽到相邻格
	if type == Type.SWORD and melee_reach > 0.0:
		attack_range = maxf(attack_range, melee_reach)
	stun_time = data.get("stun", 0.0)
	bleed_dps = data.get("bleed_dps", 0.0)
	bleed_time = data.get("bleed_time", 0.0)
	explode_range = data.get("explode_range", 0.0)
	explode_damage = data.get("explode_damage", 0.0)
	explode_radius = data.get("explode_radius", 0.0)
	ignite_dps = data.get("ignite_dps", 0.0)
	ignite_time = data.get("ignite_time", 0.0)
	buff_radius = float(data.get("buff_radius_cells", 0.0)) * HexBoardClass.HEX_WIDTH
	buff_move = data.get("buff_move", 1.0)
	buff_attack = data.get("buff_attack", 1.0)
	_tint = Color.WHITE
	_size = data.get("scale", 1.0)
	_texture = TEXTURES.get(type)
	if use_land_art:
		_texture = LAND_TEXTURES.get(type, _texture)
	_target_width = TARGET_WIDTHS.get(type, 2.3)
	queue_redraw()


func set_max_hp(value: float) -> void:
	max_hp = maxf(1.0, value)
	hp = max_hp
	queue_redraw()


## points 是格子中心的序列（从出生点一直到基地）。
func setup(points: PackedVector2Array, cells_per_second: float) -> void:
	_jitter = randf_range(-0.24, 0.24)
	_points = _with_jitter(points)
	speed = cells_per_second * HexBoardClass.HEX_WIDTH   # 一格 ≈ 1.732 个单位
	_index = 0
	if _sprite != null:
		if _texture != null:
			_sprite.texture = _texture
			var factor := _texture_factor(_texture)
			_base_sprite_scale = Vector2(factor, factor)
		_sprite.modulate = _tint
		_sprite.scale = _base_sprite_scale * _size
		_sprite_y_offset = SPRITE_Y_OFFSETS.get(enemy_type, 0.0)
		if use_land_art:
			_sprite_y_offset = -0.30
		_sprite.position = Vector2(0.0, _sprite_y_offset)
	if _points.is_empty():
		_arrive()
		return
	position = _points[0]
	if _points.size() > 1:
		_index = 1
		if _sprite != null:
			_sprite.flip_h = (_points[1] - _points[0]).x < 0.0
	else:
		_arrive()


## 棋盘变化（放塔 / 拆塔）后重新给一条路。cells 的第一格是它当前所在格。
func follow_cells(cells: Array[Vector2i], board: HexBoardClass) -> void:
	var points := PackedVector2Array()
	for cell in cells:
		points.append(board.cell_center(cell))
	if points.size() > 1:
		points.remove_at(0)
	_points = _with_jitter(points)
	_index = 0
	if _points.is_empty():
		_arrive()


## 给路线加一点左右偏移，让每个敌人的走线不完全重合。
func _with_jitter(points: PackedVector2Array) -> PackedVector2Array:
	if _jitter == 0.0 or points.is_empty():
		return points
	var result := points.duplicate()
	for i in result.size():
		var tangent: Vector2
		if i == 0 and result.size() > 1:
			tangent = result[1] - result[0]
		elif i == result.size() - 1:
			tangent = result[i] - result[i - 1]
		else:
			tangent = result[i + 1] - result[i - 1]
		if tangent.length() > 0.01:
			result[i] += tangent.normalized().orthogonal() * _jitter
	return result


func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_time = maxf(_burn_time, duration)


func apply_slow(factor: float, duration: float) -> void:
	_slow_factor = minf(_slow_factor, factor)
	_slow_time = maxf(_slow_time, duration)


## 冲锋船给的光环：移动 / 攻击加速。
func apply_buff(move_mult: float, attack_mult: float, duration: float) -> void:
	_buff_move_now = maxf(_buff_move_now, move_mult)
	_buff_attack_now = maxf(_buff_attack_now, attack_mult)
	_buff_time = maxf(_buff_time, duration)


func take_damage(amount: float) -> void:
	_apply_damage(amount, true)


func _apply_damage(amount: float, flash: bool) -> void:
	# 注意：不要因为 _done（已经停在基地攻城）就免疫伤害，否则攻城中的敌人会变成无敌
	if _dead:
		return
	hp = maxf(0.0, hp - amount)
	if flash:
		_flash_time = 0.12
		modulate = Color(1.7, 1.7, 1.7)
	queue_redraw()
	if hp <= 0.0:
		_die()


func _process(delta: float) -> void:
	if _dead:
		return
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0:
			modulate = Color.WHITE

	# 燃烧、减速、加速这些状态与“在走路 / 在攻城”无关，统一先结算。
	if _burn_time > 0.0:
		_burn_time -= delta
		_apply_damage(_burn_dps * delta, false)
		queue_redraw()
		if _dead:
			return
	_update_burning_visual()

	if _slow_time > 0.0:
		_slow_time -= delta
		if _slow_time <= 0.0:
			_slow_factor = 1.0

	if _buff_time > 0.0:
		_buff_time -= delta
		if _buff_time <= 0.0:
			_buff_move_now = 1.0
			_buff_attack_now = 1.0

	if _done:
		# 攻城 / 砸墙中的敌人不移动，但会反击、也会照常燃烧和投弹
		if sieging or hold_position:
			var reach := attack_range
			if hold_position:
				reach = maxf(attack_range, 2.1)
			var victim = _find_unit(reach)
			if victim != null:
				_sprite.flip_h = (victim.position - position).x < 0.0
				_attack_timer -= delta * _attack_speed()
				if _attack_timer <= 0.0:
					_attack_timer = attack_interval
					if enemy_type == Type.BOMB:
						_bombard(victim)
					else:
						_attack(victim)
			queue_redraw()
		return

	# 水面摇晃
	_bob_time += delta
	if _sprite != null:
		_sprite.rotation = sin(_bob_time * 1.3) * 0.03
		_sprite.position.y = _sprite_y_offset + sin(_bob_time * 2.0) * 0.02

	# 冲锋船：给附近的敌人加速，自己不攻击。
	if enemy_type == Type.CHARGE:
		_buff_nearby()
		# 能打到我方单位就停下来单体攻击
		var charge_target = _find_unit(attack_range)
		if charge_target != null:
			_sprite.flip_h = (charge_target.position - position).x < 0.0
			_attack_timer -= delta * _attack_speed()
			if _attack_timer <= 0.0:
				_attack_timer = attack_interval
				_attack(charge_target)
			return
		_walk(delta)
		return

	# 炸弹船：远程抛掷，落点范围伤害（不再自爆）
	if enemy_type == Type.BOMB:
		var bomb_target = _find_unit(attack_range)
		# 抛弹线路上被任何船挡住就打不了，只能先挪位置
		if bomb_target != null and _bomb_line_blocked(bomb_target):
			_walk(delta)
			return
		if bomb_target != null:
			_sprite.flip_h = (bomb_target.position - position).x < 0.0
			_attack_timer -= delta * _attack_speed()
			if _attack_timer <= 0.0:
				_attack_timer = attack_interval
				_bombard(bomb_target)
			return
		_walk(delta)
		return

	# 其余敌人：附近有船就停下来先把它打掉。
	var victim = _find_unit(attack_range)
	if victim != null:
		_sprite.flip_h = (victim.position - position).x < 0.0
		_attack_timer -= delta * _attack_speed()
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			_attack(victim)
		return

	_walk(delta)


func _walk(delta: float) -> void:
	# 走一格 → 停一会儿 → 再走下一格。
	if _wait_time > 0.0:
		_wait_time -= delta
		return
	if _points.is_empty():
		return
	var slow_scale := _slow_factor if _slow_time > 0.0 else 1.0
	var buff := _buff_move_now if _buff_time > 0.0 else 1.0
	var target := _points[_index]
	var to_target := target - position
	var step := speed * slow_scale * buff * delta
	if to_target.length() <= step:
		position = target
		_index += 1
		if _index >= _points.size():
			_arrive()
		else:
			_wait_time = PAUSE_PER_CELL
	else:
		position += to_target.normalized() * step
		_sprite.flip_h = to_target.x < 0.0


func _attack_speed() -> float:
	return _buff_attack_now if _buff_time > 0.0 else 1.0


func _attack(victim) -> void:
	# 冲锋船：射一支火矢过去（有飞行过程）
	if enemy_type == Type.CHARGE:
		_shoot_fire_arrow(victim)
		return
	victim.take_damage(attack_damage * attack_mult)
	if stun_time > 0.0:
		victim.stun(stun_time)
	if bleed_dps > 0.0:
		victim.apply_burn(bleed_dps, bleed_time)


## 射出一支火矢，命中时才结算伤害。
func _shoot_fire_arrow(victim) -> void:
	if get_parent() == null or victim == null:
		return
	var dmg := attack_damage * attack_mult
	var arrow = FIRE_ARROW_SCRIPT.new()
	get_parent().add_child(arrow)
	arrow.position = position
	# 敌方弓手放箭：比自己家的火矢轻一点，不抢主角的声音
	Sfx.play("bow", -4.0)
	arrow.setup(victim, dmg, func(t) -> void:
		if is_instance_valid(t):
			t.take_damage(dmg))


## 燃烧中被点燃时换成着火的船图，熄灭后换回来。
## 按“船体实际宽度”算缩放，避免燃烧图换上去大小跳变。
func _texture_factor(tex: Texture2D) -> float:
	if use_land_art:
		var target_height := float(LAND_HEIGHTS.get(enemy_type, 2.0))
		return target_height / maxf(1.0, float(tex.get_height()))
	var content_width := float(TEXTURE_CONTENT_WIDTHS.get(tex.resource_path, tex.get_width()))
	return _target_width / maxf(1.0, content_width)


func _update_burning_visual() -> void:
	if use_land_art:
		return
	var burning: bool = _burn_time > 0.0
	if burning == _burning_visual or _sprite == null:
		return
	_burning_visual = burning
	var tex: Texture2D = BURNING_TEXTURES.get(enemy_type) if burning else TEXTURES.get(enemy_type)
	if tex == null:
		return
	_sprite.texture = tex
	var factor := _texture_factor(tex)
	_base_sprite_scale = Vector2(factor, factor)
	_sprite.scale = _base_sprite_scale * _size


func _buff_nearby() -> void:
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not is_instance_valid(other):
			continue
		if position.distance_to(other.position) <= buff_radius:
			other.apply_buff(buff_move, buff_attack, 0.25)


## 往目标位置抛炸弹：先飞过去（有飞行表现），落点再结算范围伤害并点燃。
func _bombard(target_node) -> void:
	if get_parent() == null:
		return
	var bomb = BOMB_PROJECTILE.new()
	get_parent().add_child(bomb)
	bomb.position = position
	# 敌方抛弹：比自家炮更闷更低，听得出来是「对面」在打
	Sfx.play("enemy_cannon", -2.0)
	bomb.target = target_node
	var owner_ref: WeakRef = weakref(self)
	bomb.on_hit = func(impact: Vector2) -> void:
		var owner: Object = owner_ref.get_ref()
		if owner != null and is_instance_valid(owner):
			owner._blast(impact)


## 炸弹落点结算。
func _blast(center: Vector2) -> void:
	for unit in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(unit) or unit.being_dragged or unit.is_ghost:
			continue
		if unit.position.distance_to(center) <= explode_radius:
			unit.take_damage(explode_damage * attack_mult)
			if ignite_dps > 0.0:
				unit.apply_burn(ignite_dps, ignite_time)
	var boom = BOOM_SCENE.instantiate()
	boom.radius = explode_radius
	get_parent().add_child(boom)
	boom.position = center
	Fx.play(get_parent(), center, FX_BURST, explode_radius * 1.6, 0.55, 0.5)


## 抛弹线路上有没有船挡着（我方船、别的敌船都算）。
func _bomb_line_blocked(target) -> bool:
	var from := global_position
	var to: Vector2 = target.global_position
	var direction := to - from
	var length := direction.length()
	if length < 0.05:
		return false
	var forward := direction / length
	var perpendicular := Vector2(-forward.y, forward.x)
	for group_name in ["enemies", "units"]:
		for other in get_tree().get_nodes_in_group(group_name):
			if other == self or other == target or not is_instance_valid(other):
				continue
			var offset: Vector2 = other.global_position - from
			var along := offset.dot(forward)
			if along <= 0.2 or along >= length - 0.3:
				continue
			if absf(offset.dot(perpendicular)) < 0.8:
				return true
	return false


## 附近最近的单位（用来攻击 / 自爆）。
func _find_unit(radius: float):
	var best = null
	var best_distance := radius
	for unit in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(unit) or unit.being_dragged or unit.is_ghost:
			continue
		var distance: float = position.distance_to(unit.position)
		if distance <= best_distance:
			best = unit
			best_distance = distance
	return best


func _arrive() -> void:
	if _done:
		return
	_done = true
	reached_base.emit(self)


## 走到半路（追人路线走完但不在基地）：重新出发，避免在野地里“攻城”。
func resume_route(cells: Array[Vector2i], board: HexBoardClass) -> void:
	if _dead:
		return
	_done = false
	sieging = false
	follow_cells(cells, board)


func _die() -> void:
	if _dead:
		return
	_dead = true
	_done = true
	remove_from_group("enemies")
	set_process(false)
	Fx.play(get_parent(), position, FX_SMOKE, 1.3, 0.45, 0.6)
	died.emit(self)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.35, 1.35), 0.18)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
	tween.tween_callback(queue_free)


func _draw() -> void:
	# 攻城中的敌人：红色脉冲圈，提示基地正在被打
	if sieging and not _dead:
		var pulse := 0.45 + 0.2 * sin(Time.get_ticks_msec() * 0.006)
		draw_arc(Vector2.ZERO, 1.05, 0.0, TAU, 32, Color(0.85, 0.18, 0.12, pulse), 0.06, true)

	# 燃烧中的火焰（DoT 表现）
	if _burn_time > 0.0 and not _dead and not _burning_visual:
		var t := Time.get_ticks_msec() * 0.001
		for i in 3:
			var fx := sin(t * 9.0 + i * 2.1) * 0.22
			var fy := -0.55 - i * 0.12
			draw_circle(Vector2(fx, fy), 0.09, Color(1.0, 0.55 + 0.15 * sin(t * 8.0 + i), 0.12, 0.55))
	if _dead or hp >= max_hp:
		return
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	var color := Color(0.35, 0.82, 0.38)
	if ratio <= 0.25:
		color = Color(0.90, 0.25, 0.20)
	elif ratio <= 0.5:
		color = Color(0.95, 0.70, 0.25)
	draw_rect(Rect2(-BAR_WIDTH * 0.5, BAR_TOP, BAR_WIDTH, BAR_HEIGHT), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(Rect2(-BAR_WIDTH * 0.5, BAR_TOP, BAR_WIDTH * ratio, BAR_HEIGHT), color)
