extends CanvasLayer

## 结算页面：胜利/失败共用，按关卡换文案。

signal retry_requested
signal menu_requested

@onready var _title: Label = $Panel/Margin/VBox/Title
@onready var _hint: Label = $Panel/Margin/VBox/Hint
@onready var _stats_label: Label = $Panel/Margin/VBox/Stats
@onready var _retry_button: Button = $Panel/Margin/VBox/Buttons/Retry
@onready var _menu_button: Button = $Panel/Margin/VBox/Buttons/Menu

## 每关的胜/负标题、说明与计数单位。
const COPY := {
	"l1": {
		"win_title": "寨门未破",
		"win_hint": "天亮了，倭船退出了海口 · 第一关通过",
		"win_stat": "共击沉 %d 艘敌船",
		"lose_title": "寨门破了",
		"lose_hint": "敌人从水门涌了进来 · 再来一次",
		"lose_stat": "共 %d 艘敌船抵达基地",
		"retry": "再守一夜",
	},
	"l2": {
		"win_title": "城还在",
		"win_hint": "三座桥都守住了，百姓进了城 · 第二关通过",
		"win_stat": "共击退 %d 名敌兵",
		"lose_title": "城门破了",
		"lose_hint": "敌人越过城墙 · 再来一次",
		"lose_stat": "共 %d 名敌兵攻上城头",
		"retry": "再守一次",
	},
	"l3": {
		"win_title": "滩头收了",
		"win_hint": "倭寇被赶回海上，这一仗打完了 · 第三关通过",
		"win_stat": "共击杀 %d 名敌兵",
		"lose_title": "阵线崩了",
		"lose_hint": "士气散尽，队伍退了回来 · 再来一次",
		"lose_stat": "共 %d 名敌兵突破阵线",
		"retry": "再打一次",
	},
}

var _copy: Dictionary = COPY["l1"]


func _ready() -> void:
	_retry_button.pressed.connect(_on_retry_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)


func set_level(key: String) -> void:
	_copy = COPY.get(key, COPY["l1"])
	_retry_button.text = str(_copy.get("retry", "再试一次"))


## 失败：显示本局攻进来的敌人数量。
func set_arrived(count: int) -> void:
	_title.text = str(_copy.get("lose_title", "城破了"))
	_hint.text = str(_copy.get("lose_hint", ""))
	_stats_label.text = str(_copy.get("lose_stat", "共 %d 个敌人抵达基地")) % count


func set_morale_defeat(morale: float, threshold: float) -> void:
	_title.text = "士气不足"
	_hint.text = "守到了最后一刻，但士气未达到通关要求"
	_stats_label.text = "最终士气 %.1f / 目标 %.1f" % [morale, threshold]


## 胜利：显示本局击杀/击沉数量。
func set_victory(kills: int) -> void:
	_title.text = str(_copy.get("win_title", "守住了"))
	_hint.text = str(_copy.get("win_hint", ""))
	_stats_label.text = str(_copy.get("win_stat", "共击杀 %d 个敌人")) % kills


## 追加一行说明（新手保护提示等）。
func add_note(text: String) -> void:
	_hint.text = _hint.text + "\n" + text


func _on_retry_pressed() -> void:
	retry_requested.emit()


func _on_menu_pressed() -> void:
	menu_requested.emit()
