extends Node2D

## 浮在某个格子上方的基地血条（第二关没有水寨贴图，用这个代替）。

var ratio := 1.0
var bar_width := 1.6
var bar_height := 0.16


func _draw() -> void:
	var left := -bar_width * 0.5
	draw_rect(Rect2(left - 0.04, -0.04, bar_width + 0.08, bar_height + 0.08), Color(0.05, 0.05, 0.06, 0.45))
	draw_rect(Rect2(left, 0.0, bar_width, bar_height), Color(0.10, 0.10, 0.11, 0.75))
	var color := Color(0.36, 0.80, 0.42)
	if ratio <= 0.25:
		color = Color(0.90, 0.25, 0.20)
	elif ratio <= 0.5:
		color = Color(0.95, 0.70, 0.25)
	draw_rect(Rect2(left, 0.0, bar_width * clampf(ratio, 0.0, 1.0), bar_height), color)
