extends RefCounted
## Tegola's interface kit, "Ink & lantern": menus are pages from a sketchbook laid
## over the night village. Cards and buttons are warm paper with a wobbly ink
## border and a hard ink shadow, like a sticker; hovering or choosing one fills it
## with terracotta, the colour of a fixed tegola. Shantell Sans, sentence case.
## (The constant names are the old roof words, so every screen picks up the look.)

const InkBox = preload("res://src/ui/ink_box.gd")
const FONT_REGULAR := "res://assets/fonts/ShantellSans-Regular.ttf"
const FONT_SEMIBOLD := "res://assets/fonts/ShantellSans-SemiBold.ttf"
const FONT_EXTRABOLD := "res://assets/fonts/ShantellSans-ExtraBold.ttf"

## Paper behind menus and scrims.
const GROUND := Color("#f3ead8")
## A paper card: buttons, panels.
const SLATE := Color("#fffaf0")
## Terracotta: the accent, and the dim scrap gem.
const SLATE_LIGHT := Color("#c8674a")
## Darker paper: wells, slider grooves, empty bars.
const MORTAR := Color("#e2d3b5")
## Hover / chosen fill and progress fills.
const PATCH := Color("#c8674a")
const PATCH_LIGHT := Color("#e8957a")
## Attention (warnings): a deep lantern amber that reads on paper.
const AMBER := Color("#9a5b00")
## Keyboard and controller focus: lantern yellow between two ink lines, so it shows
## both on the night and on paper.
const FOCUS := Color("#ffcf4d")
## Main text: ink.
const MIST := Color("#1a1630")
## Secondary text.
const MIST_MUTED := Color("#4a4560")
const INK := Color("#1a1630")
## Text on a terracotta fill.
const ON_PATCH := Color("#fffaf0")
## Scraps glow purple in the game; on paper a deeper purple keeps the contrast.
const SCRAP := Color("#7a3fd1")

## Type scale (px at 1920x1080).
const SIZE_TITLE := 168
const SIZE_HEADING := 64
const SIZE_BUTTON := 40
const SIZE_BODY := 26
const SIZE_SMALL := 20
## Labels this big or bigger use the extra-bold cut.
const BOLD_FROM := 44

## Buttons stack in one straight column now (the canvas mockup); kept for callers.
const COURSE_OFFSET := 0
const BORDER := 3

## Called with "hover", "press" or "back" when a menu control wants a sound.
static var play_sound := Callable()

static var _theme: Theme = null
static var _fonts: Dictionary = {}


static func _load_font(path: String) -> Font:
	if _fonts.has(path):
		return _fonts[path]
	var f: Font = ThemeDB.fallback_font
	if ResourceLoader.exists(path):
		var ff := load(path) as FontFile
		if ff != null:
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			f = ff
	_fonts[path] = f
	return f


static func font() -> Font:
	return _load_font(FONT_REGULAR)


static func font_semibold() -> Font:
	return _load_font(FONT_SEMIBOLD)


static func font_bold() -> Font:
	return _load_font(FONT_EXTRABOLD)


## The shared theme; build once, assign to every screen's root.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var th := Theme.new()
	th.default_font = font()
	th.default_font_size = SIZE_BODY
	th.set_color("font_color", "Label", MIST)

	# Paper buttons: ink border, sticker shadow; terracotta when hovered or chosen.
	th.set_font("font", "Button", font_bold())
	th.set_stylebox("normal", "Button", paper_card(GROUND))
	th.set_stylebox("hover", "Button", paper_card(PATCH, 0, Vector2(3, 4)))
	th.set_stylebox("pressed", "Button", paper_card(PATCH, 0, Vector2(0, 1)))
	th.set_stylebox("hover_pressed", "Button", paper_card(PATCH, 0, Vector2(0, 1)))
	th.set_stylebox("disabled", "Button", paper_card(MORTAR, 0, Vector2.ZERO, MIST_MUTED))
	th.set_stylebox("focus", "Button", focus_ring())
	th.set_color("font_color", "Button", INK)
	th.set_color("font_focus_color", "Button", INK)
	th.set_color("font_outline_color", "Button", INK)
	for key in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		th.set_color(key, "Button", ON_PATCH)
	th.set_color("font_disabled_color", "Button", MIST_MUTED)

	# Quiet secondary action, set on the night: a cream outline, terracotta when hovered.
	th.set_type_variation("GhostButton", "Button")
	th.set_stylebox("normal", "GhostButton", outline_box(GROUND))
	th.set_stylebox("hover", "GhostButton", outline_box(PATCH_LIGHT))
	th.set_stylebox("pressed", "GhostButton", outline_box(PATCH_LIGHT))
	th.set_stylebox("hover_pressed", "GhostButton", outline_box(PATCH_LIGHT))
	th.set_color("font_color", "GhostButton", GROUND)
	for key in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(key, "GhostButton", PATCH_LIGHT)

	# Fields: dropdowns and key bindings are paper wells with an ink rim.
	for type in ["OptionButton", "FieldButton"]:
		if type == "FieldButton":
			th.set_type_variation("FieldButton", "Button")
		th.set_font("font", type, font())
		th.set_stylebox("normal", type, field_box(SLATE, MIST_MUTED))
		th.set_stylebox("hover", type, field_box(SLATE, PATCH))
		th.set_stylebox("pressed", type, field_box(MORTAR, PATCH))
		th.set_stylebox("hover_pressed", type, field_box(MORTAR, PATCH))
		th.set_stylebox("disabled", type, field_box(MORTAR, MORTAR))
		th.set_stylebox("focus", type, focus_ring())
		th.set_color("font_color", type, INK)
		for key in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			th.set_color(key, type, INK)
		th.set_color("font_disabled_color", type, MIST_MUTED)
	th.set_stylebox("panel", "PopupMenu", field_box(SLATE, INK))
	var item_hover := StyleBoxFlat.new()
	item_hover.bg_color = PATCH
	item_hover.set_corner_radius_all(6)
	th.set_stylebox("hover", "PopupMenu", item_hover)
	th.set_font("font", "PopupMenu", font())
	th.set_color("font_color", "PopupMenu", INK)
	th.set_color("font_hover_color", "PopupMenu", ON_PATCH)
	th.set_font_size("font_size", "PopupMenu", SIZE_BODY)

	# Sliders: a paper groove filled with terracotta, an ink-rimmed peg.
	th.set_stylebox("slider", "HSlider", _groove(MORTAR))
	th.set_stylebox("grabber_area", "HSlider", _groove(PATCH))
	th.set_stylebox("grabber_area_highlight", "HSlider", _groove(PATCH_LIGHT))
	th.set_icon("grabber", "HSlider", _peg(SLATE))
	th.set_icon("grabber_highlight", "HSlider", _peg(PATCH_LIGHT))

	# Check boxes and toggles keep Godot's icons, inked.
	for type in ["CheckBox", "CheckButton"]:
		th.set_font("font", type, font())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			th.set_color(key, type, INK)

	# Panels: a paper card with a hand-drawn rim. Scrollbars: ink on paper.
	var panel := paper_card(Color(SLATE, 0.96), 0, Vector2(4, 6))
	panel.set_content_margin_all(28)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("scroll", "VScrollBar", _bar(MORTAR))
	th.set_stylebox("grabber", "VScrollBar", _bar(MIST_MUTED))
	th.set_stylebox("grabber_highlight", "VScrollBar", _bar(PATCH))
	th.set_stylebox("grabber_pressed", "VScrollBar", _bar(PATCH))
	_theme = th
	return th


## A paper card: fill, a wavering ink border, and a hard ink shadow offset below-right.
## `nudge` adds left padding (hover pushes the text in a little).
static func paper_card(fill: Color, nudge: int = 0, shadow := Vector2(5, 7), border: Color = INK) -> StyleBox:
	var sb = InkBox.make(fill, border, BORDER, 16.0, shadow)
	sb.content_margin_left = 44 + nudge
	sb.content_margin_right = 44
	sb.content_margin_top = 12
	sb.content_margin_bottom = 16
	return sb


static func field_box(bg: Color, border: Color) -> StyleBox:
	var sb = InkBox.make(bg, border, BORDER, 9.0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	return sb


static func outline_box(border: Color) -> StyleBox:
	var sb := field_box(Color(INK, 0.35), border)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	return sb


## Focus: a loose lantern-yellow ring drawn around the control.
static func focus_ring() -> StyleBox:
	var sb = InkBox.make(Color(0, 0, 0, 0), FOCUS, 5.0, 20.0)
	sb.grow = 8.0
	sb.under = 5.0
	sb.stray = 2.2
	return sb


static func label(text: String, size: int = SIZE_BODY, color: Color = MIST) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if size >= BOLD_FROM:
		l.add_theme_font_override("font", font_bold())
	return l


## A menu button: left-aligned text, at least `width` wide. It tilts one degree
## while hovered or focused, like a card nudged on the table.
static func tile_button(text: String, width: float = 280.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, 0)
	b.add_theme_font_size_override("font_size", SIZE_BUTTON)
	b.mouse_entered.connect(_tilt.bind(b, true))
	b.mouse_exited.connect(_tilt.bind(b, false))
	b.focus_entered.connect(_tilt.bind(b, true))
	b.focus_exited.connect(_tilt.bind(b, false))
	add_sounds(b)
	return b


static func _tilt(b: Button, on: bool) -> void:
	b.pivot_offset = b.size / 2.0
	var angle := -1.2 if on else 0.0
	if Settings.get_value("access/reduce_motion") or not b.is_inside_tree():
		b.rotation_degrees = angle
		return
	var tw := b.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "rotation_degrees", angle, 0.18)
	tw.tween_property(b, "scale", Vector2.ONE * (1.03 if on else 1.0), 0.18)


## Gives a menu control its small sounds.
static func add_sounds(b: BaseButton) -> void:
	b.focus_entered.connect(sound.bind("hover"))
	b.mouse_entered.connect(sound.bind("hover"))
	b.pressed.connect(sound.bind("press"))


static func sound(which: String) -> void:
	if play_sound.is_valid():
		play_sound.call(which)


## Fades and lifts the children of `box` in, one after another, when a screen opens.
static func deal_in(box: Control, delay: float = 0.0) -> void:
	if Settings.get_value("access/reduce_motion"):
		return
	var k := 0
	for child in box.get_children():
		if not child is Control:
			continue
		child.modulate.a = 0.0
		var tw := child.create_tween()
		tw.tween_interval(delay + k * 0.05)
		tw.tween_property(child, "modulate:a", 1.0, 0.18)
		k += 1


## Big type set straight on the night: cream letters with a hard ink shadow.
static func night_title(text: String, size: int) -> Label:
	var l := label(text, size, GROUND)
	l.add_theme_color_override("font_shadow_color", INK)
	var off := maxi(3, int(size / 28.0))
	l.add_theme_constant_override("shadow_offset_x", off)
	l.add_theme_constant_override("shadow_offset_y", off + 1)
	return l


## Wraps `control` with a left offset; alternate 0 and COURSE_OFFSET to lay courses.
static func course(control: Control, offset: int) -> MarginContainer:
	var m := MarginContainer.new()
	# Keep the button at its own width instead of stretching across the column.
	m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	m.add_theme_constant_override("margin_left", offset)
	m.add_child(control)
	return m


## A full-height sheet of paper behind left-aligned text, fading out to the right.
## It holds `strength` across the first `solid` fraction of its width (where the
## text column sits), then fades to nothing at `reach` of the screen width.
static func left_scrim(strength: float = 0.94, reach: float = 0.62, solid: float = 0.6, color: Color = GROUND) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(color, strength), Color(color, strength), Color(color, 0.0)])
	g.offsets = PackedFloat32Array([0.0, solid, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 256
	tex.height = 4
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_top = 0.0
	r.anchor_right = reach
	r.anchor_bottom = 1.0
	r.offset_left = 0.0
	r.offset_top = 0.0
	r.offset_right = 0.0
	r.offset_bottom = 0.0
	return r


static func _groove(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.anti_aliasing = true
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## A vertical scrollbar part, 12 px wide (a zero-margin box would make it invisible).
static func _bar(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	return sb


## The slider peg: a rounded paper tab with an ink rim, drawn smooth.
static func _peg(color: Color) -> ImageTexture:
	var w := 22
	var h := 34
	var r := 8.0
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			# Signed distance to a rounded rectangle, for a soft (antialiased) edge.
			var px := absf(x + 0.5 - w / 2.0) - (w / 2.0 - r)
			var py := absf(y + 0.5 - h / 2.0) - (h / 2.0 - r)
			var outside := Vector2(maxf(px, 0.0), maxf(py, 0.0)).length() + minf(maxf(px, py), 0.0) - r
			var a := clampf(0.5 - outside, 0.0, 1.0)
			if a <= 0.0:
				continue
			var c := INK if outside > -3.0 else color
			img.set_pixel(x, y, Color(c, a))
	return ImageTexture.create_from_image(img)
