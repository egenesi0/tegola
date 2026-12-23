extends RefCounted
## The guide for a player's first night: one small paper note at a time, each saying the
## next thing to do and which button does it. It watches the game and never blocks it, so
## someone who already knows what to do just plays on.

const LAST_NOTE_SECONDS := 7.0

var _game
var _hud
var _step := -1
var _left := LAST_NOTE_SECONDS
var _done := false


func _init(game, hud) -> void:
	_game = game
	_hud = hud


## Call every frame while playing.
func update(delta: float) -> void:
	if _done:
		return
	var step := _current()
	if step != _step:
		_step = step
		_show()
	if step == 3:
		_left -= delta
		if _left <= 0.0:
			finish()


## Puts the notes away for good once a roof has been fixed.
func finish() -> void:
	if _done:
		return
	_done = true
	_hud.hide_guide()
	if _game.fixed_count > 0:
		Progress.learned()


func _current() -> int:
	if _game.fixed_count > 0:
		return 3
	if _game.scraps >= _game.tuning.fix_cost:
		return 2
	return 1 if not _game.scrap_bits.is_empty() else 0


func _show() -> void:
	match _step:
		0:
			_hud.show_guide("fix", "Bonk a robot, or smash a crate")
		1:
			_hud.show_guide("aim", "Sweep the wrench over the purple scraps")
		2:
			var how := "Tap" if Settings.get_value("access/tap_to_fix") else "Hold"
			_hud.show_guide("fix", "%s on a broken roof to fix it" % how)
		3:
			_hud.show_guide("look", "Look around, and fix every roof so the village can sleep")
