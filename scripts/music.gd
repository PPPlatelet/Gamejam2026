extends Node

## 全局 BGM：两个播放器交叉淡入淡出，切场景不打断音乐。
##
##   Music.play("menu")   主菜单 · 山河静好
##   Music.play("l1")     第一关 · 铁蹄南下
##   Music.play("l2")     第二关 · 孤城不夜
##   Music.play("l3")     第三关 · 旌旗北望
##   Music.play("story")  过场叙事 · 旧事如烟（不循环）
##   Music.stop()         淡出

const TRACKS := {
	"menu": "res://audio/bgm/menu.mp3",
	"l1": "res://audio/bgm/l1.mp3",
	"l2": "res://audio/bgm/l2.mp3",
	"l3": "res://audio/bgm/l3.mp3",
	"story": "res://audio/bgm/story.mp3",
}
const LOOPED := {"menu": true, "l1": true, "l2": true, "l3": true, "story": false}
const FADE := 1.6
const TARGET_DB := -10.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _current := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)


func play(key: String) -> void:
	if key == _current:
		return
	var path := str(TRACKS.get(key, ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = bool(LOOPED.get(key, true))
	_current = key
	_active = 1 - _active
	var incoming: AudioStreamPlayer = _players[_active]
	var outgoing: AudioStreamPlayer = _players[1 - _active]
	incoming.stream = stream
	incoming.volume_db = -80.0
	if AudioServer.get_driver_name() != "Dummy":
		incoming.play()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(incoming, "volume_db", TARGET_DB, FADE)
	_tween.tween_property(outgoing, "volume_db", -80.0, FADE)
	_tween.chain().tween_callback(outgoing.stop)


func stop() -> void:
	if _current == "":
		return
	_current = ""
	var player: AudioStreamPlayer = _players[_active]
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(player, "volume_db", -80.0, FADE)
	_tween.tween_callback(player.stop)


func current_key() -> String:
	return _current
