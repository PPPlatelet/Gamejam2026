extends Node

## 战斗音效（开炮 / 火矢离弦 / 弓弦）。
##
##   Sfx.play("cannon")                 炮船、火炮兵开炮
##   Sfx.play("rocket", -2.0)           火箭船、火箭兵放火矢（多叠一个音量偏移）
##   Sfx.play("bow", -4.0)              敌方弓箭手
##   Sfx.play("enemy_cannon", -2.0)     敌方炸弹船抛弹
##
## 素材在 audio/sfx/，每个音效 2~3 个变体，播放时随机取一个并轻微改音高，
## 避免同一门炮连着开火听起来像复读。同一声部有最小间隔，同时响的太多就丢掉新的那一次。

const LIB := {
	"cannon": [
		"res://audio/sfx/cannon_1.wav",
		"res://audio/sfx/cannon_2.wav",
		"res://audio/sfx/cannon_3.wav",
	],
	"rocket": [
		"res://audio/sfx/rocket_1.wav",
		"res://audio/sfx/rocket_2.wav",
		"res://audio/sfx/rocket_3.wav",
	],
	"bow": [
		"res://audio/sfx/bow_1.wav",
		"res://audio/sfx/bow_2.wav",
	],
	"enemy_cannon": [
		"res://audio/sfx/enemy_cannon_1.wav",
		"res://audio/sfx/enemy_cannon_2.wav",
	],
}

## 各声部基准音量：炮声压得低但能量在低频，弓弦反而更“扎耳朵”。
## 敌方的炮/箭再低一档：能听见方位，但不抢自己开火的声音。
const VOLUME := {"cannon": -1.0, "rocket": -8.0, "bow": -9.0, "enemy_cannon": -7.0}
## 音高随机范围。
const PITCH := {
	"cannon": Vector2(0.92, 1.05),
	"rocket": Vector2(0.95, 1.07),
	"bow": Vector2(0.95, 1.08),
	"enemy_cannon": Vector2(0.93, 1.04),
}
## 同一声部两次播放的最小间隔（秒），防止一瞬间叠成噪音墙。
const MIN_GAP := {"cannon": 0.04, "rocket": 0.035, "bow": 0.035, "enemy_cannon": 0.05}
const MAX_VOICES := 14
## 走独立的 SFX 总线，Master 上挂了限幅器，多门炮一起响也不会削顶爆音。
const BUS := "SFX"

var _players: Array[AudioStreamPlayer] = []
var _streams := {}
var _last_at := {}
var _cursor := 0
var _muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in MAX_VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
		add_child(player)
		_players.append(player)


## 播放一个音效。offset_db 用来区分“自己的炮”和“远处的炮”。
func play(kind: String, offset_db := 0.0) -> void:
	if _muted or AudioServer.get_driver_name() == "Dummy":
		return
	var variants := _variants(kind)
	if variants.is_empty():
		return
	var now := float(Time.get_ticks_msec()) * 0.001
	var gap: float = MIN_GAP.get(kind, 0.03)
	if now - float(_last_at.get(kind, -999.0)) < gap:
		return
	var player := _take_player()
	if player == null:
		return
	_last_at[kind] = now

	var stream: AudioStream = variants[randi() % variants.size()]
	var pitch_range: Vector2 = PITCH.get(kind, Vector2(0.97, 1.03))
	player.stream = stream
	player.pitch_scale = randf_range(pitch_range.x, pitch_range.y)
	player.volume_db = float(VOLUME.get(kind, -6.0)) + offset_db + randf_range(-1.5, 1.0)
	player.play()


func stop_all() -> void:
	for player in _players:
		player.stop()
	_last_at.clear()


func set_muted(value: bool) -> void:
	_muted = value
	if value:
		stop_all()


func _variants(kind: String) -> Array:
	if _streams.has(kind):
		return _streams[kind]
	var loaded: Array = []
	for path in LIB.get(kind, []):
		if not ResourceLoader.exists(path):
			continue
		var stream := load(path) as AudioStream
		if stream != null:
			loaded.append(stream)
	_streams[kind] = loaded
	return loaded


## 找一个空闲播放器；全在放就丢掉这一次（比截断别人正在放的炮声自然）。
func _take_player() -> AudioStreamPlayer:
	for i in _players.size():
		var idx := (_cursor + i) % _players.size()
		if not _players[idx].playing:
			_cursor = (idx + 1) % _players.size()
			return _players[idx]
	return null
