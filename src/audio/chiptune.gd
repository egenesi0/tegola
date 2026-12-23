extends Node
## Tegola's sound: a music-box lullaby, crickets and a breath of wind, and the small
## noises of wrenches, robots and tiles. Every file is made by tools/audio/make_audio.py.

const EFFECTS := ["tok", "bonk", "pop", "crack", "whoosh", "scrap", "chime", "fanfare", "hover", "press", "back"]
## Sounds that come often vary a little, so they don't grate.
const VARIED := ["tok", "bonk", "pop", "crack", "whoosh"]
## Steps of A minor pentatonic, in semitones: a run of scraps climbs it.
const LADDER := [0, 3, 5, 7, 10, 12, 15, 17, 19, 22, 24]
const FADE_IN_SECONDS := 3.0
## The lullaby goes on from here when the next village loads.
static var _music_at := 0.0

## The music starts when this becomes true.
var active := false:
	set(on):
		active = on
		_start_music()

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _air: AudioStreamPlayer
var _low_pass: AudioEffectLowPassFilter
var _muffle_tween: Tween


func _ready() -> void:
	# Menus make sounds too, and the lullaby plays on behind the pause menu.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for effect in EFFECTS:
		_streams[effect] = load("res://assets/audio/%s.wav" % effect)
	for i in 10:
		_players.append(_player(0.0, &"Effects"))
	_music = _player(-7.0, &"Music")
	_music.stream = _looped("res://assets/audio/lullaby.ogg")
	_air = _player(-9.0, &"Effects")
	_air.stream = _looped("res://assets/audio/night_air.ogg")
	_low_pass = _music_filter()
	_low_pass.cutoff_hz = 20500.0


func _exit_tree() -> void:
	_music_at = _music.get_playback_position()


## Plays a sound effect by name (see EFFECTS), at `pitch` times its own pitch.
func play(effect: String, pitch: float = 1.0) -> void:
	if not _streams.has(effect):
		return
	var free_player: AudioStreamPlayer = _players[0]
	for p in _players:
		if not p.playing:
			free_player = p
			break
	free_player.stream = _streams[effect]
	free_player.pitch_scale = pitch * (randf_range(0.94, 1.07) if VARIED.has(effect) else 1.0)
	free_player.play()


## The pitch of the `n`th note in a rising run (0 is the first).
func step_up(n: int) -> float:
	return pow(2.0, float(LADDER[mini(n, LADDER.size() - 1)]) / 12.0)


## Makes the lullaby sound as if it came from the next room (the pause menu).
func muffle(on: bool) -> void:
	if _muffle_tween:
		_muffle_tween.kill()
	_muffle_tween = create_tween()
	_muffle_tween.tween_property(_low_pass, "cutoff_hz", 700.0 if on else 20500.0, 0.35).set_trans(Tween.TRANS_EXPO)


func _start_music() -> void:
	if not active or _music.playing:
		return
	_music.play(_music_at)
	_air.play()
	for p in [_music, _air]:
		var loud: float = p.volume_db
		p.volume_db = -40.0
		create_tween().tween_property(p, "volume_db", loud, FADE_IN_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _looped(path: String) -> AudioStream:
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	return stream


func _player(volume_db: float, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = volume_db
	p.bus = bus
	add_child(p)
	return p


## The low-pass filter on the Music bus; made once, kept from village to village.
func _music_filter() -> AudioEffectLowPassFilter:
	var bus := AudioServer.get_bus_index(&"Music")
	for k in AudioServer.get_bus_effect_count(bus):
		var there := AudioServer.get_bus_effect(bus, k) as AudioEffectLowPassFilter
		if there != null:
			return there
	var filter := AudioEffectLowPassFilter.new()
	AudioServer.add_bus_effect(bus, filter)
	return filter
