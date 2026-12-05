extends Control


func _ready() -> void:
	# 已有阅读记录时先回菜单，避免新序章的自动存档覆盖上次阅读位置。
	if VN.can_continue():
		get_tree().change_scene_to_file.call_deferred(VN.TITLE_SCENE)
		return
	Music.play("story")
	await get_tree().process_frame
	if await VN.play_campaign_chapter("ch0"):
		get_tree().change_scene_to_file(Progress.level_scene(Progress.unlocked))
