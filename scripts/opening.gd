extends Control

## 游戏开场：只播《桥洞里有明天》序章（素材站图片 + 台词），播完直接进第一关。
## 点击 / 空格翻页，Esc 跳过。

const CUTSCENE_SCENE := preload("res://scenes/cutscene.tscn")


func _ready() -> void:
	Music.play("story")
	_play_prologue()


func _play_prologue() -> void:
	# 等一帧，避免 _ready 阶段父节点还在 setup 子节点
	await get_tree().process_frame
	var layer := CanvasLayer.new()
	layer.layer = 122
	add_child(layer)
	var card = CUTSCENE_SCENE.instantiate()
	layer.add_child(card)
	card.play("ch0")
	await card.finished
	layer.queue_free()
	# 从存档记录的那一关接着打
	get_tree().change_scene_to_file(Progress.level_scene(Progress.unlocked))
