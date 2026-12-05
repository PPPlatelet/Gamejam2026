extends Node2D

## 敌方炸弹船抛出的炸弹：飞向目标，命中时回调落点位置（范围伤害在落点结算）。

var target: Node2D
var speed := 7.0
var on_hit: Callable


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	var to_target: Vector2 = target.position - position
	var step := speed * delta
	if to_target.length() <= step:
		var impact: Vector2 = target.position
		if on_hit.is_valid():
			on_hit.call(impact)
		queue_free()
		return
	position += to_target.normalized() * step
	rotation = to_target.angle()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 0.22, Color(0.12, 0.11, 0.10))
	draw_circle(Vector2(-0.30, 0.0), 0.12, Color(0.40, 0.32, 0.25, 0.5))
	draw_circle(Vector2(-0.52, 0.0), 0.06, Color(0.95, 0.55, 0.15, 0.35))
