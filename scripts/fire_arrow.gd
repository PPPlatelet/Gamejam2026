extends Node2D

## 敌方冲锋船射出的「火矢」：先飞行，命中时再结算伤害。

const TEXTURE := preload("res://art/fx/fire_arrow.png")

var target: Node2D
var damage := 0.0
var speed := 13.0
var on_hit: Callable
var _sprite: Sprite2D


func _ready() -> void:
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.texture = TEXTURE
		_sprite.scale = Vector2(0.0013, 0.0013)
		add_child(_sprite)


func setup(target_node: Node2D, dmg: float, hit_cb: Callable) -> void:
	target = target_node
	damage = dmg
	on_hit = hit_cb
	if target_node != null and is_instance_valid(target_node):
		rotation = (target_node.position - position).angle()


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	var to_target: Vector2 = target.position - position
	if to_target.length() <= speed * delta:
		if on_hit.is_valid():
			on_hit.call(target)
		queue_free()
		return
	position += to_target.normalized() * speed * delta
	rotation = to_target.angle()
