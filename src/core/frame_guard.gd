extends RefCounted
## Keeps the game smooth on slower computers. When frames keep coming late, the village is
## drawn a little less sharply, one small step at a time. If even the last step doesn't
## help, the picture wasn't what was slow, and full sharpness comes back.
## The "Sharpest" picture quality is never touched: the player asked for it.

## Each step: share of the usual pixels (per side), and the most edge smoothing allowed.
const STEPS := [
	[1.0, Viewport.MSAA_8X],
	[1.0, Viewport.MSAA_2X],
	[0.85, Viewport.MSAA_2X],
	[0.7, Viewport.MSAA_2X],
]
const SHARPEST := 2
## Frames measured before deciding, and frames ignored after a change or a start.
const SAMPLE := 90
const SETTLE := 45
## The smoothness aimed for, unless "Frame rate limit" or the screen asks for less.
const TARGET_FPS := 60.0
## Frames this many times longer than planned count as slow.
const SLOW := 1.25
## Longer frames than this (seconds) are hiccups, such as the window being dragged.
const HICCUP := 0.5

## Kept between villages, so each one doesn't have to find out again.
static var _step := 0
static var _first_average := 0.0
static var _done := false

var _last := 0
var _frames := -SETTLE
var _total := 0.0


## Call once per frame. True when the village should be laid out again.
func watch() -> bool:
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1000000.0
	_last = now
	if _done or took > HICCUP or int(Settings.get_value("display/quality")) == SHARPEST:
		return false
	if not DisplayServer.window_is_focused():
		# Computers slow windows down in the background; that says nothing about this one.
		_frames = -SETTLE
		_total = 0.0
		return false
	_frames += 1
	if _frames <= 0:
		return false
	_total += took
	if _frames < SAMPLE:
		return false
	var average := _total / _frames
	_frames = -SETTLE
	_total = 0.0
	if average < SLOW / _wanted_fps():
		return false
	if _step == 0:
		_first_average = average
	if _step < STEPS.size() - 1:
		_step += 1
		return true
	_done = true
	if average > _first_average * 0.9:
		_step = 0
		return true
	return false


## Share of the usual pixels to draw the village with.
func scale() -> float:
	return STEPS[_step][0]


## The most edge smoothing (Viewport.MSAA_*) to use.
func most_msaa() -> int:
	return STEPS[_step][1]


## Forgets what it found out; for when the player changes the picture settings.
func start_over() -> void:
	_step = 0
	_done = false
	_frames = -SETTLE
	_total = 0.0


func _wanted_fps() -> float:
	var fps := TARGET_FPS
	if Engine.max_fps > 0:
		fps = minf(fps, Engine.max_fps)
	var screen := DisplayServer.screen_get_refresh_rate()
	if screen > 0.0:
		fps = minf(fps, screen)
	return fps
