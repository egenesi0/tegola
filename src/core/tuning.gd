extends Resource
## Every gameplay number in Tegola. The values used in game live in
## res://assets/data/tuning.tres — edit them there (or in the Inspector), not in code.

@export_group("Wrench")
## Seconds between two taps on robots or crates.
@export var swing_cooldown: float = 0.18
## How close (in game-view pixels, at the default zoom) the pointer must be to a robot.
@export var robot_pick_radius: float = 16.0
## How close the pointer must be to a broken roof or its marker.
@export var hole_pick_radius: float = 13.0
## How close the pointer must be to a crate.
@export var crate_pick_radius: float = 12.0

@export_group("Scraps")
## Scraps at the start of every game (scraps reset every level).
@export var start_scraps: int = 0
## Scraps one repair uses up.
@export var fix_cost: int = 3
## Seconds the button must be held on a broken roof to repair it.
@export var fix_hold_seconds: float = 1.2
## How close the pointer must pass to a scrap to pick it up.
@export var scrap_pickup_radius: float = 14.0
## The controller's sweep is this many times wider: a stick is less exact than a mouse.
@export var pad_sweep: float = 1.8

@export_group("Broken roofs")
## Robots stop prying once this many roofs are broken.
@export var max_holes: int = 10
## Broken roofs already there when the game starts.
@export var start_holes: int = 5
## Extra broken roofs for every village already put to sleep since the game was opened.
@export var holes_per_night: int = 1
## Never more broken roofs than this at the start of a night.
@export var most_start_holes: int = 9
## Seconds a fresh patch takes to fade back to the roof colour.
@export var patch_fade_seconds: float = 40.0

@export_group("Robots")
## Per robot kind: 0 Scuttler (small), 1 Pryer (regular), 2 Bruiser (big).
## Hits needed to pop each kind.
@export var robot_hp: PackedInt32Array = PackedInt32Array([1, 2, 4])
## Scraps each kind drops when popped (tougher robots drop more).
@export var robot_scraps: PackedInt32Array = PackedInt32Array([2, 4, 8])
## Walking speed of each kind.
@export var robot_speed: PackedFloat32Array = PackedFloat32Array([1.5, 1.1, 0.75])
## How likely each kind is to drop in.
@export var robot_weights: PackedFloat32Array = PackedFloat32Array([0.45, 0.4, 0.15])
## Never more robots than this at once.
@export var max_robots: int = 5
## Robots already on the roofs when the game starts.
@export var start_robots: int = 3
## Chance that a robot pries up a slate when it stops walking.
@export var pry_chance: float = 0.45
## Seconds a robot needs to pry a slate loose.
@export var pry_seconds: float = 2.8
## Shortest wait between two robot drops.
@export var spawn_interval_min: float = 10.0
## Longest wait between two robot drops.
@export var spawn_interval_max: float = 16.0
## Seconds before the first extra robot drops in.
@export var first_spawn_delay: float = 6.0
## Push speed a bonk gives a robot (enough to knock it off an edge).
@export var knockback: float = 6.0

@export_group("Crates")
## Taps needed to smash a crate.
@export var crate_hits: int = 2
## Scraps a smashed crate drops.
@export var crate_scraps: int = 2
## Seconds before a smashed crate is back.
@export var crate_respawn_seconds: float = 40.0

@export_group("Village")
## Distance between the centres of neighbouring cottages.
@export var grid_spacing: float = 8.6
## Smallest cottage footprint side.
@export var house_size_min: float = 6.2
## Largest cottage footprint side.
@export var house_size_max: float = 7.0
## Lowest cottage wall height.
@export var house_height_min: float = 3.0
## Extra random wall height per cottage.
@export var house_height_variation: float = 0.8
## Radius of the floating island.
@export var island_radius: float = 19.0

@export_group("Camera")
## Zoom steps in game-view pixels per world unit; the mouse wheel moves between them.
@export var zoom_levels: PackedFloat32Array = PackedFloat32Array([9.0, 11.0, 13.0, 16.0, 20.0])
## Index into zoom_levels used at the start.
@export var default_zoom: int = 2
## How quickly the zoom settles (larger is snappier).
@export var zoom_ease: float = 9.0
## Camera speed (units per second) at the lowest and highest "Camera speed" setting.
@export var pan_speed_min: float = 4.0
@export var pan_speed_max: float = 16.0
## Speed of the wrench on a controller (px per second at 1080p) at the lowest and
## highest "Wrench speed" setting.
@export var pad_speed_min: float = 500.0
@export var pad_speed_max: float = 1700.0
## Distance from the window edge (px at 1080p) that starts edge scrolling.
@export var edge_scroll_margin: float = 12.0
## How far from the island centre the camera may wander.
@export var camera_bounds: float = 13.0
## How quickly the camera catches up with its target (smaller is snappier).
@export var follow_sharpness: float = 0.004
