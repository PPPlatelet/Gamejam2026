extends Node2D

## 六边形塔防 · 框架
##
## 地图：左下角是基地，上边和右边是敌人的出生点；敌人沿最短路径一格一格走过来。
## 障碍物和塔都会占住格子，敌人会自动绕道（绕道后依旧是最短路径）。
##
## 屏幕适配：棋盘按窗口大小自动决定列数 / 行数，再整体缩放铺满窗口；
## 改窗口大小、换分辨率、全屏都只用同一套逻辑坐标。

const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")
const UNIT_SCENE := preload("res://scenes/entities/unit.tscn")
const UnitClass := preload("res://scripts/unit.gd")
## 步兵外观对应的动画目录
const INFANTRY_IDS := {0: "spear", 1: "musket", 2: "cannon", 3: "labor"}
const INFANTRY_NAMES := {0: "长矛兵", 1: "火枪兵", 2: "火炮兵", 3: "民夫"}
## 步兵关的按钮说明（第一关的船沿用 Unit.STATS 里的原文）
const INFANTRY_DESCS := {
	0: "一格内每 1.2 秒刺击单体 · 周围敌人减速 45%",
	1: "单体射击 · 命中后燃烧 4 秒（每秒 4 点）",
	2: "范围伤害 · 输出低于火枪兵",
	3: "不攻击 · 粮草产出 +30%（最多 +120%）",
}
## 步兵选兵按钮的水墨徽章（与第一关图标同一规格）
const INFANTRY_EMBLEMS := {
	0: preload("res://assets/ui/emblem_spear.png"),
	1: preload("res://assets/ui/emblem_musket.png"),
	2: preload("res://assets/ui/emblem_cannon2.png"),
	3: preload("res://assets/ui/emblem_labor.png"),
}
const OBSTACLE_SCENE := preload("res://scenes/entities/obstacle.tscn")
const BASE_SCENE := preload("res://scenes/entities/base.tscn")
const DOCK_TEXTURES: Array[Texture2D] = [
	preload("res://assets/base/dock_1.png"),
	preload("res://assets/base/dock_2.png"),
	preload("res://assets/base/dock_3.png"),
	preload("res://assets/base/dock_4.png"),
]
const DOCK_WIDTH := 6.4
## 三个进攻方向：每边至少维持 2 艘，格子随机分散。
@export var spawn_groups: Dictionary = {
	"下": ["I9", "F9"],
	"右下": ["P8", "O6"],
	"右": ["P2", "P4"],
	"左": ["B9", "C8"],
}
## 必须保证每个方向至少 min_per 个的方向（左方是额外方向，不强制）
@export var required_groups: Array = ["下", "右下", "右"]
## 额外手动删掉的格子（做第二关那种“只剩三座桥”的地形用）
@export var removed_cells: Array[Vector2i] = []
## 第一关那种左侧阶梯边界；换成方正的关卡地形时关掉
@export var use_left_staircase := true
## 沙盘模式：不出怪、不画水寨、不播剧情、不判胜负，网格常亮（用来定关卡格子）
@export var sandbox_mode := false
## 水面流动特效开关（第二关关掉）
@export var water_fx_enabled := true
## 有独立水寨贴图吗（第二关没有，只剩血条）
@export var show_base_marker := true
## 剧情字幕开关
@export var story_enabled := true
## 判定格：敌人踏上这些格子就开始扣基地血
@export var leak_cells: Array[Vector2i] = []
## 浮空血条所在的格子（Vector2i(-1,-1) 表示不显示）
@export var base_hp_cell := Vector2i(-1, -1)
## 我方单位外观：ship = 船（第一关），infantry = 步兵动画（第二关）
@export var unit_art_style := "ship"
## 我方单位是否受视线遮挡限制（船战 true，步兵关 false）
@export var unit_line_of_sight := true
## 敌人用船图还是陆战立绘（第二关用 land）
@export var enemy_art_style := "ship"
## 倭刀船近战射程下限（0 = 原始 0.7）
@export var sword_melee_reach := 0.0
## 造路迷宫关卡：我方兵数对难度的权重调低，避免"墙摆越多敌人越强"
@export var diff_weight_ships := 6.0
## 敌人是否随机插途经格（造路关卡关掉，保证预览=实际）
@export var random_waypoint := false
## 开局是否默认显示敌人路线
@export var show_paths_by_default := false
## 允许把路彻底堵死（堵死后敌人会砸墙找突破口）
@export var allow_full_block := false
## 指定可以部署的格子（即使它是敌方出生点），也不会有礁石长在上面
@export var free_cells: Array[Vector2i] = []
## 允许在敌方出生点部署（挡住出生点后，敌人会从最近的空格进场）
@export var build_on_spawn := false
## 我方新兵的出生格（Vector2i(-1,-1) 表示从基地/屏幕外进场）
@export var unit_spawn_cell := Vector2i(-1, -1)
## 出生组对应的进场边：{"上": "top", "右": "right" ...}，留空则按格子位置自动判断
@export var spawn_directions: Dictionary = {}
## 情报播报用的方向文字
## 场上敌方单位：平时 5，最后 5 分钟 7；每个方向至少 2。
const POP_TOTAL := 6
const POP_TOTAL_LATE := 6
const POP_MIN_PER_GROUP := 2
const POP_INTERVAL := 2.0  # 已改为导出参数 pop_interval
## 最后 5 分钟粮草停止增长。
const SUPPLY_FREEZE_TIME := 0.0  # 已改为导出参数 supply_freeze_time
const UPKEEP_PER_UNIT := 0.02   # 每艘船每秒消耗的粮草
const MORALE_MAX := 100.0
const MORALE_START := 50.0
const MORALE_PER_UNIT_LOST := -12.0
const MORALE_PER_ENEMY_KILL := 2.0
const REPAIR_HP_PER_SECOND := 6.0
const REPAIR_COST := 2.0   # 修复一次（修满）固定消耗的粮草
const FX_SPLASH := preload("res://assets/fx/splash.png")
const DOCK_WATER_SHADER := preload("res://assets/base/dock_water.gdshader")

## 13 分钟后基地不再掉血：保证能走到 15 分钟的剧情败北（玩家撑过 13 分钟即算通过）。
const PASS_SECONDS := 0.0  # 已改为导出参数 pass_seconds

const MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_OVER_SCENE := preload("res://scenes/game_over.tscn")
const LEVEL_SCENES := ["res://scenes/game.tscn", "res://scenes/game_level2.tscn", "res://scenes/game_level3.tscn"]
const STATS_PANEL_SCENE := preload("res://scenes/stats_panel.tscn")

const HexBoardClass := preload("res://scripts/hex_board.gd")
var _story_lines = preload("res://scripts/story_lines.gd")
const LEVEL_INTRO_SCENE := preload("res://scenes/level_intro.tscn")
const TUTORIAL_SCENE := preload("res://scenes/tutorial.tscn")
const UI_FADE_IN := 1.1
const INK_BUTTON_TEXTURE := preload("res://assets/ui/ink_button.png")
const STORY_OVERLAY_SCENE := preload("res://scenes/story_overlay.tscn")
const ICON_GRAIN := preload("res://assets/ui/icon_grain.png")
const ICON_COMMAND := preload("res://assets/ui/icon_command.png")

@export_group("屏幕适配")
## 打开后按窗口大小自动算格子数；关掉就用下面两个固定值。
@export var auto_fit_screen := false
## 每格的目标半径（逻辑像素），越小格子越多。
@export var target_hex_radius := 64.0
@export var fixed_columns := 18
@export var fixed_rows := 10
## 棋盘四周留白占短边的比例。
@export var margin_ratio := 0.0
## 顶部预留高度（没有顶部 UI 时保持 0，棋盘就能铺满全屏）。
@export var hud_height := 0.0

@export_group("玩法")
## 基地血量：每有一个敌人抵达就扣 1，扣到 0 弹出失败页面。
@export var base_max_hp := 40
## 每个敌人的血量；船的数值见 scripts/unit.gd。
@export var enemy_max_hp := 60.0
@export var obstacle_count := 0
@export var enemy_speed_cells := 1.0
@export var level_seed := 20261122
## 关卡开始前教程卡片的标题与要点（留空则不显示教程）
@export var tutorial_title := ""
@export var tutorial_lines: Array[String] = []
## 一局时长（秒）：撑到这时候且基地还在，就判胜利。
@export var match_seconds := 900.0
## 以下几个只对“改了配置的关卡”生效，默认保持第一关原数值
@export var supply_freeze_time := 600.0
@export var pass_seconds := 780.0
@export var final_phase_time := 720.0
@export var pop_interval := 2.0
@export var pop_interval_slope := 0.9
@export var pop_interval_min := 0.8
@export var pop_target_base := 3
@export var pop_target_per_pressure := 5.0
@export var pop_target_max := 10
@export var elite_base := 0.10
@export var elite_per_pressure := 0.30
@export var elite_cap := 0.50
@export var enemy_hp_growth := 0.85
@export var enemy_atk_growth := 0.25
## 敌人攻击力整体倍率（第一关调高，让漏怪和近战更疼）
@export var enemy_attack_scale := 1.0
@export var min_per_boost_time := 300.0
## 单位造价倍率（第二关可以整体便宜一些）
@export var unit_cost_scale := 1.0
## 我方攻击力整体倍率
@export var player_attack_scale := 1.0
## 长矛兵（第 0 类）额外的近战伤害与射程（格）
@export var spear_bonus_attack := 0.0
@export var spear_bonus_range := 0.0
## 是否启用士气系统（第二关关掉，第三关打开）
@export var morale_enabled := true
## 字幕里 time 触发的时间缩放：按 900 秒剧本写的关卡设 <1 压缩
@export var story_time_scale := 1.0
## 每个单位阵亡扣的士气
@export var morale_start := 50.0
@export var morale_loss_per_unit := 12.0
## 每击杀一个敌人涨的士气
@export var morale_per_kill := 2.0
## 士气自然恢复（点/秒），0 = 不恢复
@export var morale_regen := 0.0
## 每个敌人攻上判定格扣的士气
@export var morale_loss_per_reach := 0.0
## 士气每秒向 morale_center 回落的量（越高越难维持高士气）
@export var morale_drift := 0.0
@export var morale_center := 50.0
## 自然恢复的上限
@export var morale_regen_cap := 70.0
## 通关是否要求士气达到阈值（第三关）
@export var win_needs_morale := false
@export var morale_win_threshold := 50.0
## 敌人移动速度整体倍率
@export var enemy_speed_scale := 1.0
## 剧本出兵数量倍率：调难度用，1.0 就是剧本原样。
@export var wave_scale := 0.9
## 敌人统一从这个格子出生（列, 行，从 0 开始）。棋盘上被删掉/挡住时会自动就近找一个。
@export var spawn_cell := Vector2i(15, 1)
## 基地（船坞）所在格：列, 行，从 0 开始。默认 E4。
@export var base_cell := Vector2i(4, 3)
## 基地占的几格：D4、E4、F3（E4 作为寻路主目标）。
@export var base_cells: Array[Vector2i] = [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 2)]

@export_group("格子")
## 旧地图使用固定 18 列的行优先编号，窗口宽度只影响可见棋盘。
const MAP_NUMBERING_COLUMNS := 18
@export var removed_cell_ranges := [[10, 18], [26, 26], [32, 32], [41, 41]]
## 删完之后再补回来的格子（列, 行，从 0 开始）。
## 当前补的是 I4~R4 上面一行（I3~R3）+ A9 上方一格（A8）+ B8 上方一格（B7）。
@export var restored_cells: Array[Vector2i] = [
	Vector2i(0, 9), Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 9), Vector2i(4, 9),
	Vector2i(5, 9), Vector2i(6, 9), Vector2i(7, 9), Vector2i(8, 9), Vector2i(9, 9),
	Vector2i(10, 9), Vector2i(11, 9), Vector2i(12, 9), Vector2i(13, 9), Vector2i(14, 9),
	Vector2i(15, 9), Vector2i(16, 9), Vector2i(17, 9),
	Vector2i(0, 6), Vector2i(1, 6), Vector2i(0, 5), Vector2i(1, 5),
	Vector2i(8, 1), Vector2i(9, 1), Vector2i(10, 1), Vector2i(11, 1),
	Vector2i(12, 1), Vector2i(14, 1), Vector2i(15, 1), Vector2i(16, 1), Vector2i(17, 1),
	Vector2i(3, 3), Vector2i(5, 2),

]

@export_group("操作")
## 关着是「点塔选中 → 点格子移动」；打开是拖动移动（给以后的新功能留的）。
@export var drag_to_move := false

@export_group("资源")
## 开局给的资源（设成 0 就是从零开始攒）。
@export var start_command := 20.0
@export var start_supplies := 40.0
## 指挥点：每秒 +command_per_second，最多 command_max。
@export var command_max := 50.0
@export var command_per_second := 0.35
## 粮草：每 supplies_seconds 秒 +1，最多 supplies_max。
@export var supplies_max := 200.0
@export var supplies_seconds := 2.5
## 移动每走一格扣指挥点。
@export var move_cost_per_cell := 0.5

@onready var _board_view = $BoardView
@onready var _place_buttons_box: HBoxContainer = $PlaceUI/Buttons
@onready var _resource_box: HBoxContainer = $PlaceUI/Resources

var board: HexBoardClass
var _enemies: Array = []
var _unit_nodes: Dictionary = {}
var _reached := 0
var _kills := 0
var _base_hp := 20
var _is_over := false
## 失败后重打时置 true：本局跳过开头的章节剧情（跨场景重载保留）
static var skip_story_next := false
static var retry_next := false
## true 表示本局是打赢的（失败页/士气崩掉时为 false）
var victory := false
var _command := 0.0
var _supplies := 0.0
var _selected_unit_cell := Vector2i(-1, -1)
var _drag_candidate_tower = null
var _drag_candidate_cell := Vector2i(-1, -1)
var _drag_start_local := Vector2.ZERO
var _dragging := false
var _drag_tower = null
var _drag_from_cell := Vector2i(-1, -1)
var _drag_grab_offset := Vector2.ZERO
var _drag_target_valid := true
var _stats_panel
var _placing := false
var _place_type := -1
var _place_drag_held := false
var _ghost_unit = null
var _place_buttons := {}
var _supplies_value: Label
var _command_value: Label
var _morale_value: Label
var _morale := 50.0:
	set(value):
		_morale = clampf(value, 0.0, MORALE_MAX)
var _center_toast: Label
var _center_toast_timer := 0.0
var _pop_timer := 0.0
var _siege_accum := 0.0
var _gather_timer := 0.0
var _breakthrough_tick := 0.0
var _path_tick := 0.0
## 卡住的敌人：记录上次位置，定期抢救
var _stuck_positions := {}
var _stuck_tick := 0.0
var _water_layer: Node2D
var _ghost_paths: Array = []
var _ghost_delta := 0
var _hp_bar: Node2D
var _last_base_damage := -99.0
var _under_siege := false
var _water_timer := 2.0
var _last_siege_toast := -10.0
## 援军接防提示只在越过 pass_seconds 时弹一次
var _pass_notified := false
var _pop_interval_now := 2.0
var _dock_panel: PanelContainer
var _dock_label: Label
var _dock_repair_button: Button
var _dock_scrap_button: Button
var _dock_unit_cell := Vector2i(-1, -1)
var _repairing_cell := Vector2i(-1, -1)
var _active_place_button = null
var _last_message := ""
var _j_held := false
var _j_used_for_spawn := false
var _rng := RandomNumberGenerator.new()
var _spawn_paths: Array = []
var _story_overlay
var _story_fired := {}
var _wave_fired := {}
var _spawned_total := 0
var _units_lost := 0
var _elapsed := 0.0
var _intro_playing := false
var _base_sprite: Sprite2D
var _base_marker: Node2D
var _base_anchor_y := 0.0
var _dock_index := -1
var _press_unit_cell := Vector2i(-1, -1)
var _press_mouse := Vector2.ZERO
var _press_dragged := false
var _chase_tick := 0.0


func _ready() -> void:
	if scene_file_path.ends_with("game_level3.tscn"):
		_story_lines = preload("res://scripts/story_lines_level3.gd")
	elif scene_file_path.ends_with("game_level2.tscn"):
		_story_lines = preload("res://scripts/story_lines_level2.gd")
	_morale = morale_start
	_base_hp = base_max_hp
	_command = start_command
	_supplies = start_supplies
	_rng.seed = level_seed
	_build_board()
	_remove_cells()
	_restore_cells()
	_resolve_spawn_cells()
	_board_view.board = board
	_board_view.base_cells = base_cells
	_fit_board()
	if not sandbox_mode and show_base_marker:
		_add_base_marker()
	_build_hp_bar()
	_add_obstacles()
	_board_view.show_paths = show_paths_by_default
	_refresh_paths()
	_stats_panel = STATS_PANEL_SCENE.instantiate()
	_stats_panel.morale_objective = win_needs_morale
	add_child(_stats_panel)
	_stats_panel.hide()
	get_viewport().size_changed.connect(_fit_board)
	_build_unit_buttons()
	_build_resource_hud()
	_build_dock_ui()
	_build_center_toast()
	if water_fx_enabled:
		_build_water_fx()
	if sandbox_mode:
		# 沙盘模式：不播开场、不上剧情，直接亮出整张网格
		board.spawn_cells = []
		_board_view.show_grid = true
		_board_view.show_veil = false
		_board_view.base_glow = 0.0
		_board_view.queue_redraw()
		$PlaceUI.visible = true
		_set_ui_alpha(1.0)
		_intro_playing = false
		_toast("沙盘模式：网格全开，用 removed_cells 决定哪些格子可用")
		return

	_story_overlay = STORY_OVERLAY_SCENE.instantiate()
	add_child(_story_overlay)
	_story_overlay = _story_overlay.get_node("Caption")

	# 先播关卡教程卡片，再播开场淡入；两段都结束才开始计时。
	_intro_playing = true
	_start_flow()



## 开局流程：本关视觉小说 → 教程卡片 → 关卡开场淡入 → 正式开始。
func _start_flow() -> void:
	# 失败后重打：跳过开头的章节剧情
	if retry_next or skip_story_next:
		var retrying := retry_next
		retry_next = false
		skip_story_next = false
		Music.play(_level_music_key())
		if not retrying:
			await _play_tutorial()
		_play_level_intro()
		return
	Music.play("story")
	if not await _play_cutscene(_level_chapter()):
		return
	Music.play(_level_music_key())
	await _play_tutorial()
	_play_level_intro()


## 本关对应的章节键（对应 vn/ 下的 JSON）。
func _level_chapter() -> String:
	if scene_file_path.ends_with("game_level3.tscn"):
		return "ch3"
	if scene_file_path.ends_with("game_level2.tscn"):
		return "ch2"
	return "ch1"


## 本关战斗曲（见 scripts/music.gd）。
func _level_music_key() -> String:
	if scene_file_path.ends_with("game_level3.tscn"):
		return "l3"
	if scene_file_path.ends_with("game_level2.tscn"):
		return "l2"
	return "l1"


## 播放一段剧情（图片 + 台词 + 音效，点任意处翻页，Esc 跳过）。
func _play_cutscene(key: String) -> bool:
	await get_tree().process_frame
	$PlaceUI.visible = false
	_set_ui_alpha(0.0)
	return await VN.play_campaign_chapter(key)


## 关卡教程：黑底卡片，点任意处/空格/按钮关闭。
func _play_tutorial() -> void:
	if tutorial_lines.is_empty():
		return
	$PlaceUI.visible = false
	_set_ui_alpha(0.0)
	var layer := CanvasLayer.new()
	layer.layer = 121
	add_child(layer)
	var card = TUTORIAL_SCENE.instantiate()
	layer.add_child(card)
	card.setup(tutorial_title, tutorial_lines)
	await card.finished
	layer.queue_free()


## 在游戏画面之上套一层关卡开场，播放期间不推进游戏。
## 现在的开场没有卷轴：黑幕淡出露出网格和基地，随后网格和基地高亮淡出。
func _play_level_intro() -> void:
	_intro_playing = true
	# 进关先亮网格（不铺淡白），让玩家在开场里认格子。
	_board_view.show_grid = true
	_board_view.show_veil = false
	_board_view.grid_alpha = 1.0
	_board_view.base_glow = 1.0
	_board_view.queue_redraw()
	$PlaceUI.visible = false
	_set_ui_alpha(0.0)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var intro = LEVEL_INTRO_SCENE.instantiate()
	intro.setup(_board_view)
	intro.finished.connect(_on_level_intro_finished.bind(layer), CONNECT_ONE_SHOT)
	layer.add_child(intro)


## 开场画面结束后：收掉网格，UI（放船按钮 + 资源 + 底部墨条）慢慢淡入。
## UI 淡入期间 _intro_playing 仍为 true，所以计时和操作都还没开始。
func _on_level_intro_finished(layer: CanvasLayer) -> void:
	layer.queue_free()
	# 网格和基地高亮已在开场里淡到 0；把透明度还原，之后放船时还能正常显示网格。
	_board_view.show_grid = false
	_board_view.grid_alpha = 1.0
	_board_view.base_glow = 0.0
	_board_view.queue_redraw()

	$PlaceUI.visible = true
	_set_ui_alpha(0.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property($PlaceUI/Buttons, "modulate:a", 1.0, UI_FADE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_property($PlaceUI/Resources, "modulate:a", 1.0, UI_FADE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_property($BottomBar/InkStrip, "modulate:a", 1.0, UI_FADE_IN).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_intro_playing = false
	_refresh_place_buttons()


func _set_ui_alpha(alpha: float) -> void:
	$PlaceUI/Buttons.modulate.a = alpha
	$PlaceUI/Resources.modulate.a = alpha
	$BottomBar/InkStrip.modulate.a = alpha


func _process(delta: float) -> void:
	if _center_toast_timer > 0.0:
		_center_toast_timer -= delta
		if _center_toast_timer <= 0.0 and _center_toast != null:
			_center_toast.modulate.a = 0.0
	if board == null or _is_over or _intro_playing:
		return

	_command = minf(command_max, _command + command_per_second * delta)
	if _elapsed < supply_freeze_time:
		_supplies = minf(supplies_max, _supplies + delta / maxf(supplies_seconds, 0.01) * _labor_supply_multiplier())
	# 在场单位持续消耗粮草
	_supplies = maxf(0.0, _supplies - float(_unit_nodes.size()) * UPKEEP_PER_UNIT * delta)
	_update_resource_labels()
	_apply_morale()
	_apply_morale_regen(delta)
	_apply_morale_drift(delta)
	if not sandbox_mode:
		_update_leak_cells()
		_update_siege(delta)
		_update_breakthrough(delta)
		_update_stuck_enemies(delta)
		_path_tick += delta
		if _path_tick >= 0.4:
			_path_tick = 0.0
			if _board_view.show_paths:
				_update_display_paths()
	_update_hp_bar()
	_elapsed += delta
	if not sandbox_mode and story_enabled:
		_check_story()
	if not sandbox_mode:
		_maintain_population(delta)
	_refresh_move_markers()
	if not sandbox_mode:
		_update_chasing(delta)
	if sandbox_mode and not _board_view.show_grid:
		_board_view.show_grid = true
		_board_view.queue_redraw()
	_repair_at_base(delta)
	_refresh_dock_ui()
	if water_fx_enabled:
		_water_timer -= delta
		if _water_timer <= 0.0:
			_water_timer = _rng.randf_range(2.5, 5.5)
			_spawn_water_flow()
	if not sandbox_mode and _elapsed >= match_seconds and not _is_over:
		if win_needs_morale and _morale < morale_win_threshold:
			_lose_morale()
		else:
			_win()
	_refresh_panel()

	if _placing:
		_update_ghost()
		# 按住左边按钮拖出来的船，松手就放下
		if _place_drag_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_place_drag_held = false
			if not _point_over_unit_buttons():
				_try_place(_mouse_cell())
	else:
		_refresh_place_buttons()


func _unhandled_input(event: InputEvent) -> void:
	if _intro_playing:
		return
	if event is InputEventMouseMotion:
		if _placing:
			_update_ghost()
		elif drag_to_move and (_dragging or _drag_candidate_tower != null):
			if _dragging:
				_update_drag()
			else:
				var mouse_local: Vector2 = _board_view.to_local(get_global_mouse_position())
				if mouse_local.distance_to(_drag_start_local) > 0.12:
					_start_drag()
					_update_drag()
		else:
			_update_hover()
			if _press_unit_cell != Vector2i(-1, -1) and not _press_dragged:
				var mouse_local: Vector2 = _board_view.to_local(get_global_mouse_position())
				if mouse_local.distance_to(_press_mouse) > 0.3:
					_press_dragged = true
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _placing:
				if event.pressed:
					var press_cell := _mouse_cell()
					if _unit_nodes.has(press_cell):
						# 放置模式下点到已有的船：退出放置，改成选中/拖动这艘船。
						_cancel_place_mode()
						_handle_left_click(press_cell)
						_press_unit_cell = _selected_unit_cell
						_press_mouse = _board_view.to_local(get_global_mouse_position())
						_press_dragged = false
						_fade_unit(_press_unit_cell, 0.45)
					else:
						_try_place(press_cell)
			elif drag_to_move:
				if event.pressed:
					_on_left_pressed(_mouse_cell())
				else:
					_on_left_released()
			elif event.pressed:
				_handle_left_click(_mouse_cell())
				_press_unit_cell = _selected_unit_cell
				_press_mouse = _board_view.to_local(get_global_mouse_position())
				_press_dragged = false
				# 按住船的瞬间就进入“拖动中”：虚化且敌人打不到，松手恢复。
				_fade_unit(_press_unit_cell, 0.45)
			else:
				_on_click_released()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _placing:
				_cancel_place_mode()
			elif drag_to_move and _dragging:
				_cancel_drag()
			elif _selected_unit_cell != Vector2i(-1, -1):
				_select_tower(Vector2i(-1, -1))
				_refresh_move_markers()
	elif event is InputEventKey and not event.echo:
		# F2：在第一关 / 第二关之间切换（仅调试版可用）
		if OS.is_debug_build() and event.keycode == KEY_F2 and event.pressed:
			var other_level := "res://scenes/game_level2.tscn"
			if scene_file_path.ends_with("game_level2.tscn"):
				other_level = "res://scenes/game.tscn"
			get_tree().change_scene_to_file(other_level)
			return
		# J 按住不放时按 1~4 出指定的敌人；只按 J 则开关状态窗口（仅调试版可用）
		if OS.is_debug_build() and event.keycode == KEY_J:
			if event.pressed:
				_j_held = true
				_j_used_for_spawn = false
			else:
				_j_held = false
				if not _j_used_for_spawn:
					_stats_panel.toggle()
					if _stats_panel.visible:
						_refresh_panel()
				_j_used_for_spawn = false
			return
		if not event.pressed:
			return
		if _j_held:
			var enemy_kind := -1
			match event.keycode:
				KEY_1, KEY_KP_1:
					enemy_kind = 0
				KEY_2, KEY_KP_2:
					enemy_kind = 1
				KEY_3, KEY_KP_3:
					enemy_kind = 2
			if enemy_kind >= 0:
				_j_used_for_spawn = true
				_spawn_enemy(enemy_kind)
				return
		match event.keycode:
			KEY_P:
				_board_view.show_paths = not _board_view.show_paths
				_board_view.queue_redraw()
				_toast("路线显示：" + ("开" if _board_view.show_paths else "关"))
			KEY_H:
				_board_view.show_numbers = not _board_view.show_numbers
				_board_view.queue_redraw()
				_toast("格子编号：" + ("开" if _board_view.show_numbers else "关"))
			KEY_V:
				_open_vn()
			KEY_L:
				if OS.is_debug_build():
					_spawn_enemy()
			KEY_R:
				get_tree().reload_current_scene()
			KEY_F11:
				_toggle_fullscreen()
			KEY_ESCAPE:
				if _placing:
					_cancel_place_mode()
				elif _stats_panel.visible:
					_stats_panel.hide()
				else:
					get_tree().change_scene_to_file(MENU_SCENE)


# ---------------------------------------------------------------- 地图

## 屏幕最右边偶尔会闪一条缝，直接压一条黑色窄边盖掉（见 game.tscn 的 ScreenEdge）。
func _build_board() -> void:
	var columns := fixed_columns
	var rows := fixed_rows
	if auto_fit_screen:
		var area := _play_area().size
		var cell_width := HexBoardClass.HEX_WIDTH * target_hex_radius
		var cell_height := HexBoardClass.ROW_STEP * target_hex_radius
		columns = maxi(6, floori(area.x / cell_width))
		rows = maxi(5, floori((area.y - 2.0 * target_hex_radius) / cell_height) + 1)

	board = HexBoardClass.new(columns, rows)
	board.base_cell = base_cell
	board.spawn_cells = []


## 出兵格子：每波可以在 spawn_waves.gd 里用 "cell": [x, y] 单独指定；
## 没写就用 spawn_cell。这里把所有用到的格子收集成出生点集合（寻路校验 / 路线显示用）。
func _resolve_spawn_cells() -> void:
	var cells: Array[Vector2i] = []
	for group in spawn_groups:
		for label in spawn_groups[group]:
			var cell := _cell_from_label(str(label))
			if cell != Vector2i(-1, -1) and not cells.has(cell):
				cells.append(cell)
	if cells.is_empty():
		cells.append(_nearest_spawnable(spawn_cell))
	board.spawn_cells = cells


## 读一波的出生格；没写或不可用就就近换一个。
func _spawn_cell_from_data(wave: Dictionary) -> Vector2i:
	var data = wave.get("cell", null)
	var cell := spawn_cell
	if data is String:
		# "P2" 这种写法：列 A~R，行 1~10，和按 H 显示的格子编号一致
		var parsed := _cell_from_label(data)
		if parsed.x >= 0:
			cell = parsed
	elif data is Array and data.size() >= 2:
		cell = Vector2i(int(data[0]), int(data[1]))
	if _is_spawnable(cell):
		return cell
	return _nearest_spawnable(cell)


## 把 "N4" 这样的格子编号转成坐标：列用 A~R，行从 1 开始（和 H 键显示的编号一致）。
func _cell_from_label(text: String) -> Vector2i:
	var cleaned := text.strip_edges().to_upper()
	var column_text := ""
	var row_text := ""
	for i in cleaned.length():
		var ch := cleaned[i]
		if ch >= "A" and ch <= "Z":
			column_text += ch
		elif ch >= "0" and ch <= "9":
			row_text += ch
	if column_text.is_empty() or row_text.is_empty():
		return Vector2i(-1, -1)
	var column := 0
	for i in column_text.length():
		column = column * 26 + (column_text.unicode_at(i) - 64)
	return Vector2i(column - 1, int(row_text) - 1)


func _nearest_spawnable(from: Vector2i) -> Vector2i:
	if _is_spawnable(from):
		return from
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for cell in board.all_cells():
		var distance: int = board.hex_distance(from, cell)
		if distance < best_distance and _is_spawnable(cell):
			best_distance = distance
			best = cell
	return best


## 离某个格子最近的基地判定格。
func _nearest_base_cell(from: Vector2i) -> Vector2i:
	var best := board.base_cell
	var best_distance := 1.0e9
	for cell in base_cells:
		if not board.is_inside(cell) or board.is_removed(cell):
			continue
		var distance := float(board.hex_distance(from, cell))
		if distance < best_distance:
			best_distance = distance
			best = cell
	return best


## 基地占的格子（D4 / E4 / F3）。
func _is_base_cell(cell: Vector2i) -> bool:
	return base_cells.has(cell)



func _is_spawnable(cell: Vector2i) -> bool:
	if not board.is_inside(cell):
		return false
	if cell == board.base_cell or _is_base_cell(cell):
		return false
	if board.is_removed(cell) or board.is_blocked(cell) or _unit_nodes.has(cell):
		return false
	if allow_full_block:
		return true
	return not _objective_path(cell).is_empty()


func _play_area() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(0.0, hud_height, viewport_size.x, viewport_size.y - hud_height)


func _fit_board() -> void:
	if board == null or _board_view == null:
		return
	var area := _play_area()
	var board_size := board.bounds().size
	var usable := area.size * (1.0 - margin_ratio * 2.0)
	var scale_factor := minf(usable.x / board_size.x, usable.y / board_size.y)
	_board_view.scale = Vector2(scale_factor, scale_factor)
	_board_view.position = area.get_center()
	_board_view.queue_redraw()


# ---------------------------------------------------------------- 场景内容

func _add_base_marker() -> void:
	var marker: Node2D = BASE_SCENE.instantiate()
	marker.position = board.cell_center(Vector2i(4, 2))
	_board_view.add_child(marker)
	_base_marker = marker
	_base_anchor_y = marker.position.y
	_base_sprite = marker.get_node_or_null("Sprite") as Sprite2D
	if _base_sprite != null:
		var dock_material := ShaderMaterial.new()
		dock_material.shader = DOCK_WATER_SHADER
		_base_sprite.material = dock_material
	_dock_index = -1
	_apply_dock(_dock_index_for_hp(_base_hp), false)


## 船坞按血量分四档：完整 / 轻度破损 / 中度破损 / 废墟。
func _dock_index_for_hp(hp: int) -> int:
	var ratio := clampf(float(hp) / float(base_max_hp), 0.0, 1.0)
	if ratio > 0.75:
		return 0
	if ratio > 0.5:
		return 1
	if ratio > 0.2:
		return 2
	return 3


func _apply_dock(index: int, animate := true) -> void:
	if _base_sprite == null or index == _dock_index:
		return
	_dock_index = index
	var texture: Texture2D = DOCK_TEXTURES[clampi(index, 0, DOCK_TEXTURES.size() - 1)]
	_base_sprite.texture = texture
	var factor := DOCK_WIDTH / maxf(1.0, float(texture.get_width()))
	_base_sprite.scale = Vector2(factor, factor)
	if animate:
		_base_sprite.position = Vector2.ZERO
		var tween := create_tween()
		tween.tween_property(_base_sprite, "scale", Vector2.ONE * factor * 1.08, 0.08)
		tween.tween_property(_base_sprite, "scale", Vector2.ONE * factor, 0.22)
		Fx.play(_board_view, board.cell_center(board.base_cell), FX_SPLASH, 2.4, 0.4, 0.5)
		_shake_base()


func _shake_base() -> void:
	if _base_sprite == null:
		return
	var home: Vector2 = _base_sprite.position
	var tween := create_tween()
	tween.tween_property(_base_sprite, "position", home + Vector2(0.06, 0.0), 0.05)
	tween.tween_property(_base_sprite, "position", home - Vector2(0.05, 0.02), 0.05)
	tween.tween_property(_base_sprite, "position", home, 0.06)


func _add_obstacles() -> void:
	var candidates := board.all_cells()
	_shuffle(candidates)
	var placed := 0
	for cell in candidates:
		if placed >= obstacle_count:
			break
		if cell == board.base_cell or _is_base_cell(cell) or cell == unit_spawn_cell or board.spawn_cells.has(cell) or free_cells.has(cell):
			continue
		# 障碍物可以出现在任意位置（不再只贴边），但不能堵死敌人的路
		if board.is_blocked(cell) or not _can_block(cell):
			continue
		board.block(cell, "obstacle")
		var obstacle: Node2D = OBSTACLE_SCENE.instantiate()
		obstacle.position = board.cell_center(cell)
		_board_view.add_child(obstacle)
		placed += 1


func _shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var temp = items[i]
		items[i] = items[j]
		items[j] = temp


# ---------------------------------------------------------------- 放置 / 拆除

## 直接删掉一部分格子：这些格子不参与寻路、放船、悬停和编号。
func _remove_cells() -> void:
	for pair in removed_cell_ranges:
		for number in range(int(pair[0]), int(pair[1]) + 1):
			var index: int = number - 1
			var cell := Vector2i(index % MAP_NUMBERING_COLUMNS, index / MAP_NUMBERING_COLUMNS)
			if index >= 0 and board.is_inside(cell):
				board.remove_cell(cell)

	# 左侧阶梯边界：每行从第几列开始（照手绘图的格子）。
	# 行 0 从 J1（第 9 列）开始，行 1 从 H2（第 7 列），依此类推。
	if use_left_staircase:
		var row_left := {0: 9, 1: 7, 2: 6, 3: 3, 4: 3}
		for cell in board.all_cells():
			var min_col: int = row_left.get(cell.y, 0)
			if cell.x < min_col:
				board.remove_cell(cell)




## 删除之后再把一部分格子补回来。
func _restore_cells() -> void:
	for cell in restored_cells:
		board.restore_cell(cell)

	# 关卡自定义的“删格”（例如第二关只留三座桥）
	for cell in removed_cells:
		board.remove_cell(cell)


func _try_build(cell: Vector2i, type := 0, from_base := false) -> bool:
	if board == null or not board.is_inside(cell):
		return false
	if board.is_removed(cell):
		_toast("这一格不存在")
		return false
	if cell == board.base_cell or _is_base_cell(cell) or (board.spawn_cells.has(cell) and not free_cells.has(cell) and not build_on_spawn):
		_toast("基地和出生点不能放")
		return false
	if board.is_blocked(cell):
		_toast("这个格子已经有东西了")
		return false
	if _enemy_near(cell):
		_toast("敌人正从这里经过")
		return false
	if not _can_block(cell):
		_toast("这里放会把敌人的路彻底堵死")
		return false
	var stats: Dictionary = UnitClass.STATS[type]
	var command_cost: float = float(stats.get("command_cost", 0.0))
	if _command < command_cost:
		_center_toast_show("指挥点不足：%s 需要 %d" % [stats.name, int(command_cost)])
		return false
	if _supplies < _unit_cost(stats):
		_center_toast_show("粮草不足：%s 需要 %d" % [stats.name, int(round(_unit_cost(stats)))])
		return false

	var route := PackedVector2Array()
	var spawn_from := _deployment_origin()
	if from_base:
		var cells := _deployment_route(cell)
		if cells.is_empty():
			_toast("从基地到这里没有可走的路")
			return false
		for path_cell in cells.slice(1):
			route.append(board.cell_center(path_cell))
	_command -= command_cost
	_supplies -= _unit_cost(stats)
	board.block(cell, "unit")
	var unit = UNIT_SCENE.instantiate()
	unit.art_style = unit_art_style
	if unit_art_style == "infantry":
		unit.anim_id = str(INFANTRY_IDS.get(type, "spear"))
	unit.line_of_sight = unit_line_of_sight
	if type == 0:
		unit.bonus_attack = spear_bonus_attack
		unit.bonus_range = spear_bonus_range * HexBoardClass.HEX_WIDTH
	unit.setup(type)
	unit.died.connect(_on_unit_died)
	unit.move_finished.connect(_on_unit_move_finished.bind(unit))
	_unit_nodes[cell] = unit
	_board_view.add_child(unit)

	if from_base:
		# 新兵从出生格出发，逐格走到目标格；途中不开火、不转向。
		unit.position = board.cell_center(spawn_from)
		unit.move_through(route)
		_refresh_move_markers()
	else:
		unit.position = board.cell_center(cell)

	_repath_enemies()
	_refresh_paths()
	_update_stats()
	_update_resources()
	return true


## 船到目的地了：释放它出发时占的格子。
func _on_unit_move_finished(unit) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var origin: Vector2i = unit.travel_origin
	if origin == Vector2i(-1, -1):
		return
	unit.travel_origin = Vector2i(-1, -1)
	board.unblock(origin)
	_refresh_paths()
	_repath_enemies()


## 单位被打掉：清掉占格、重新寻路。
func _on_unit_died(unit) -> void:
	var cell := Vector2i(-1, -1)
	for key in _unit_nodes:
		if _unit_nodes[key] == unit:
			cell = key
			break
	if cell == Vector2i(-1, -1):
		return
	_unit_nodes.erase(cell)
	board.unblock(cell)
	if unit != null and is_instance_valid(unit) and unit.travel_origin != Vector2i(-1, -1):
		board.unblock(unit.travel_origin)
		unit.travel_origin = Vector2i(-1, -1)
	if _selected_unit_cell == cell:
		_select_tower(Vector2i(-1, -1))
	_repath_enemies()
	_refresh_paths()
	_update_stats()
	_update_resources()
	_units_lost += 1
	var loss: float = MORALE_PER_UNIT_LOST
	if unit != null and is_instance_valid(unit):
		loss = -float(unit.stats.get("morale_loss", -MORALE_PER_UNIT_LOST))
	# 战意波动也随难度放大：船越多，沉一艘掉得越狠
	loss *= 1.0 + 0.35 * _difficulty_pressure()
	if morale_enabled:
		_morale += loss / maxf(MORALE_PER_UNIT_LOST, 0.001) * morale_loss_per_unit
	_update_resource_labels()
	var unit_name: String = unit.stats.name if unit != null and is_instance_valid(unit) else "单位"
	_toast("%s 被摧毁了" % unit_name)


# ---------------------------------------------------------------- 点选移动

## 左键：点单位选中（正在移动的也能点），再点空格移动；点空格放塔。
func _on_click_released() -> void:
	# 按住我方单位拖了一下再松手：取消选择，不留选中状态。
	if _press_unit_cell != Vector2i(-1, -1):
		_fade_unit(_press_unit_cell, 1.0)
	if _press_unit_cell != Vector2i(-1, -1) and _press_dragged:
		# 拖动后松手一律取消选中
		_select_tower(Vector2i(-1, -1))
	_press_unit_cell = Vector2i(-1, -1)
	_press_dragged = false


func _handle_left_click(cell: Vector2i) -> void:
	# 正在移动的单位不在格心，用距离判断有没有点中它。
	var clicked_unit = _unit_at_mouse()
	if clicked_unit != null:
		var unit_cell := _cell_of_unit(clicked_unit)
		if _selected_unit_cell == unit_cell:
			_select_tower(Vector2i(-1, -1))
		else:
			_select_tower(unit_cell)
		return

	if _selected_unit_cell != Vector2i(-1, -1):
		if cell == _selected_unit_cell:
			_select_tower(Vector2i(-1, -1))
		elif _unit_nodes.has(cell):
			_select_tower(cell)
		else:
			if _try_move_unit(_selected_unit_cell, cell):
				_select_tower(Vector2i(-1, -1))
		return

	if _unit_nodes.has(cell):
		_select_tower(cell)
		return
	if sandbox_mode and board.is_inside(cell) and not board.is_removed(cell):
		# 沙盘模式：点空格直接报出格子编号，方便记下来配 removed_cells
		var label := "%s%d" % [char(65 + cell.x), cell.y + 1]
		_center_toast_show("格子 %s  →  Vector2i(%d, %d)" % [label, cell.x, cell.y], 2.5)


## 鼠标附近的我方单位（含正在移动的）。
func _unit_at_mouse():
	# 先看有没有正在航行、不在格心的船（按船体距离判定），再按格子判定
	var mouse_local: Vector2 = _board_view.to_local(get_global_mouse_position())
	for unit in _unit_nodes.values():
		if not is_instance_valid(unit) or not unit.is_moving():
			continue
		if unit.position.distance_to(mouse_local) <= 0.55:
			return unit
	var cell := board.world_to_cell(mouse_local)
	if _unit_nodes.has(cell):
		return _unit_nodes[cell]
	return null


func _fade_unit(cell: Vector2i, alpha: float) -> void:
	var unit = _unit_nodes.get(cell)
	if unit != null and is_instance_valid(unit):
		unit.modulate = Color(1, 1, 1, alpha)
		# 单纯点选不标记“被拖动”，否则敌人会短暂丢失目标
		if alpha >= 1.0:
			unit.being_dragged = false


func _cell_of_unit(unit) -> Vector2i:
	for key in _unit_nodes:
		if _unit_nodes[key] == unit:
			return key
	return Vector2i(-1, -1)


func _select_tower(cell: Vector2i) -> void:
	if _selected_unit_cell != cell and _selected_unit_cell != Vector2i(-1, -1):
		_fade_unit(_selected_unit_cell, 1.0)
	_selected_unit_cell = cell
	_board_view.selected_cell = cell
	if cell == Vector2i(-1, -1):
		if not _placing:
			_board_view.show_grid = false
			_board_view.show_veil = false
	else:
		# 选中准备移动时也把网格亮出来，方便看距离。
		_board_view.show_grid = true
		_board_view.show_veil = false
	_board_view.queue_redraw()


# ---------------------------------------------------------------- 放船按钮

const TYPE_SENTRY := 0
const TYPE_ROCKET := 1
const TYPE_CANNON := 2
const TYPE_LABOR := 3
## 三种船的徽章按钮图。
const EMBLEM_TEXTURES := {
	TYPE_SENTRY: preload("res://assets/ui/emblem_sentry.png"),
	TYPE_ROCKET: preload("res://assets/ui/emblem_rocket.png"),
	TYPE_CANNON: preload("res://assets/ui/emblem_cannon.png"),
}


## 左边三个按钮，按住其中一个拖动就是放对应的船。
func _build_unit_buttons() -> void:
	var types: Array = [TYPE_SENTRY, TYPE_ROCKET, TYPE_CANNON]
	if unit_art_style == "infantry":
		types.append(TYPE_LABOR)
	for type in types:
		var stats: Dictionary = UnitClass.STATS[type]
		var button := TextureButton.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(72, 72)
		var icon: Texture2D = EMBLEM_TEXTURES.get(type, null)
		if unit_art_style == "infantry":
			icon = INFANTRY_EMBLEMS.get(type, icon)
		button.texture_normal = icon
		button.texture_hover = icon
		button.texture_pressed = icon
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		var shown_name: String = str(INFANTRY_NAMES.get(type, stats.name)) if unit_art_style == "infantry" else str(stats.name)
		var shown_desc: String = str(stats.desc)
		if unit_art_style == "infantry":
			shown_desc = str(INFANTRY_DESCS.get(type, shown_desc))
		button.tooltip_text = "%s（%d粮草）\n%s\n血量 %d" % [
			shown_name, int(round(_unit_cost(stats))), shown_desc, int(stats.hp)
		]
		button.button_down.connect(_on_unit_button_down.bind(type))
		button.pressed.connect(_on_unit_button_pressed.bind(type))
		_place_buttons_box.add_child(button)
		_place_buttons[type] = button
	_refresh_place_buttons()


## 船停在基地格时弹出的「修复 / 拆除」面板。
func _build_dock_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	_dock_panel = PanelContainer.new()
	_dock_panel.anchor_left = 0.5
	_dock_panel.anchor_right = 0.5
	_dock_panel.anchor_top = 1.0
	_dock_panel.anchor_bottom = 1.0
	_dock_panel.offset_left = -220.0
	_dock_panel.offset_right = 220.0
	_dock_panel.offset_top = -178.0
	_dock_panel.offset_bottom = -110.0
	layer.add_child(_dock_panel)

	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_dock_panel.add_child(box)

	_dock_label = Label.new()
	_dock_label.add_theme_font_override("font", SongFont.make(400.0))
	_dock_label.add_theme_font_size_override("font_size", 20)
	_dock_label.add_theme_color_override("font_color", Color(0.12, 0.12, 0.13))
	_dock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(_dock_label)

	_dock_repair_button = _make_dock_button("修复")
	_dock_repair_button.pressed.connect(_on_dock_repair)
	box.add_child(_dock_repair_button)

	_dock_scrap_button = _make_dock_button("拆除")
	_dock_scrap_button.pressed.connect(_on_dock_scrap)
	box.add_child(_dock_scrap_button)

	_dock_panel.visible = false


func _make_dock_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(116, 46)
	button.add_theme_font_override("font", SongFont.make(400.0))
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(0.85, 0.86, 0.88))
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	button.add_theme_stylebox_override("normal", _ink_button_style(Color(1, 1, 1, 1)))
	button.add_theme_stylebox_override("hover", _ink_button_style(Color(1.2, 1.2, 1.2, 1)))
	button.add_theme_stylebox_override("pressed", _ink_button_style(Color(0.8, 0.8, 0.8, 1)))
	button.add_theme_stylebox_override("disabled", _ink_button_style(Color(0.6, 0.6, 0.6, 0.4)))
	return button


## 每帧看有没有船停在基地格，有就显示面板、刷新血量与回收数量。
func _refresh_dock_ui() -> void:
	if _dock_panel == null:
		return
	var cell := Vector2i(-1, -1)
	for key in _unit_nodes:
		if not base_cells.has(key):
			continue
		var unit = _unit_nodes[key]
		if is_instance_valid(unit) and not unit.is_moving():
			cell = key
			break
	if cell == Vector2i(-1, -1):
		_dock_unit_cell = Vector2i(-1, -1)
		_repairing_cell = Vector2i(-1, -1)
		_dock_panel.visible = false
		return
	_dock_unit_cell = cell
	var unit = _unit_nodes[cell]
	if unit == null or not is_instance_valid(unit):
		_dock_panel.visible = false
		return
	var stats: Dictionary = UnitClass.STATS[unit.unit_type]
	_dock_label.text = "%s  %d / %d" % [stats.name, int(unit.hp), int(unit.max_hp)]
	_dock_panel.visible = true
	var repairing: bool = _repairing_cell == cell and unit.hp < unit.max_hp
	_dock_repair_button.text = "修复中…" if repairing else "修复 %d粮草" % int(REPAIR_COST)
	_dock_repair_button.disabled = repairing or unit.hp >= unit.max_hp or _supplies < REPAIR_COST
	_dock_scrap_button.text = "拆除 +%d" % _scrap_refund(unit)


func _scrap_refund(unit) -> int:
	var stats: Dictionary = UnitClass.STATS[unit.unit_type]
	return maxi(1, int(round(_unit_cost(stats) * 0.6)))


func _on_dock_repair() -> void:
	if _dock_unit_cell == Vector2i(-1, -1) or not _unit_nodes.has(_dock_unit_cell):
		return
	var unit = _unit_nodes[_dock_unit_cell]
	if not is_instance_valid(unit) or unit.is_moving() or unit.hp >= unit.max_hp or _repairing_cell == _dock_unit_cell:
		return
	if _supplies < REPAIR_COST:
		_center_toast_show("粮草不足：修复需要 %d" % int(REPAIR_COST))
		return
	_supplies -= REPAIR_COST
	_update_resource_labels()
	_repairing_cell = _dock_unit_cell
	_center_toast_show("开始修复，修满为止", 1.2)


func _on_dock_scrap() -> void:
	var cell := _dock_unit_cell
	if cell == Vector2i(-1, -1) or not _unit_nodes.has(cell):
		return
	var unit = _unit_nodes[cell]
	var refund := _scrap_refund(unit)
	_unit_nodes.erase(cell)
	board.unblock(cell)
	if unit.travel_origin != Vector2i(-1, -1):
		board.unblock(unit.travel_origin)
		unit.travel_origin = Vector2i(-1, -1)
	if _selected_unit_cell == cell:
		_select_tower(Vector2i(-1, -1))
	unit.queue_free()
	_supplies = minf(supplies_max, _supplies + refund)
	_repairing_cell = Vector2i(-1, -1)
	_dock_unit_cell = Vector2i(-1, -1)
	_repath_enemies()
	_refresh_paths()
	_update_resources()
	_toast("拆船回收 %d 粮草" % refund)


## 底部中间的粮草 / 指挥点数值。
func _build_resource_hud() -> void:
	_supplies_value = _add_resource_item(ICON_GRAIN)
	_command_value = _add_resource_item(ICON_COMMAND)
	_morale_value = _add_text_item("士气：")
	_update_resource_labels()


func _add_resource_item(icon: Texture2D) -> Label:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 8)
	var rect := TextureRect.new()
	rect.texture = icon
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(38, 38)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.add_theme_font_override("font", SongFont.make(600.0))
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", Color(0.10, 0.10, 0.11))
	label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(rect)
	group.add_child(label)
	_resource_box.add_child(group)
	return label


func _update_resource_labels() -> void:
	if _supplies_value != null:
		_supplies_value.text = "%d" % floori(_supplies)
	if _command_value != null:
		_command_value.text = "%d" % floori(_command)
	if _morale_value != null:
		if win_needs_morale:
			_morale_value.text = "%d（目标 %d）" % [int(_morale), int(morale_win_threshold)]
		elif morale_enabled:
			_morale_value.text = "低" if _morale < 40.0 else ("中" if _morale < 70.0 else "高")
		else:
			_morale_value.text = "—"


## 水面流动：不定时在随机格子上冒出一段水流，慢慢漂走再淡出。
func _build_water_fx() -> void:
	_water_layer = Node2D.new()
	_water_layer.z_index = -1
	_board_view.add_child(_water_layer)


func _spawn_water_flow() -> void:
	if _water_layer == null or board == null:
		return
	var cell := Vector2i(-1, -1)
	for _i in 12:
		var candidate := Vector2i(_rng.randi_range(0, board.columns - 1), _rng.randi_range(0, board.rows - 1))
		if board.is_inside(candidate) and not board.is_removed(candidate):
			cell = candidate
			break
	if cell == Vector2i(-1, -1):
		return
	var tex: Texture2D = WATER_TEXTURES[_rng.randi_range(0, WATER_TEXTURES.size() - 1)]
	if tex == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.position = board.cell_center(cell)
	var factor := 2.8 / maxf(1.0, float(tex.get_width()))
	sprite.scale = Vector2(factor, factor)
	sprite.rotation = _rng.randf_range(-0.25, 0.25)
	sprite.modulate.a = 0.0
	_water_layer.add_child(sprite)
	var drift := Vector2.RIGHT.rotated(_rng.randf_range(-0.5, 0.5)) * _rng.randf_range(1.2, 2.2)
	var target_pos := sprite.position + drift
	var tween := create_tween()
	tween.tween_property(sprite, "modulate:a", _rng.randf_range(0.6, 0.85), 0.8)
	tween.tween_property(sprite, "position", target_pos, 2.6)
	tween.parallel().tween_property(sprite, "modulate:a", 0.0, 2.0)
	tween.tween_callback(sprite.queue_free)


## 屏幕正中的短提示（宋体），默认 1.5 秒。
func _build_center_toast() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	_center_toast = Label.new()
	_center_toast.add_theme_font_override("font", SongFont.make(400.0))
	_center_toast.add_theme_font_size_override("font_size", 30)
	_center_toast.add_theme_color_override("font_color", Color(0.93, 0.91, 0.85))
	_center_toast.add_theme_color_override("font_outline_color", Color(0.07, 0.07, 0.08, 0.9))
	_center_toast.add_theme_constant_override("outline_size", 7)
	_center_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_toast.anchor_left = 0.0
	_center_toast.anchor_right = 1.0
	_center_toast.anchor_top = 0.5
	_center_toast.anchor_bottom = 0.5
	_center_toast.offset_top = -50.0
	_center_toast.offset_bottom = 10.0
	_center_toast.modulate.a = 0.0
	_center_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_center_toast)


func _center_toast_show(text: String, seconds := 1.5) -> void:
	_toast(text)
	if _center_toast == null:
		return
	_center_toast.text = text
	_center_toast.modulate.a = 1.0
	_center_toast_timer = seconds



## 动态难度：我方船越多，敌人越多、越硬、越痛；最后 2 分钟我方攻击降到最低、敌方拉满。

## 动态难度点数：船数 + 粮草 + 指挥点 + 战意，折算成 0~1.5 的压力系数
const DIFF_WEIGHT_SHIPS := 6.0
const DIFF_WEIGHT_SUPPLIES := 0.20
const DIFF_WEIGHT_COMMAND := 0.10
const DIFF_WEIGHT_MORALE := 0.20
const DIFF_REFERENCE := 80.0
const FINAL_PHASE_TIME := 0.0  # 已改为导出参数 final_phase_time
const FINAL_ENEMY_ATK := 1.3
const FINAL_PLAYER_ATK := 1.0
const WATER_TEXTURES := [
	preload("res://art/fx/water_stroke.png"),
	preload("res://art/fx/water_splash.png"),
	preload("res://art/fx/water_ring.png"),
]
const GATHER_SIZE := 5              # 敌人要集结到几艘相邻
const PLAYER_CLUSTER_THRESHOLD := 3 # 我方相邻的船超过这个数，敌人就开始集结
const GATHER_TIMEOUT := 20.0        # 集结超时，避免敌人太少时永远不打
const BASE_DAMAGE_PER_SECOND := 0.05
const BASE_SIEGE_CAP := 0.3


## 我方船越多，敌人血量倍率越高。
func _dynamic_hp_mult() -> float:
	return 1.0 + enemy_hp_growth * _difficulty_pressure()


## 我方船越多，敌人攻击越高；最后 2 分钟再拉满。
func _dynamic_atk_mult() -> float:
	var mult := 1.0 + enemy_atk_growth * _difficulty_pressure()
	if _elapsed >= final_phase_time:
		mult *= FINAL_ENEMY_ATK
	return mult


## 动态难度点数：我方船越多、粮草越多、指挥点越多、战意越高，敌人就越强。
func _difficulty_points() -> float:
	var labor_count := 0
	for unit in _unit_nodes.values():
		if is_instance_valid(unit) and unit.unit_type == UnitClass.Type.LABOR:
			labor_count += 1
	var ship_count := _unit_nodes.size() - labor_count
	return float(ship_count) * diff_weight_ships + float(labor_count) * diff_weight_ships * 0.5 \
		+ _supplies * DIFF_WEIGHT_SUPPLIES \
		+ _command * DIFF_WEIGHT_COMMAND \
		+ _morale * DIFF_WEIGHT_MORALE


## 民夫加成：每个民夫 +30% 粮草产出，最多 +120%（4 个封顶）。
func _labor_supply_multiplier() -> float:
	var count := 0
	for unit in _unit_nodes.values():
		if is_instance_valid(unit) and unit.unit_type == UnitClass.Type.LABOR:
			count += 1
	return 1.0 + 0.30 * float(mini(count, 4))


## 0 ~ 1.5 的压力系数。
func _difficulty_pressure() -> float:
	return clampf(_difficulty_points() / DIFF_REFERENCE, 0.0, 1.5)


## 抵达基地的敌人持续攻城：每个敌人每秒造成 BASE_DAMAGE_PER_SECOND 点基地伤害。
## 到 pass_seconds（第一关 13:00）援军接防，攻城不再掉血。
func _update_siege(delta: float) -> void:
	if _is_over or win_needs_morale:
		return
	if _elapsed >= pass_seconds:
		if not _pass_notified:
			_pass_notified = true
			_center_toast_show("援军接防：城门不再受攻城伤害", 3.0)
		return
	var attackers := 0
	for enemy in _enemies:
		if is_instance_valid(enemy) and enemy.sieging:
			attackers += 1
	_under_siege = attackers > 0
	if attackers <= 0:
		return
	var rate := minf(BASE_DAMAGE_PER_SECOND * float(attackers), BASE_SIEGE_CAP)
	_siege_accum += rate * delta
	while _siege_accum >= 1.0 and _base_hp > 0:
		_siege_accum -= 1.0
		_base_hp -= 1
		_last_base_damage = _elapsed
		_apply_dock(_dock_index_for_hp(_base_hp), true)
		if _base_hp <= 0:
			_game_over()
			return
## 敌人卡住（原地不动且没在攻城/砸墙）时，重新给它一条路：
## 先走正常路线，走不通就走突破口，再不行就原地砸墙。
func _update_stuck_enemies(delta: float) -> void:
	_stuck_tick += delta
	if _stuck_tick < 1.0:
		return
	_stuck_tick = 0.0
	for enemy in _enemies:
		if not is_instance_valid(enemy) or enemy.sieging or enemy.hold_position:
			continue
		var key: int = enemy.get_instance_id()
		var last: Vector2 = _stuck_positions.get(key, Vector2(9999, 9999))
		var moved: float = enemy.position.distance_to(last)
		_stuck_positions[key] = enemy.position
		if last.x > 9000.0:
			continue
		if moved > 0.08 or (enemy.chasing and enemy._find_unit(enemy.attack_range) != null):
			continue
		# 卡住了：重算
		var cell := board.world_to_cell(enemy.position)
		if not board.is_inside(cell):
			continue
		var path := _objective_path(cell)
		if path.size() > 1:
			enemy._done = false
			enemy.chasing = false
			enemy.chase_cell = Vector2i(-1, -1)
			enemy.resume_route(path, board)
			continue
		var breakthrough := _breakthrough_route(cell)
		if breakthrough.size() > 1:
			enemy._done = false
			enemy.hold_position = true
			enemy.follow_cells(breakthrough, board)
			continue
		# 连突破口都没有：就地砸最近的墙
		enemy.hold_position = true
		enemy._done = true


## 砸墙的敌人：路一通就重新出发。
func _update_breakthrough(delta: float) -> void:
	_breakthrough_tick += delta
	if _breakthrough_tick < 0.5:
		return
	_breakthrough_tick = 0.0
	for enemy in _enemies:
		if not is_instance_valid(enemy) or not enemy.hold_position:
			continue
		var cell := board.world_to_cell(enemy.position)
		if not board.is_inside(cell):
			continue
		var path := _objective_path(cell)
		if path.size() > 1:
			enemy.hold_position = false
			enemy._done = false
			enemy.resume_route(path, board)


## 士气回落：高于中心值就往下掉，低于中心值往上爬。
func _apply_morale_drift(delta: float) -> void:
	if not morale_enabled or morale_drift <= 0.0:
		return
	if _morale > morale_center:
		_morale = maxf(morale_center, _morale - morale_drift * delta)
	elif _morale < morale_center:
		_morale = minf(morale_center, _morale + morale_drift * delta)


## 士气自然恢复：慢慢回到 morale_regen_cap。
func _apply_morale_regen(delta: float) -> void:
	if not morale_enabled or morale_regen <= 0.0:
		return
	if _morale >= morale_regen_cap:
		return
	_morale = minf(morale_regen_cap, _morale + morale_regen * delta)


## 士气影响我方攻击力：0 士气 0.65 倍，50 士气约 0.93 倍，100 士气 1.2 倍。
func _apply_morale() -> void:
	var mult := 1.0
	if morale_enabled:
		mult = 0.65 + 0.55 * (_morale / MORALE_MAX)
	var game_mult := (FINAL_PLAYER_ATK if _elapsed >= final_phase_time else 1.0) * player_attack_scale
	for unit in _unit_nodes.values():
		if is_instance_valid(unit):
			unit.morale_mult = mult
			unit.game_attack_mult = game_mult


## 士气：没有图标，用「士气 + 数字」显示。
func _add_text_item(title_text: String) -> Label:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_override("font", SongFont.make(600.0))
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.24, 0.22, 0.20))
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var value := Label.new()
	value.add_theme_font_override("font", SongFont.make(600.0))
	value.add_theme_font_size_override("font_size", 34)
	value.add_theme_color_override("font_color", Color(0.10, 0.10, 0.11))
	value.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.35))
	value.add_theme_constant_override("shadow_offset_x", 1)
	value.add_theme_constant_override("shadow_offset_y", 1)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(title)
	group.add_child(value)
	_resource_box.add_child(group)
	return value


## 按钮状态：买不起就变淡，正在放船的那艘保持全亮。
func _refresh_place_buttons() -> void:
	for type in _place_buttons:
		var button: TextureButton = _place_buttons[type]
		var stats: Dictionary = UnitClass.STATS[type]
		var affordable: bool = _supplies >= _unit_cost(stats) and _command >= float(stats.get("command_cost", 0.0))
		button.disabled = not affordable
		if _active_place_button == button:
			button.modulate = Color(1.08, 1.08, 1.08, 1.0)
		elif not affordable:
			button.modulate = Color(1.0, 1.0, 1.0, 0.45)
		else:
			button.modulate = Color(1.0, 1.0, 1.0, 1.0)


## 用用户给的墨迹图当按钮底：整张拉伸，文字压在墨迹上。
func _ink_button_style(tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = INK_BUTTON_TEXTURE
	style.modulate_color = tint
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _on_unit_button_down(type: int) -> void:
	if _intro_playing or _placing:
		return
	_enter_place_mode(type)


func _on_unit_button_pressed(_type: int) -> void:
	# 松开时还停在按钮上：刚按下去那一下保持放船模式等玩家拖；
	# 已经处于放船模式再点按钮，则取消。
	if _intro_playing:
		return
	if _placing and not _place_drag_held:
		_cancel_place_mode()


func _enter_place_mode(type: int) -> void:
	if _is_over or _placing:
		return
	var stats: Dictionary = UnitClass.STATS[type]
	var command_cost: float = float(stats.get("command_cost", 0.0))
	if _command < command_cost:
		_center_toast_show("指挥点不足：%s 需要 %d" % [stats.name, int(command_cost)])
		return
	if _supplies < _unit_cost(stats):
		_center_toast_show("粮草不足：%s 需要 %d" % [stats.name, int(round(_unit_cost(stats)))])
		return

	_placing = true
	_place_type = type
	_place_drag_held = true
	_select_tower(Vector2i(-1, -1))
	_ghost_unit = UNIT_SCENE.instantiate()
	_ghost_unit.is_ghost = true
	_ghost_unit.art_style = unit_art_style
	if unit_art_style == "infantry":
		_ghost_unit.anim_id = str(INFANTRY_IDS.get(type, "spear"))
	_ghost_unit.line_of_sight = unit_line_of_sight
	if type == 0:
		_ghost_unit.bonus_attack = spear_bonus_attack
		_ghost_unit.bonus_range = spear_bonus_range * HexBoardClass.HEX_WIDTH
	_ghost_unit.setup(type)
	_ghost_unit.modulate = Color(1, 1, 1, 0.65)
	_board_view.add_child(_ghost_unit)
	# 必须在进树之后再关，否则会被 _process 自动开启。
	_ghost_unit.set_process(false)
	_board_view.show_grid = true
	_board_view.show_veil = true

	_active_place_button = _place_buttons.get(type)
	_refresh_place_buttons()
	_update_ghost()
	_toast("把%s拖到格子上，松手放下" % stats.name)


func _cancel_place_mode() -> void:
	if not _placing:
		return
	_placing = false
	_place_drag_held = false
	if _ghost_unit != null and is_instance_valid(_ghost_unit):
		_ghost_unit.queue_free()
	_ghost_unit = null
	_board_view.show_grid = false
	_board_view.show_veil = false
	_board_view.hover_cell = Vector2i(-1, -1)
	_board_view.drag_cell = Vector2i(-1, -1)
	_board_view.drag_target_cell = Vector2i(-1, -1)
	_clear_route_preview()
	_board_view.queue_redraw()
	_active_place_button = null
	_refresh_place_buttons()
	_place_type = -1


func _update_ghost() -> void:
	_apply_ghost(_board_view.to_local(get_global_mouse_position()))


## 用给定的棋盘本地坐标更新虚影（方便测试）。
func _apply_ghost(mouse_local: Vector2) -> void:
	if _ghost_unit == null or not is_instance_valid(_ghost_unit):
		return
	var cell := board.world_to_cell(mouse_local)
	var stats: Dictionary = UnitClass.STATS[_place_type]
	if board.is_inside(cell) and not board.is_removed(cell):
		_ghost_unit.position = board.cell_center(cell)
		_board_view.hover_cell = cell
		var affordable := _supplies >= _unit_cost(stats) and _command >= float(stats.get("command_cost", 0.0))
		var valid := affordable and _can_place(cell)
		_board_view.hover_valid = valid
		_ghost_unit.modulate = Color(1.0, 0.55, 0.55, 0.65) if not valid else Color(1, 1, 1, 0.65)
		if valid:
			_update_route_preview(cell)
		else:
			_clear_route_preview()
	else:
		_ghost_unit.position = mouse_local
		_board_view.hover_cell = Vector2i(-1, -1)
		_clear_route_preview()
	_board_view.queue_redraw()


## 悬停放兵时，预览"放下之后"敌人会走的新路线，并给出长度差。
func _update_route_preview(cell: Vector2i) -> void:
	if board == null:
		return
	# 只报“离这次悬停最近的那个出生点”的绕路格数：
	# 把所有出生点的差值加在一起会把 8 个 +1 说成“多走 8 格”。
	var best_dist := 1 << 30
	var best_delta := 0
	for spawn in board.spawn_cells:
		var old_len := _objective_path(spawn).size()
		if old_len < 2:
			continue
		var new_cells := _objective_path(spawn, cell)
		if new_cells.size() < 2:
			# 这条路被彻底封死：按“原地砸墙”处理，不算绕路
			continue
		var dist: int = board.hex_distance(spawn, cell)
		if dist < best_dist:
			best_dist = dist
			best_delta = new_cells.size() - old_len

	# 预测线已移除：只记录长度差，不再弹提示
	_ghost_paths = []
	_ghost_delta = best_delta
	_board_view.ghost_paths = []
	_board_view.queue_redraw()


func _clear_route_preview() -> void:
	_ghost_paths = []
	_board_view.ghost_paths = []
	_ghost_delta = 0
	_board_view.queue_redraw()


func _try_place(cell: Vector2i) -> void:
	if board == null or not board.is_inside(cell) or _place_type < 0:
		if _placing:
			_cancel_place_mode()
		return
	var stats: Dictionary = UnitClass.STATS[_place_type]
	if _supplies < _unit_cost(stats):
		_toast("粮草不足：%s 需要 %d" % [stats.name, int(round(_unit_cost(stats)))])
		return
	if not _can_place(cell):
		_toast("这里不能放")
		_cancel_place_mode()
		return
	var type := _place_type
	_cancel_place_mode()
	_try_build(cell, type, true)


func _point_over_unit_buttons(viewport_position := get_viewport().get_mouse_position()) -> bool:
	for button: BaseButton in _place_buttons.values():
		var local := button.get_global_transform_with_canvas().affine_inverse() * viewport_position
		if button.is_visible_in_tree() and Rect2(Vector2.ZERO, button.size).has_point(local):
			return true
	return false


# ---------------------------------------------------------------- 拖拽移动

func _on_left_pressed(cell: Vector2i) -> void:
	if _unit_nodes.has(cell):
		var tower = _unit_nodes[cell]
		if tower.is_moving():
			_toast("塔正在移动")
			return
		_drag_candidate_tower = tower
		_drag_candidate_cell = cell
		_drag_start_local = _board_view.to_local(get_global_mouse_position())
	else:
		_try_build(cell)


func _on_left_released() -> void:
	if _dragging:
		_finish_drag()
	_drag_candidate_tower = null
	_drag_candidate_cell = Vector2i(-1, -1)


func _start_drag() -> void:
	_dragging = true
	_drag_tower = _drag_candidate_tower
	_drag_from_cell = _drag_candidate_cell
	if _drag_tower != null and is_instance_valid(_drag_tower):
		_drag_tower.being_dragged = true
	var mouse_local: Vector2 = _board_view.to_local(get_global_mouse_position())
	_drag_grab_offset = _drag_tower.position - mouse_local
	_drag_tower.set_held(true)
	_board_view.hover_cell = Vector2i(-1, -1)
	_board_view.show_grid = true
	_board_view.show_veil = true
	_board_view.queue_redraw()


func _update_drag() -> void:
	_apply_drag(_board_view.to_local(get_global_mouse_position()))


## 用给定的鼠标位置（棋盘本地坐标）更新拖拽状态，方便测试。
func _apply_drag(mouse_local: Vector2) -> void:
	if _drag_tower == null or not is_instance_valid(_drag_tower):
		_end_drag_visuals()
		return
	var target_position := _clamp_to_board(mouse_local + _drag_grab_offset)
	_drag_tower.position = target_position

	var under_cell := board.world_to_cell(target_position)
	_board_view.drag_cell = under_cell if board.is_inside(under_cell) else Vector2i(-1, -1)

	var target_cell := board.world_to_cell(mouse_local)
	if not board.is_inside(target_cell):
		target_cell = Vector2i(-1, -1)
	if target_cell != _board_view.drag_target_cell:
		_board_view.drag_target_cell = target_cell
		_drag_target_valid = _can_drop(_drag_from_cell, target_cell)
	_board_view.drag_target_valid = _drag_target_valid
	_board_view.queue_redraw()


func _finish_drag() -> void:
	var tower = _drag_tower
	var from_cell := _drag_from_cell
	var target_cell: Vector2i = _board_view.drag_target_cell
	var valid := _drag_target_valid
	_end_drag_visuals()
	if tower == null or not is_instance_valid(tower):
		return
	tower.set_held(false)
	if valid and target_cell != from_cell and board.is_inside(target_cell):
		tower.position = board.cell_center(from_cell)
		if _try_move_unit(from_cell, target_cell):
			return
	tower.move_to(board.cell_center(from_cell), 0.18)


func _cancel_drag() -> void:
	var tower = _drag_tower
	var from_cell := _drag_from_cell
	_end_drag_visuals()
	if tower != null and is_instance_valid(tower):
		tower.set_held(false)
		tower.move_to(board.cell_center(from_cell), 0.18)


func _end_drag_visuals() -> void:
	if _drag_tower != null and is_instance_valid(_drag_tower):
		_drag_tower.being_dragged = false
	_dragging = false
	_drag_tower = null
	_drag_candidate_tower = null
	_drag_candidate_cell = Vector2i(-1, -1)
	_board_view.show_grid = false
	_board_view.show_veil = false
	_board_view.drag_cell = Vector2i(-1, -1)
	_board_view.drag_target_cell = Vector2i(-1, -1)
	_board_view.queue_redraw()


func _clamp_to_board(point: Vector2) -> Vector2:
	var half := board.bounds().size * 0.5
	return Vector2(
		clampf(point.x, -half.x + 0.6, half.x - 0.6),
		clampf(point.y, -half.y + 0.6, half.y - 0.6)
	)


## 松手时这一格能不能放：空格、不堵路、指挥点够。
func _can_drop(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if to_cell == Vector2i(-1, -1):
		return false
	if to_cell == from_cell:
		return true
	if not board.is_inside(to_cell):
		return false
	if board.is_removed(to_cell):
		return false
	if board.spawn_cells.has(to_cell) or _unit_nodes.has(to_cell):
		return false
	if board.is_blocked(to_cell):
		return false
	if _enemy_near(to_cell):
		return false
	var route := _move_route(from_cell, from_cell, to_cell)
	return route.size() > 1 and _command >= (route.size() - 1) * move_cost_per_cell


## 预览和下令都按实际航线计费。寻路期间临时放开这艘船自己的预留格。
func _move_route(from_cell: Vector2i, start_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var tower = _unit_nodes[from_cell]
	var reservations := {}
	for cell in [from_cell, tower.travel_origin]:
		if board.blocked.has(cell):
			reservations[cell] = board.blocked[cell]
			board.unblock(cell)
	var route: Array[Vector2i] = []
	if _can_move_unit(start_cell, to_cell):
		route = board.find_path(start_cell, to_cell)
	board.blocked.merge(reservations, true)
	return route


## 把塔从 from_cell 移到 to_cell，按格子距离扣指挥点。成功返回 true。
func _try_move_unit(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if board == null or not board.is_inside(to_cell):
		return false
	if board.is_removed(to_cell):
		_toast("这一格不开放")
		return false
	if board.spawn_cells.has(to_cell):
		_toast("出生点不能停船")
		return false

	var tower = _unit_nodes.get(from_cell)
	if tower == null or not is_instance_valid(tower):
		return false

	# 航行中也能改目的地：从它当前所在的位置重新算路
	var start_cell := from_cell
	if tower.is_moving():
		var current := board.world_to_cell(tower.position)
		if board.is_inside(current):
			start_cell = current
	# 自己预留的格子可作为折返目标。
	var own_origin: Vector2i = tower.travel_origin
	if _unit_nodes.has(to_cell) and to_cell != from_cell:
		_toast("目标格已经有东西了")
		return false
	if board.is_blocked(to_cell) and to_cell != own_origin and to_cell != from_cell:
		_toast("目标格已经有东西了")
		return false
	if start_cell == to_cell:
		if not tower.is_moving():
			_toast("已经在这一格了")
			return false
		# 航行中把目的地改回脚下这一格：就地停下，不再往前开
		board.unblock(from_cell)
		if tower.travel_origin != Vector2i(-1, -1):
			board.unblock(tower.travel_origin)
		tower.travel_origin = Vector2i(-1, -1)
		_unit_nodes.erase(from_cell)
		_unit_nodes[to_cell] = tower
		if to_cell != board.base_cell:
			board.block(to_cell, "unit")
		var settle := PackedVector2Array()
		settle.append(board.cell_center(to_cell))
		tower.move_through(settle)
		_refresh_move_markers()
		if _selected_unit_cell == from_cell:
			_select_tower(to_cell)
		return true

	if _enemy_near(to_cell):
		_toast("敌人正从这里经过")
		return false

	var route := _move_route(from_cell, start_cell, to_cell)
	if route.size() < 2:
		_toast("路被堵住了，无法移动")
		return false
	var distance := route.size() - 1
	var cost := distance * move_cost_per_cell
	if _command < cost:
		_center_toast_show("指挥点不足：移动 %d 格需要 %s" % [distance, str(cost)])
		return false

	board.unblock(from_cell)
	if own_origin != Vector2i(-1, -1):
		board.unblock(own_origin)
	if start_cell != board.base_cell:
		board.block(start_cell, "unit")
	if to_cell != board.base_cell:
		board.block(to_cell, "unit")
	_unit_nodes.erase(from_cell)
	_unit_nodes[to_cell] = tower
	tower.travel_origin = start_cell

	var points := PackedVector2Array()
	for path_cell in route:
		if path_cell != start_cell:
			points.append(board.cell_center(path_cell))
	tower.move_through(points)
	_refresh_move_markers()
	if _selected_unit_cell == from_cell:
		_select_tower(to_cell)

	_command -= cost
	_repath_enemies()
	_refresh_paths()
	_update_stats()
	_update_resources()
	return true


## 滑行期间在目的地显示带刻度的蓝框，落地后自动消失；
## 同时移动几艘船就画几个框。
func _refresh_move_markers() -> void:
	var cells: Array = []
	for cell in _unit_nodes:
		var unit = _unit_nodes[cell]
		if is_instance_valid(unit) and unit.is_moving():
			cells.append(cell)
	if cells == _board_view.move_marker_cells:
		return
	_board_view.move_marker_cells = cells
	_board_view.queue_redraw()


## 假设塔从 from_cell 挪到 to_cell，检查所有出生点是否还走得到基地。
func _can_move_unit(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	# 基地主格 E4 不停船阻挡（敌人还要从这里进基地），直接允许
	if to_cell == board.base_cell:
		return true
	if allow_full_block:
		return true
	var previous = board.blocked.get(from_cell)
	board.unblock(from_cell)
	var reachable := true
	for spawn in board.spawn_cells:
		if board.find_path_excluding(spawn, board.base_cell, to_cell).is_empty():
			reachable = false
			break
	if previous != null:
		board.block(from_cell, previous)
	return reachable


## 假设这一格被挡住，检查所有出生点是否都还能走到基地。
func _can_block(cell: Vector2i) -> bool:
	if cell == board.base_cell:
		return false
	if board.is_blocked(cell):
		return false
	if free_cells.has(cell) or build_on_spawn:
		return true
	if board.spawn_cells.has(cell):
		return false
	if allow_full_block:
		return true
	board.block(cell, "check")
	var reachable := true
	for spawn in board.spawn_cells:
		if board.find_path(spawn, board.base_cell).is_empty():
			reachable = false
			break
	board.unblock(cell)
	return reachable


## 单位实际造价（受关卡倍率影响）。
func _unit_cost(stats: Dictionary) -> float:
	return float(stats.cost) * unit_cost_scale


func _deployment_origin() -> Vector2i:
	return unit_spawn_cell if unit_spawn_cell != Vector2i(-1, -1) else board.base_cell


## 陆战出生格也允许驻兵。新兵可从该格出发，后续路径仍须逐格可走。
func _deployment_route(cell: Vector2i) -> Array[Vector2i]:
	var origin := _deployment_origin()
	var occupied: bool = board.blocked.get(origin) == "unit"
	if occupied:
		board.unblock(origin)
	var path := board.find_path(origin, cell)
	if occupied:
		board.block(origin, "unit")
	return path


func _can_place(cell: Vector2i) -> bool:
	if not board.is_inside(cell):
		return false
	if board.is_removed(cell):
		return false
	if board.is_blocked(cell):
		return false
	if _enemy_near(cell):
		return false
	return not _is_base_cell(cell) and _can_block(cell) and not _deployment_route(cell).is_empty()


func _enemy_near(cell: Vector2i) -> bool:
	var center := board.cell_center(cell)
	for enemy in _enemies:
		if is_instance_valid(enemy) and enemy.position.distance_to(center) < 0.75:
			return true
	return false


# ---------------------------------------------------------------- 剧情文案

## 解析剧本里的 at：支持 [0.5, 0.5] 和 "0.5, 0.5"（中文逗号也行）。
func _parse_at(at) -> Vector2:
	if at is Array and at.size() >= 2:
		return Vector2(float(at[0]), float(at[1]))
	if at is String:
		var parts := str(at).replace("，", ",").split(",")
		if parts.size() >= 2:
			return Vector2(parts[0].strip_edges().to_float(), parts[1].strip_edges().to_float())
	return Vector2(-1, -1)


## 每帧检查剧本里还没播过的条目，满足条件就交给字幕层。
func _check_story() -> void:
	if _story_overlay == null:
		return
	for line in _story_lines.LINES:
		var id := str(line.get("id", ""))
		if id.is_empty():
			continue
		var once: bool = line.get("once", true)
		if _story_fired.has(id):
			if once:
				continue
			var cooldown: float = line.get("cooldown", 20.0)
			if _elapsed - float(_story_fired[id]) < cooldown:
				continue
		if _story_condition(line.get("when", {})):
			_story_fired[id] = _elapsed
			var at_pos := _parse_at(line.get("at", null))
			_story_overlay.show_line(
				str(line.get("text", "")),
				str(line.get("where", "bottom")),
				float(line.get("seconds", line.get("second", 5.0))),
				at_pos
			)
			# 剧本里可以直接带出兵：{"sword": 2} + "cell": "P2"
			var spawn_spec = line.get("spawn", null)
			if spawn_spec is Dictionary and not spawn_spec.is_empty():
				_spawn_from_script(spawn_spec, _spawn_cell_from_data(line))


## 出兵时间表：和字幕完全独立，到点就在指定的出生格出怪。
## 场上敌方单位维持在 5~7 个，三个方向每边至少 2 个，出生格随机分散。
func _maintain_population(delta: float) -> void:
	_pop_timer -= delta
	if _pop_timer > 0.0:
		return
	_pop_timer = _pop_interval_now
	if spawn_groups.is_empty():
		# 没有分方向的关卡：直接从一个出生点出怪
		var fallback := _nearest_spawnable(spawn_cell)
		_spawn_enemy(_pick_enemy_type(), fallback, "")
		return
	var counts := _spawn_group_counts()
	var total := 0
	for group in counts:
		total += int(counts[group])
	# 动态难度：敌人数量跟着我方船数走（船多压力大，船少压力小）
	var pressure := _difficulty_pressure()
	var target := clampi(pop_target_base + int(round(pressure * pop_target_per_pressure)), pop_target_base, pop_target_max)
	# 出兵速度：压力越大出得越快
	_pop_interval_now = clampf(pop_interval - pop_interval_slope * pressure, pop_interval_min, pop_interval)
	var min_per := 1 if _elapsed < min_per_boost_time else 2
	if total >= target:
		return
	# 优先补不足 2 个的方向
	var pick := ""
	var lowest := 999
	for group in required_groups:
		var count: int = counts.get(group, 0)
		if count < min_per and count < lowest:
			lowest = count
			pick = group
	if pick == "":
		var groups: Array = spawn_groups.keys()
		_shuffle(groups)
		pick = str(groups[0])
	var cells: Array = spawn_groups[pick]
	var label := str(cells[_rng.randi_range(0, cells.size() - 1)])
	var cell := _cell_from_label(label)
	if not _is_spawnable(cell):
		cell = _nearest_spawnable(cell)
	_spawn_enemy(_pick_enemy_type(), cell, pick)


## 各方向场上还活着几个敌人。
func _spawn_group_counts() -> Dictionary:
	var counts := {}
	for group in spawn_groups:
		counts[group] = 0
	for enemy in _enemies:
		if not is_instance_valid(enemy):
			continue
		var group: String = str(enemy.spawn_group)
		if counts.has(group):
			counts[group] = int(counts[group]) + 1
	return counts


## 随时间段变化的敌人配比：前期全是倭刀船，中后期才出冲锋/炸弹。
## 敌人类型概率也随难度变化：船越多，精英（冲锋/炸弹）出现概率越高。
func _pick_enemy_type() -> int:
	var elite := clampf(elite_base + elite_per_pressure * _difficulty_pressure(), elite_base, elite_cap)
	var roll := _rng.randf()
	if roll >= elite:
		return 0
	# 精英里冲锋居多，炸弹占少数
	return 1 if _rng.randf() < 0.72 else 2


## 按一波的配置出兵：{"sword": 2, "charge": 1, "bomb": 1}，
## 同一波逐个出，间隔 0.35 秒；from_cell 是这一波指定的出生格。
func _spawn_from_script(spec: Dictionary, from_cell := Vector2i(-1, -1)) -> void:
	var delay := 0.0
	for key in spec:
		var type := _enemy_type_by_name(str(key))
		if type < 0:
			continue
		var count := maxi(1, ceili(int(spec[key]) * wave_scale))
		for i in count:
			if delay <= 0.0:
				_spawn_enemy(type, from_cell)
			else:
				get_tree().create_timer(delay).timeout.connect(_spawn_enemy.bind(type, from_cell))
			delay += 0.6


func _enemy_type_by_name(type_name: String) -> int:
	match type_name:
		"small", "倭寇小船":
			# 小船已删掉，旧配置里出现就当倭刀船
			return 0
		"sword", "倭刀船":
			return 0
		"charge", "冲锋船":
			return 1
		"bomb", "炸弹船":
			return 2
	return -1


func _story_condition(when: Dictionary) -> bool:
	if when.is_empty():
		return false
	match str(when.get("type", "")):
		"start":
			return true
		"time":
			var raw := float(when.get("seconds", when.get("second", 0.0)))
			return _elapsed >= raw * story_time_scale
		"spawn":
			return _spawned_total >= int(when.get("count", 1))
		"kills":
			return _kills >= int(when.get("count", 1))
		"reached":
			return _reached >= int(when.get("count", 1))
		"base_hp":
			return _base_hp <= int(when.get("below", 10))
		"units":
			return _unit_nodes.size() >= int(when.get("count", 1))
		"supplies":
			return _supplies >= float(when.get("count", 0.0))
		"morale":
			if when.has("below"):
				return _morale <= float(when.get("below", 0.0))
			if when.has("above"):
				return _morale >= float(when.get("above", 100.0))
			return false
		"unit_died":
			return _units_lost >= int(when.get("count", 1))
		"game_over":
			return _is_over
	return false


# ---------------------------------------------------------------- 敌人

func _spawn_enemy(type := -1, from_cell := Vector2i(-1, -1), group := "") -> void:
	if board.spawn_cells.is_empty():
		return
	if type < 0:
		type = _random_enemy_type()
	var spawn := from_cell
	if spawn == Vector2i(-1, -1):
		spawn = board.spawn_cells[0]
	if not _is_spawnable(spawn):
		spawn = _nearest_spawnable(spawn)
		if spawn == Vector2i(-1, -1):
			return
	var waypoint := Vector2i(-1, -1)
	if random_waypoint and _rng.randf() < 0.45:
		waypoint = _pick_waypoint(spawn)
	var cells := _route_through(spawn, waypoint)
	var broke_through := false
	if cells.is_empty():
		# 路被彻底堵死：找一个贴着城墙、离目标最近的可达格，走过去砸墙
		cells = _breakthrough_route(spawn)
		broke_through = not cells.is_empty()
	if cells.is_empty():
		return
	# 从屏幕外进场：出生格偏哪一侧，就从那一侧的边缘外走进来（上方不会来兵）
	var view := get_viewport_rect().size
	var left_local: float = _board_view.to_local(Vector2.ZERO).x
	var right_local: float = _board_view.to_local(Vector2(view.x, 0.0)).x
	var bottom_local: float = _board_view.to_local(Vector2(0.0, view.y)).y
	var center_local: Vector2 = _board_view.to_local(view * 0.5)
	var cell_local: Vector2 = board.cell_center(spawn)
	var offset := cell_local - center_local
	var start_point := Vector2.ZERO
	var top_local: float = _board_view.to_local(Vector2.ZERO).y
	var forced := str(spawn_directions.get(group, ""))
	if forced == "top":
		start_point = Vector2(cell_local.x, top_local - 1.5)
	elif forced == "right":
		start_point = Vector2(right_local + 1.5, cell_local.y)
	elif forced == "left":
		start_point = Vector2(left_local - 1.5, cell_local.y)
	elif forced == "bottom":
		start_point = Vector2(cell_local.x, bottom_local + 1.5)
	elif offset.y < -absf(offset.x) * 1.2:
		# 偏上方：从顶部边缘外走进来
		start_point = Vector2(cell_local.x, top_local - 1.5)
	elif offset.y > absf(offset.x) * 1.2:
		# 偏下方：从底部边缘外进场（会被底部 UI 压在下面，不会挡住 UI）
		start_point = Vector2(cell_local.x, bottom_local + 1.5)
	elif offset.x >= 0.0:
		start_point = Vector2(right_local + 1.5, cell_local.y)
	else:
		start_point = Vector2(left_local - 1.5, cell_local.y)
	var points := PackedVector2Array()
	points.append(start_point)
	for cell in cells:
		points.append(board.cell_center(cell))
	var enemy = ENEMY_SCENE.instantiate()
	enemy.use_land_art = enemy_art_style == "land"
	enemy.melee_reach = sword_melee_reach
	enemy.configure(type)
	enemy.reached_base.connect(_on_enemy_reached)
	enemy.died.connect(_on_enemy_died)
	_board_view.add_child(enemy)
	enemy.set_max_hp(enemy.max_hp * (enemy_max_hp / 40.0) * _dynamic_hp_mult())
	enemy.attack_mult = _dynamic_atk_mult() * enemy_attack_scale * Progress.attack_multiplier()
	enemy.setup(points, enemy.speed_cells)
	enemy.speed *= _rng.randf_range(0.85, 1.15) * enemy_speed_scale
	enemy.waypoint = waypoint
	enemy.spawn_group = group
	enemy.hold_position = broke_through
	_enemies.append(enemy)
	_spawned_total += 1
	_toast("出怪：" + enemy.display_name)
	_update_stats()


## 按 L 时随机出的敌人：倭刀船最常见，炸弹船最少。
func _random_enemy_type() -> int:
	var roll := _rng.randf()
	if roll < 0.55:
		return 0
	if roll < 0.85:
		return 1
	return 2


## 随机挑一个中途要绕过去的空格子；没有合适的就返回 -1。
func _pick_waypoint(spawn: Vector2i) -> Vector2i:
	for attempt in 14:
		var cell := Vector2i(_rng.randi_range(0, board.columns - 1), _rng.randi_range(0, board.rows - 1))
		if not board.is_inside(cell) or board.is_blocked(cell):
			continue
		if cell == board.base_cell or board.spawn_cells.has(cell):
			continue
		var from_spawn := board.hex_distance(spawn, cell)
		if from_spawn < 2 or from_spawn > 7:
			continue
		if board.hex_distance(cell, board.base_cell) < 3:
			continue
		return cell
	return Vector2i(-1, -1)


## 拼出「起点 →（可选的中途格）→ 基地」的格子序列。
func _route_through(from: Vector2i, waypoint: Vector2i) -> Array[Vector2i]:
	var direct := _objective_path(from)
	if direct.is_empty() or waypoint == Vector2i(-1, -1):
		return direct
	var head := board.find_path(from, waypoint)
	var tail := board.find_path(waypoint, direct.back())
	if head.is_empty() or tail.is_empty():
		return direct
	var merged: Array[Vector2i] = head.duplicate()
	merged.append_array(tail.slice(1))
	return merged


func _on_enemy_reached(enemy) -> void:
	if _is_over or enemy.sieging:
		return
	if enemy.hold_position:
		# 在城墙下砸墙，不算攻上船坞
		return
	var cell := board.world_to_cell(enemy.position)
	if leak_cells.has(cell):
		_begin_siege(enemy)
		return
	# 只有真的走到基地格附近才算攻城；追人路线走完但人没了，就重新往基地走
	var base := _nearest_base_cell(cell)
	if enemy.chasing and _unit_nodes.has(enemy.chase_target_cell):
		enemy._points.clear()
		enemy._done = false
		return
	if board.hex_distance(cell, base) > 1:
		var route := _objective_path(cell)
		if route.size() > 1:
			enemy.resume_route(route, board)
		return
	_begin_siege(enemy)


func _begin_siege(enemy) -> void:
	enemy.sieging = true
	enemy._done = true
	_reached += 1
	if morale_enabled and morale_loss_per_reach > 0.0:
		_morale -= morale_loss_per_reach
	if win_needs_morale:
		_enemies.erase(enemy)
		_stuck_positions.erase(enemy.get_instance_id())
		enemy.escape()
		_update_resource_labels()
		_center_toast_show("敌人突围，士气 −%d" % int(morale_loss_per_reach), 1.2)
		_update_stats()
		return
	_update_stats()
	if _elapsed - _last_siege_toast > 3.0:
		_last_siege_toast = _elapsed
		_center_toast_show("敌人攻上船坞！", 1.2)


## 路被堵死时：BFS 找“贴着城墙（我方单位）、离目标最近”的可达格。
func _breakthrough_route(from: Vector2i) -> Array[Vector2i]:
	var goal := _route_goal(from)
	var visited := {from: true}
	var queue: Array[Vector2i] = [from]
	var best_cell := Vector2i(-1, -1)
	var best_score := 1.0e9
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for n in board.neighbors(cell):
			if _unit_nodes.has(n):
				var score := float(board.hex_distance(cell, goal))
				if score < best_score:
					best_score = score
					best_cell = cell
				break
		for n in board.neighbors(cell):
			if visited.has(n):
				continue
			if board.is_removed(n) or board.is_blocked(n):
				continue
			visited[n] = true
			queue.append(n)
	if best_cell == Vector2i(-1, -1):
		return []
	return board.find_path(from, best_cell)


## 优先选最近的判定格，封路时尝试其余目标，全部不可达才转入砸墙。
func _objective_path(from: Vector2i, extra := Vector2i(-1, -1)) -> Array[Vector2i]:
	var goals := base_cells if leak_cells.is_empty() else leak_cells
	var preferred := _route_goal(from)
	var best := board.find_path_excluding(from, preferred, extra)
	if not best.is_empty():
		return best
	var best_distance := 1 << 30
	for goal in goals:
		var distance := board.hex_distance(from, goal)
		if goal == preferred or distance >= best_distance:
			continue
		var path := board.find_path_excluding(from, goal, extra)
		if not path.is_empty():
			best = path
			best_distance = distance
	return best


## 敌人的行进目标：配了判定格就走向最近的判定格，否则走向基地。
func _route_goal(from_cell: Vector2i) -> Vector2i:
	if leak_cells.is_empty():
		return _nearest_base_cell(from_cell)
	var best := board.base_cell
	var best_distance := 1.0e12
	for cell in leak_cells:
		if not board.is_inside(cell) or board.is_removed(cell):
			continue
		var distance := float(board.hex_distance(from_cell, cell))
		if distance < best_distance:
			best_distance = distance
			best = cell
	return best


## 浮空基地血条：没有水寨贴图的关卡用，受击后或血量低于一半才亮。
func _build_hp_bar() -> void:
	if base_hp_cell == Vector2i(-1, -1):
		return
	var script := load("res://scripts/hp_float_bar.gd")
	_hp_bar = script.new()
	_hp_bar.visible = false
	_hp_bar.z_index = 30
	_board_view.add_child(_hp_bar)
	_hp_bar.position = board.cell_center(base_hp_cell) + Vector2(0.0, -0.9)
	_update_hp_bar()


func _update_hp_bar() -> void:
	if _hp_bar == null:
		return
	var ratio := clampf(float(_base_hp) / float(maxi(1, base_max_hp)), 0.0, 1.0)
	var hurt_recently := _elapsed - _last_base_damage < 3.0
	_hp_bar.visible = hurt_recently or _under_siege or ratio <= 0.5
	_hp_bar.ratio = ratio
	_hp_bar.queue_redraw()


## 敌人踏上判定格：守城关开始攻城，士气关结算突围。
func _update_leak_cells() -> void:
	if leak_cells.is_empty():
		return
	for i in range(_enemies.size() - 1, -1, -1):
		var enemy = _enemies[i]
		if not is_instance_valid(enemy) or enemy.sieging:
			continue
		var cell := board.world_to_cell(enemy.position)
		if leak_cells.has(cell):
			_begin_siege(enemy)


## 敌人被打死：从场上名单里移除并计入击杀。
func _on_enemy_died(enemy) -> void:
	_enemies.erase(enemy)
	if enemy.counts_as_kill:
		_kills += 1
		if morale_enabled:
			_morale += morale_per_kill
		_update_resource_labels()
	_update_stats()


func _repath_enemies() -> void:
	for enemy in _enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy.gathering:
			continue
		if enemy.chasing:
			# 追击目标下一拍会重新计算路线
			enemy.chase_cell = Vector2i(-1, -1)
			continue
		var cell := board.world_to_cell(enemy.position)
		if not board.is_inside(cell):
			continue
		var waypoint: Vector2i = enemy.waypoint
		if waypoint != Vector2i(-1, -1):
			var still_ahead: bool = board.hex_distance(cell, board.base_cell) > board.hex_distance(waypoint, board.base_cell)
			if not still_ahead or board.is_blocked(waypoint):
				waypoint = Vector2i(-1, -1)
				enemy.waypoint = waypoint
		var cells := _route_through(cell, waypoint)
		if cells.size() > 1:
			enemy.follow_cells(cells, board)


## 船停靠后一次付费维修，离港时结束。
func _repair_at_base(delta: float) -> void:
	# 每帧先清掉“维修中”标记，只有真正在回血的船才会被标回
	for other in _unit_nodes.values():
		if is_instance_valid(other):
			other.repairing = false
	# 只有玩家在船坞面板里点了「修复」的那一艘才会修
	if _repairing_cell == Vector2i(-1, -1):
		return
	var cell := _repairing_cell
	if not base_cells.has(cell) or not _unit_nodes.has(cell):
		_repairing_cell = Vector2i(-1, -1)
		return
	var unit = _unit_nodes[cell]
	if not is_instance_valid(unit) or unit.is_moving():
		return
	if unit.hp >= unit.max_hp:
		_repairing_cell = Vector2i(-1, -1)
		return
	unit.repairing = true
	unit.repair(REPAIR_HP_PER_SECOND * delta)


## 我方「相邻成团」的船数：至少有一个友军相邻的船才算。
func _player_cluster_count() -> int:
	var count := 0
	for cell in _unit_nodes.keys():
		for other in _unit_nodes.keys():
			if other != cell and board.hex_distance(cell, other) <= 1:
				count += 1
				break
	return count


## 场上最大的一坨相邻敌人的数量。
func _largest_enemy_cluster() -> int:
	var cells: Array[Vector2i] = []
	for enemy in _enemies:
		if not is_instance_valid(enemy) or enemy.sieging:
			continue
		var cell := board.world_to_cell(enemy.position)
		if board.is_inside(cell):
			cells.append(cell)
	var best := 0
	var seen := {}
	for start in cells:
		if seen.has(start):
			continue
		var stack: Array[Vector2i] = [start]
		var size := 0
		while not stack.is_empty():
			var current: Vector2i = stack.pop_back()
			if seen.has(current):
				continue
			seen[current] = true
			size += 1
			for candidate in cells:
				if not seen.has(candidate) and board.hex_distance(current, candidate) <= 1:
					stack.append(candidate)
		best = maxi(best, size)
	return best


## 集结时往自己出生方向靠。
func _rally_cell_for(enemy) -> Vector2i:
	var group := str(enemy.spawn_group)
	if spawn_groups.has(group):
		for label in spawn_groups[group]:
			var cell := _cell_from_label(str(label))
			if board.is_inside(cell) and not board.is_removed(cell):
				return cell
	return Vector2i(-1, -1)


func _update_chasing(delta: float) -> void:
	_chase_tick += delta
	if _chase_tick < 0.22:
		return
	_chase_tick = 0.0

	# 我方挤成一团（相邻的船超过 3 艘）→ 敌人先集结到 5 艘相邻再进攻
	var player_clustered := _player_cluster_count() > PLAYER_CLUSTER_THRESHOLD
	var gathered := _largest_enemy_cluster() >= GATHER_SIZE
	if player_clustered and not gathered:
		_gather_timer += 0.22
		if _gather_timer >= GATHER_TIMEOUT:
			gathered = true
	else:
		_gather_timer = 0.0
	var gathering := player_clustered and not gathered

	for enemy in _enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy.sieging or enemy.hold_position:
			continue
		var enemy_cell := board.world_to_cell(enemy.position)
		if not board.is_inside(enemy_cell):
			continue
		enemy.gathering = gathering
		if gathering:
			# 集结阶段：都往自己方向的集结点靠
			var rally := _rally_cell_for(enemy)
			if rally != Vector2i(-1, -1) and enemy.chase_cell != rally:
				enemy.chase_cell = rally
				enemy.chasing = false
				if board.hex_distance(enemy_cell, rally) > 1:
					var gather_path := board.find_path(enemy_cell, rally)
					if gather_path.size() > 1:
						enemy.follow_cells(gather_path, board)
			continue
		# 炸弹船优先扑向周围友军最多的那一坨
		var target = _densest_unit_for(enemy) if enemy.enemy_type == Enemy.Type.BOMB else _nearest_unit_for(enemy)
		# 附近有同伴已经锁定了目标时，跟着它们一起打（成群后再扑）
		var shared := _shared_chase_cell(enemy)
		if shared.x >= 0 and _unit_nodes.has(shared):
			target = _unit_nodes[shared]
		if target != null:
			var unit_cell := board.world_to_cell(target.position)
			if not board.is_inside(unit_cell) or board.is_removed(unit_cell):
				continue
			# 单位自己占着那一格，寻路要走向它旁边的空格
			if enemy.chasing and enemy.chase_target_cell == unit_cell and enemy.chase_cell.x >= 0:
				continue
			var cells := _chase_route(enemy_cell, unit_cell)
			if not cells.is_empty():
				enemy.chasing = true
				enemy.chase_cell = cells.back()
				enemy.chase_target_cell = unit_cell
				if cells.size() > 1:
					enemy.resume_route(cells, board)
				else:
					enemy._points.clear()
					enemy._done = false
				continue
		if enemy.chasing:
			# 我方单位全灭，回去打基地
			enemy.chasing = false
			enemy.chase_cell = Vector2i(-1, -1)
			var cells := _objective_path(enemy_cell)
			if cells.size() > 1:
				enemy.resume_route(cells, board)


func _nearest_unit_for(enemy):
	# 只在视野范围内才「发现」我方船：视野远大于攻击距离
	var best = null
	var best_distance: float = enemy.vision_range
	for unit in _unit_nodes.values():
		if not is_instance_valid(unit) or unit.is_ghost or unit.being_dragged:
			continue
		var distance: float = enemy.position.distance_to(unit.position)
		if distance < best_distance:
			best_distance = distance
			best = unit
	return best


## 炸弹船用：找“周围两格内友军最多”的单位，并列时取最近的。
func _densest_unit_for(enemy):
	var best = null
	var best_neighbors := -1
	var best_distance := 1.0e12
	for cell in _unit_nodes:
		var unit = _unit_nodes[cell]
		if unit == null or not is_instance_valid(unit) or unit.is_ghost or unit.being_dragged:
			continue
		var neighbors := 0
		for other_cell in _unit_nodes:
			if other_cell == cell:
				continue
			if board.hex_distance(cell, other_cell) <= 2:
				neighbors += 1
		var distance: float = enemy.position.distance_to(unit.position)
		if distance > enemy.vision_range:
			continue
		if neighbors > best_neighbors or (neighbors == best_neighbors and distance < best_distance):
			best_neighbors = neighbors
			best_distance = distance
			best = unit
	return best


## 附近同伴里出现最多的追击目标（至少 2 个同伴锁定同一目标时才返回）。
func _shared_chase_cell(enemy) -> Vector2i:
	var counts := {}
	for other in _enemies:
		if other == enemy or not is_instance_valid(other):
			continue
		if other.gathering or not other.chasing:
			continue
		if enemy.position.distance_to(other.position) > 4.0:
			continue
		var cell: Vector2i = other.chase_target_cell
		counts[cell] = int(counts.get(cell, 0)) + 1
	var best := Vector2i(-1, -1)
	var best_count := 0
	for cell in counts:
		if int(counts[cell]) > best_count:
			best_count = int(counts[cell])
			best = cell
	return best if best_count >= 2 else Vector2i(-1, -1)


## 走到目标相邻的可达格；优先尝试距离最近的一格。
func _chase_route(from: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var neighbors := board.neighbors(target)
	neighbors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return board.hex_distance(from, a) < board.hex_distance(from, b))
	for goal in neighbors:
		var path := board.find_path(from, goal)
		if not path.is_empty():
			return path
	return []


func _refresh_paths() -> void:
	# 预测用：每个出生点到“敌人都市目标”的路线（用来算放兵后的长度差）
	_spawn_paths.clear()
	for spawn in board.spawn_cells:
		var cells := _objective_path(spawn)
		if cells.size() < 2:
			continue
		var points := PackedVector2Array()
		for cell in cells:
			points.append(board.cell_center(cell))
		_spawn_paths.append(points)
	_update_display_paths()


## 画面上显示的路线：优先画场上敌人“接下来要走的路”，没有敌人时才画预测路线。
func _update_display_paths() -> void:
	var live: Array = []
	for enemy in _enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy.sieging or enemy.hold_position:
			continue
		var points := PackedVector2Array()
		points.append(enemy.position)
		var index: int = enemy._index
		while index < enemy._points.size():
			points.append(enemy._points[index])
			index += 1
		if points.size() >= 2:
			live.append(points)
	_board_view.preview_paths = live
	_board_view.queue_redraw()


# ---------------------------------------------------------------- 界面

func _mouse_cell() -> Vector2i:
	var local: Vector2 = _board_view.to_local(get_global_mouse_position())
	var cell: Vector2i = board.world_to_cell(local)
	if not board.is_inside(cell) or board.is_removed(cell):
		return Vector2i(-1, -1)
	return cell


func _update_hover() -> void:
	# 没在放置单位时，鼠标不显示任何格子高亮。
	if _board_view.hover_cell != Vector2i(-1, -1):
		_board_view.hover_cell = Vector2i(-1, -1)
		_board_view.queue_redraw()


func _update_stats() -> void:
	_refresh_panel()


func _update_resources() -> void:
	_refresh_panel()


## 把当前数值刷到 J 面板上（面板关着时什么都不用做）。
func _refresh_panel() -> void:
	if _stats_panel == null or not _stats_panel.visible:
		return
	_stats_panel.update_values({
		"command": "%d / %d" % [floori(_command), int(command_max)],
		"supplies": "%d / %d" % [floori(_supplies), int(supplies_max)],
		"base_hp": "%d / %d" % [_base_hp, base_max_hp],
		"morale_goal": "%d / %d" % [int(_morale), int(morale_win_threshold)],
		"enemies": str(_enemies.size()),
		"units": str(_unit_nodes.size()),
		"kills": str(_kills),
		"arrived": str(_reached),
		"morale": "%d / %d" % [int(round(_morale)), int(MORALE_MAX)],
		"difficulty": "%d（压力 %.2f）" % [int(round(_difficulty_points())), _difficulty_pressure()],
	})
	_stats_panel.set_message(_last_message)


## 基地血量耗尽：暂停游戏，弹出失败页面。
func _game_over() -> void:
	if _is_over:
		return
	_is_over = true
	if _placing:
		_cancel_place_mode()
	if _selected_unit_cell != Vector2i(-1, -1):
		_select_tower(Vector2i(-1, -1))
	_board_view.drag_target_cell = Vector2i(-1, -1)
	_board_view.queue_redraw()
	if _dragging:
		var held_tower = _drag_tower
		var from_cell := _drag_from_cell
		_end_drag_visuals()
		if held_tower != null and is_instance_valid(held_tower):
			held_tower.set_held(false)
			held_tower.position = board.cell_center(from_cell)
	if _story_overlay != null:
		_story_overlay.modulate.a = 0.0
	var was_easy := Progress.easy_mode
	Progress.note_loss()
	var softened := (not was_easy) and Progress.easy_mode
	get_tree().paused = true
	var page = GAME_OVER_SCENE.instantiate()
	add_child(page)
	page.set_level(_level_music_key())
	page.set_arrived(_reached)
	if softened:
		page.add_note("敌人攻势已减弱：攻击力 ×0.7（永久生效）")
	page.retry_requested.connect(_on_retry_requested)
	page.menu_requested.connect(_on_menu_requested)


## 时间到了但士气不够：按失败处理（第三关）。
func _lose_morale() -> void:
	if _is_over:
		return
	_is_over = true
	if _placing:
		_cancel_place_mode()
	if _story_overlay != null:
		_story_overlay.modulate.a = 0.0
	var was_easy := Progress.easy_mode
	Progress.note_loss()
	var softened := (not was_easy) and Progress.easy_mode
	get_tree().paused = true
	var page = GAME_OVER_SCENE.instantiate()
	add_child(page)
	page.set_level(_level_music_key())
	page.set_morale_defeat(_morale, morale_win_threshold)
	if softened:
		page.add_note("敌人攻势已减弱：攻击力 ×0.7（永久生效）")
	page.retry_requested.connect(_on_retry_requested)
	page.menu_requested.connect(_on_menu_requested)


## 撑满一局：先播这关的收尾插画，再弹胜利页面。
func _win() -> void:
	if _is_over:
		return
	_is_over = true
	victory = true
	if _placing:
		_cancel_place_mode()
	if _selected_unit_cell != Vector2i(-1, -1):
		_select_tower(Vector2i(-1, -1))
	_board_view.drag_target_cell = Vector2i(-1, -1)
	_board_view.queue_redraw()
	if _dragging:
		_end_drag_visuals()
	if _story_overlay != null:
		_story_overlay.modulate.a = 0.0
	var index := _level_index()
	Progress.complete_level(index, {"kills": _kills, "base": _base_hp, "reached": _reached})
	if index < LEVEL_SCENES.size():
		# 通关后直接接下一关，中间不弹菜单
		await _fade_and_change(LEVEL_SCENES[index])
		return
	# 第三关通关：播终章，然后回主菜单
	Music.play("story")
	if await _play_cutscene("fin"):
		_fade_to_menu()


## 当前是第几关（1 起）。
func _level_index() -> int:
	if scene_file_path.ends_with("game_level3.tscn"):
		return 3
	if scene_file_path.ends_with("game_level2.tscn"):
		return 2
	return 1


## 黑场过渡到下一个场景。
func _fade_and_change(path: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 130
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 1.0, 0.7)
	await tween.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


## 黑场回到主菜单。
func _fade_to_menu() -> void:
	await _fade_and_change("res://scenes/main_menu.tscn")


func _on_retry_requested() -> void:
	get_tree().paused = false
	retry_next = true
	if get_tree().reload_current_scene() != OK:
		retry_next = false


func _on_menu_requested() -> void:
	get_tree().paused = false
	skip_story_next = false
	get_tree().change_scene_to_file(MENU_SCENE)


## 现在没有常驻 UI，提示信息存起来，按 J 打开面板时显示在「提示」一栏。
func _toast(message: String) -> void:
	_last_message = message


## 战斗中按 V 重读本关正式章节，沿用战役播放器。
func _open_vn() -> void:
	VN.open_file(VN.chapter_path(_level_chapter()), {"auto_advance": false, "read_on_entry": true})


func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
