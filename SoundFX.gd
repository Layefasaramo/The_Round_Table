extends Node

const SOUND_PATHS := {
	"deal": "res://assets/sound/whoosh.mp3",
	"correct": "res://assets/sound/correct answer.mp3",
	"wrong": "res://assets/sound/wrong anser.mp3",
	"countdown_10": "res://assets/sound/countdown 10sec.mp3",
	"bgm": "res://assets/sound/partygamethemesong-sound.mp3"
}

var muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _streams: Dictionary = {}
var _bgm_player: AudioStreamPlayer

func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -10.0
	add_child(_bgm_player)

	_load_sounds()

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if muted:
		stop_bgm()
		stop_all_sfx()

func toggle_mute() -> bool:
	set_muted(not muted)
	return muted

func play(cue_name: String, pitch_jitter: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or muted or _players.is_empty():
		return
	var stream: AudioStream = _streams.get(cue_name, null)
	if stream == null:
		push_warning("SoundFX missing stream for cue: %s" % cue_name)
		return

	var player: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()

func play_bgm() -> void:
	if DisplayServer.get_name() == "headless" or muted or _bgm_player == null:
		return
	var bgm_stream: AudioStream = _streams.get("bgm", null)
	if bgm_stream == null:
		return
	if bgm_stream is AudioStreamMP3:
		(bgm_stream as AudioStreamMP3).loop = true
	elif bgm_stream is AudioStreamOggVorbis:
		(bgm_stream as AudioStreamOggVorbis).loop = true
	if _bgm_player.stream != bgm_stream:
		_bgm_player.stream = bgm_stream
	if not _bgm_player.playing:
		_bgm_player.play()

func stop_bgm() -> void:
	if _bgm_player != null and _bgm_player.playing:
		_bgm_player.stop()

func stop_all_sfx() -> void:
	for p in _players:
		if p.playing:
			p.stop()

func _load_sounds() -> void:
	_streams.clear()
	for cue_name in SOUND_PATHS:
		var path: String = str(SOUND_PATHS[cue_name])
		if ResourceLoader.exists(path):
			var loaded := load(path) as AudioStream
			if loaded != null:
				_streams[cue_name] = loaded
			else:
				push_warning("SoundFX failed to load audio stream: %s" % path)
		else:
			push_warning("SoundFX audio file not found: %s" % path)
