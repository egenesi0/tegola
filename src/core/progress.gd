extends Node
## What the player has done so far (autoload "Progress"), saved to user://progress.cfg,
## and what the next night should be. There is nothing to lose here: it only counts up.

## Where it is saved; the tests point it somewhere else.
var path := "user://progress.cfg"

## Totals over every night: "nights", "roofs", "robots", "scraps".
var totals := {"nights": 0, "roofs": 0, "robots": 0, "scraps": 0}
## How many times each village was put to sleep, by its name in Dressing.VARIANTS.
var villages := {}
## True once the player has bonked, swept and fixed: no more first-night hints.
var knows_how := false
## Nights finished since the game was opened; a few more roofs break each time.
var streak := 0
## Set when moving on to the next village: skip the title and start there.
var go_straight_in := false
## The village to show next ("" to choose as usual).
var next_village := ""


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for key in totals:
		totals[key] = int(cfg.get_value("totals", key, 0))
	if cfg.has_section("villages"):
		for key in cfg.get_section_keys("villages"):
			villages[key] = int(cfg.get_value("villages", key))
	knows_how = bool(cfg.get_value("player", "knows_how", false))


func learned() -> void:
	knows_how = true
	save()


## One village asleep: adds this night's counts to the totals.
func finish_night(village: String, roofs: int, robots: int, scraps: int) -> void:
	totals["nights"] += 1
	totals["roofs"] += roofs
	totals["robots"] += robots
	totals["scraps"] += scraps
	villages[village] = int(villages.get(village, 0)) + 1
	streak += 1
	save()


## The village to visit after `current`: the ones seen least come first, in order.
func village_after(current: String, all: Array) -> String:
	var best := current
	var fewest := INF
	var start := all.find(current)
	for k in range(1, all.size()):
		var candidate: String = all[(start + k) % all.size()]
		var seen := int(villages.get(candidate, 0))
		if seen < fewest:
			fewest = seen
			best = candidate
	return best


func save() -> void:
	var cfg := ConfigFile.new()
	for key in totals:
		cfg.set_value("totals", key, totals[key])
	for key in villages:
		cfg.set_value("villages", key, villages[key])
	cfg.set_value("player", "knows_how", knows_how)
	cfg.save(path)
