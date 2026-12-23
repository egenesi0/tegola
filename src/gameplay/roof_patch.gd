extends Node3D
## Fresh tegole over a repaired hole: four tiles drop into place one after another,
## bright mint at first, then slowly take the colour of the rest of the roof.

## The patch has blended in; the roof spot under it can be used again.
signal settled

const PixelArt = preload("res://src/world/pixel_art.gd")
const Look = preload("res://src/world/look.gd")
const FRESH := Color("#a6f0d8")


## Add it to the tree first, then call setup(). `fade_seconds` is how long it stays bright.
func setup(at: Vector3, fade_seconds: float) -> void:
	position = at
	var still: bool = Settings.get_value("access/reduce_motion")
	var mat := PixelArt.toon_unique(FRESH)
	var k := 0
	for spot in [Vector2(-0.31, -0.31), Vector2(0.31, -0.31), Vector2(-0.31, 0.31), Vector2(0.31, 0.31)]:
		var tile := PixelArt.box(Vector3(0.62, 0.09, 0.68), mat, Vector3(spot.x, 0.06, spot.y), 0.04)
		# Each row leans on the one below it, like real tiles.
		tile.rotation = Vector3(0.09, randf_range(-0.07, 0.07), 0.0)
		add_child(tile)
		if not still:
			var rest := tile.position
			tile.position = rest + Vector3(0, 1.1, 0)
			tile.scale = Vector3.ONE * 0.01
			var tw := tile.create_tween()
			tw.tween_interval(k * 0.07)
			tw.tween_property(tile, "scale", Vector3.ONE, 0.08)
			tw.parallel().tween_property(tile, "position", rest, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		k += 1
	var fade := create_tween()
	fade.tween_interval(fade_seconds * 0.2)
	fade.tween_property(mat, "shader_parameter/tint", Look.c("slate_top"), fade_seconds * 0.8)
	fade.tween_callback(settled.emit)
