class_name HexBoardView
extends Node2D

## 把 HexBoard 画出来：基地 / 出生点底色 + 鼠标悬停高亮 + 敌人路线。
## 背景图由 game.tscn 里的 Backdrop 层铺满，这里不再逐格贴地块；
## 格子只保留判定（悬停、放船、寻路），平时不画网格。
## 拖塔时（show_grid = true）会铺一层淡白并显示网格，
## drag_cell 标记塔下方经过的格子，drag_target_cell 标记松手后的目标格。

const HexBoardClass := preload("res://scripts/hex_board.gd")

const HOVER_TEXTURE := preload("res://assets/ui/cell_marker.png")
const LINE_COLOR := Color(0.32, 0.35, 0.40, 0.55)
const LINE_WIDTH := 0.026
const BASE_FILL := Color(0.30, 0.58, 0.95, 0.25)
const SPAWN_FILL := Color(1.00, 0.45, 0.30, 0.0)   # 出生点不再画红格
const SELECT_FILL := Color(1.00, 0.82, 0.25, 0.30)
const SELECT_LINE := Color(1.00, 0.72, 0.10, 0.95)
const PATH_COLOR := Color(0.15, 0.45, 0.95, 0.30)
## 悬停预测线：更黑更重，一眼能看出“路会被改到哪”
const GHOST_PATH_COLOR := Color(0.10, 0.10, 0.12, 0.90)
## 路线用的水墨虚线贴图（WorkBuddy 生成的一笔）
const DASH_TEXTURE := preload("res://art/fx/dash_stroke.png")
const DASH_LENGTH := 0.70
const DASH_GAP := 0.24
const DASH_THICKNESS := 0.22
const GHOST_PATH_WIDTH := 0.075
const PATH_WIDTH := 0.10
const ARROW_COLOR := Color(0.95, 0.45, 0.30, 0.85)
const GRID_VEIL := Color(1.0, 1.0, 1.0, 0.55)
const DRAG_COLOR := Color(0.40, 0.86, 0.93)
const DRAG_BAD := Color(0.92, 0.32, 0.30)
## 网格打开时，基地可修复格的高亮。
const REPAIR_FILL := Color(0.35, 0.85, 0.55, 0.22)
const REPAIR_EDGE := Color(0.40, 0.95, 0.60, 0.75)

var board: HexBoardClass
var hover_cell := Vector2i(-1, -1)
var hover_valid := false
var selected_cell := Vector2i(-1, -1)
var show_paths := false
var show_numbers := false        # H 键切换：每格显示序号（行 × 列数 + 列 + 1）
var preview_paths: Array = []   # Array[PackedVector2Array]
var ghost_paths: Array = []     # 放下悬停单位之后的预测路线

var show_grid := false:
	set(value):
		show_grid = value
		if value:
			grid_alpha = 1.0
		queue_redraw()
var show_veil := false           # 显示网格时是否再铺一层淡白（放置/拖动才铺）
var grid_alpha := 1.0            # 网格整体透明度（关卡开场淡出用）
var base_glow := 0.0             # 开场时基地格的高亮，0 = 不画
var drag_cell := Vector2i(-1, -1)          # 塔当前压住的格子（第二个图）
var drag_target_cell := Vector2i(-1, -1)   # 松手后的目标格（第三个图）
var drag_target_valid := true
var move_marker_cells: Array = []          # 正在移动的单位目的地（可能同时有好几个）
var base_cells: Array = []                 # 基地占的格子（不画六边形）


func _draw() -> void:
	if board == null:
		return

	var veil_color := Color(GRID_VEIL.r, GRID_VEIL.g, GRID_VEIL.b, GRID_VEIL.a * grid_alpha)
	var line_color := Color(LINE_COLOR.r, LINE_COLOR.g, LINE_COLOR.b, LINE_COLOR.a * grid_alpha)

	if show_grid and show_veil:
		for row in board.rows:
			for column in board.columns:
				var grid_cell := Vector2i(column, row)
				if board.is_removed(grid_cell) or grid_cell == board.base_cell or base_cells.has(grid_cell):
					continue
				draw_colored_polygon(board.cell_polygon(grid_cell), veil_color)

	# 没有网格的时候不画任何格子底色，避免露出六边形。
	if show_grid:
		for row in board.rows:
			for column in board.columns:
				var cell := Vector2i(column, row)
				if board.is_removed(cell) or cell == board.base_cell or base_cells.has(cell):
					continue
				var fill := Color.TRANSPARENT
				if cell == board.base_cell:
					fill = BASE_FILL
				elif board.spawn_cells.has(cell):
					fill = SPAWN_FILL
				if cell == selected_cell:
					fill = SELECT_FILL
				if fill.a > 0.0:
					fill.a *= grid_alpha
					draw_colored_polygon(board.cell_polygon(cell, 0.985), fill)

	if show_grid:
		for row in board.rows:
			for column in board.columns:
				var line_cell := Vector2i(column, row)
				if board.is_removed(line_cell) or line_cell == board.base_cell or base_cells.has(line_cell):
					continue
				var points := board.cell_polygon(line_cell, 0.985)
				var closed := points.duplicate()
				closed.append(points[0])
				draw_polyline(closed, line_color, LINE_WIDTH, true)

	# 网格打开时，基地可修复格（D4/E4/F3）常亮，提示这里能停船维修。
	if show_grid:
		for repair_cell in base_cells:
			if board.is_removed(repair_cell):
				continue
			var repair_points := board.cell_polygon(repair_cell, 0.985)
			var repair_closed := repair_points.duplicate()
			repair_closed.append(repair_points[0])
			draw_colored_polygon(repair_points, Color(REPAIR_FILL.r, REPAIR_FILL.g, REPAIR_FILL.b, REPAIR_FILL.a * grid_alpha))
			draw_polyline(repair_closed, Color(REPAIR_EDGE.r, REPAIR_EDGE.g, REPAIR_EDGE.b, REPAIR_EDGE.a * grid_alpha), 0.04, true)

	# 关卡开场用的基地高亮：基地占的几格亮一圈，随后和网格一起淡出。
	if show_grid and base_glow > 0.0:
		var base_fill := Color(0.34, 0.62, 1.0, 0.22 * base_glow)
		var base_edge := Color(0.62, 0.86, 1.0, 0.62 * base_glow)
		for base_cell in base_cells:
			if board.is_removed(base_cell):
				continue
			var base_points := board.cell_polygon(base_cell, 0.985)
			var base_closed := base_points.duplicate()
			base_closed.append(base_points[0])
			draw_colored_polygon(base_points, base_fill)
			draw_polyline(base_closed, base_edge, 0.045, true)

	# 只在放置单位时出现：用户给的青色六边形描边，放到哪一格就画在哪一格。
	if board.is_inside(hover_cell) and not board.is_removed(hover_cell):
		var hover_center := board.cell_center(hover_cell)
		var tint := Color.WHITE if hover_valid else Color(1.0, 0.4, 0.35)
		var marker_size := Vector2(HexBoardClass.HEX_WIDTH, 2.0)
		draw_texture_rect(HOVER_TEXTURE,
			Rect2(hover_center - marker_size * 0.5, marker_size), false, tint)

	if show_paths:
		_draw_ink_paths()

	if board.is_inside(selected_cell):
		var selected_points := board.cell_polygon(selected_cell, 0.985)
		var selected_closed := selected_points.duplicate()
		selected_closed.append(selected_points[0])
		draw_polyline(selected_closed, SELECT_LINE, LINE_WIDTH * 2.4, true)

	_draw_drag_marks()

	if show_numbers:
		_draw_numbers()


## 拖塔时的两个格子标记：经过的格子是细蓝框，目标格带六个小刻度。
## 用生成的笔触贴图沿路线铺虚线（每段按路径方向旋转）。
func _draw_ink_paths() -> void:
	var tex_size := DASH_TEXTURE.get_size()
	var dash_scale := Vector2(DASH_LENGTH / tex_size.x, DASH_THICKNESS / tex_size.y)
	var step := DASH_LENGTH + DASH_GAP
	for path in preview_paths:
		if path.size() < 2:
			continue
		for i in range(path.size() - 1):
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var delta := b - a
			var seg_len := delta.length()
			if seg_len < 0.01:
				continue
			var direction := delta / seg_len
			var angle := direction.angle()
			var travel := DASH_LENGTH * 0.5
			while travel < seg_len:
				var pos := a + direction * travel
				draw_set_transform(pos, angle, dash_scale)
				draw_texture_rect(DASH_TEXTURE, Rect2(-tex_size * 0.5, tex_size), false, Color(1, 1, 1, 0.92))
				travel += step
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_drag_marks() -> void:
	if board.is_inside(drag_cell) and not board.is_removed(drag_cell) and drag_cell != drag_target_cell:
		var under_points := board.cell_polygon(drag_cell, 0.96)
		var under_closed := under_points.duplicate()
		under_closed.append(under_points[0])
		draw_colored_polygon(under_points, Color(DRAG_COLOR.r, DRAG_COLOR.g, DRAG_COLOR.b, 0.10))
		draw_polyline(under_closed, DRAG_COLOR, 0.055, true)

	# 多个单位同时移动时，每个目的地都画一个蓝框。
	for cell in move_marker_cells:
		if board.is_inside(cell) and not board.is_removed(cell):
			_draw_notched_cell(cell, DRAG_COLOR)

	if board.is_inside(drag_target_cell) and not board.is_removed(drag_target_cell):
		_draw_notched_cell(drag_target_cell, DRAG_COLOR if drag_target_valid else DRAG_BAD)


func _draw_notched_cell(cell: Vector2i, color: Color) -> void:
	var points := board.cell_polygon(cell, 0.96)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_colored_polygon(points, Color(color.r, color.g, color.b, 0.12))
	draw_polyline(closed, color, 0.06, true)

	var center := board.cell_center(cell)
	for i in 6:
		var vertex: Vector2 = points[i]
		var outward := (vertex - center).normalized()
		draw_line(vertex - outward * 0.05, vertex + outward * 0.10, color, 0.05, true)


## 每格画一个编号：列字母 + 行号（A1、B3……），行从上往下 1 开始。
## 文字用 1/scale 的原尺寸绘制，所以不管棋盘缩放多少，屏幕上都是固定字号。
func _draw_numbers() -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	const FONT_SIZE := 16
	var inverse_scale := 1.0 / maxf(scale.x, 0.0001)
	var baseline := (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5
	var fill_color := Color(0.08, 0.10, 0.14, 1.0)
	var outline_color := Color(1.0, 1.0, 1.0, 0.92)

	for row in board.rows:
		for column in board.columns:
			var cell := Vector2i(column, row)
			if board.is_removed(cell):
				continue
			var text := "%s%d" % [_column_label(column), row + 1]
			var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			draw_set_transform(board.cell_center(cell), 0.0, Vector2(inverse_scale, inverse_scale))
			var origin := Vector2(-text_width * 0.5, baseline)
			draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 3, outline_color)
			draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, fill_color)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 列号转字母：0 → A、1 → B……25 → Z、26 → AA。
func _column_label(column: int) -> String:
	var label := ""
	var value := column
	while true:
		label = String.chr(65 + value % 26) + label
		value = int(value / 26.0) - 1
		if value < 0:
			break
	return label


func _draw_spawn_arrow(cell: Vector2i) -> void:
	var center := board.cell_center(cell)
	var direction := Vector2.DOWN if cell.y == 0 else Vector2.LEFT
	var side := Vector2(-direction.y, direction.x)
	draw_colored_polygon(PackedVector2Array([
		center + direction * 0.42,
		center - direction * 0.12 + side * 0.26,
		center - direction * 0.12 - side * 0.26,
	]), ARROW_COLOR)
