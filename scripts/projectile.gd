extends Node2D

## 炮弹：
##   火箭 —— 单体伤害，命中后让敌人持续燃烧。
##   炮船炮弹 —— 落地范围伤害，有概率对主目标一击必杀。

const BOOM_SCENE := preload("res://scenes/entities/boom.tscn")
const FX_BURST := preload("res://assets/fx/burst.png")
const FX_DROPS := preload("res://assets/fx/drops.png")
const FIRE_ARROW_TEXTURE := preload("res://art/fx/fire_arrow.png")

enum Kind { ROCKET, SHELL }

var _kind := Kind.ROCKET
var _target: Node2D
var _damage := 10.0
var _speed := 16.0
var _burn_dps := 0.0
var _burn_time := 0.0
var _aoe_radius := 0.0
var _instakill := 0.0
var _arrow: Sprite2D


func _ready() -> void:
	_ensure_arrow()


func _ensure_arrow() -> void:
	if _arrow != null:
		return
	_arrow = Sprite2D.new()
	_arrow.texture = FIRE_ARROW_TEXTURE
	_arrow.scale = Vector2(0.0013, 0.0013)
	_arrow.visible = false
	add_child(_arrow)


func setup_rocket(target: Node2D, damage: float, burn_dps: float, burn_time: float) -> void:
	_kind = Kind.ROCKET
	_target = target
	_damage = damage
	_burn_dps = burn_dps
	_burn_time = burn_time
	_speed = 16.0
	_ensure_arrow()
	if _arrow != null:
		_arrow.visible = true
	queue_redraw()


func setup_shell(target: Node2D, damage: float, aoe_radius: float, instakill: float) -> void:
	_kind = Kind.SHELL
	_target = target
	_damage = damage
	_aoe_radius = aoe_radius
	_instakill = instakill
	_speed = 9.0
	queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		queue_free()
		return

	var to_target: Vector2 = _target.position - position
	var step := _speed * delta
	if to_target.length() <= step:
		_hit()
		return

	position += to_target.normalized() * step
	rotation = to_target.angle()


func _hit() -> void:
	if _kind == Kind.ROCKET:
		if is_instance_valid(_target):
			_target.take_damage(_damage)
			_target.apply_burn(_burn_dps, _burn_time)
			Fx.play(get_parent(), _target.position, FX_DROPS, 0.95, 0.7, 0.35)
	else:
		var impact: Vector2 = _target.position
		if is_instance_valid(_target) and randf() < _instakill:
			_target.take_damage(_target.hp + _damage)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.position.distance_to(impact) <= _aoe_radius:
				enemy.take_damage(_damage)

		var boom = BOOM_SCENE.instantiate()
		boom.radius = _aoe_radius
		get_parent().add_child(boom)
		boom.position = impact
		Fx.play(get_parent(), impact, FX_BURST, _aoe_radius * 1.5, 0.5, 0.45)
	queue_free()


func _draw() -> void:
	if _kind == Kind.ROCKET:
		# 火箭弹用「火矢」贴图，这里只留一点淡淡的光晕
		draw_circle(Vector2.ZERO, 0.18, Color(1.0, 0.55, 0.20, 0.18))
	else:
		# 和敌方炸弹船同款：墨色炸弹 + 尾迹
		draw_circle(Vector2.ZERO, 0.22, Color(0.12, 0.11, 0.10))
		draw_circle(Vector2(-0.30, 0.0), 0.12, Color(0.40, 0.32, 0.25, 0.5))
		draw_circle(Vector2(-0.52, 0.0), 0.06, Color(0.95, 0.55, 0.15, 0.35))
