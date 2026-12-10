extends Sprite2D

# Each leg follows the painted road in map coordinates, from shop to home to picnic.
const STOPS := {"shop": 0, "search": 1, "catio": 2}
const PORTRAIT_ROAD := [
	[Vector2(161, 313), Vector2(178, 353), Vector2(193, 409), Vector2(215, 439), Vector2(262, 463), Vector2(292, 469), Vector2(339, 470)],
	[Vector2(339, 470), Vector2(345, 479), Vector2(329, 503), Vector2(280, 534), Vector2(212, 556), Vector2(181, 586), Vector2(161, 620), Vector2(155, 650)]
]
const LANDSCAPE_ROAD := [
	[Vector2(300, 397), Vector2(343, 396), Vector2(394, 382), Vector2(431, 388), Vector2(505, 410), Vector2(572, 414), Vector2(640, 408)],
	[Vector2(640, 408), Vector2(691, 399), Vector2(738, 381), Vector2(777, 381), Vector2(859, 398), Vector2(939, 401), Vector2(980, 398)]
]
const WALK_FRAMES := [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 2)]
var legs: Array[Curve2D] = []
var road_position := 0.0
var direction := 0
var map_origin := Vector2.ZERO

func _ready() -> void:
	texture = preload("res://assets/characters/murchik.png")
	hframes = 8
	vframes = 8
	offset = Vector2(0, -13)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 11

func layout(landscape: bool, origin: Vector2, map_scale: float) -> void:
	legs.clear()
	var road := LANDSCAPE_ROAD if landscape else PORTRAIT_ROAD
	for points: Array in road:
		var curve := Curve2D.new()
		for point: Vector2 in points:
			curve.add_point(point)
		legs.append(curve)
	map_origin = origin
	scale = Vector2.ONE * map_scale
	_update_pose(road_position)

func walk_to(key: String) -> void:
	var destination := int(STOPS[key])
	direction = signi(destination - roundi(road_position))
	if direction == 0:
		return
	var walk := create_tween()
	for stop in range(roundi(road_position), destination, direction):
		var next := stop + direction
		var duration := legs[mini(stop, next)].get_baked_length() / 155.0
		walk.tween_method(_update_pose, float(stop), float(next), duration)
	await walk.finished
	direction = 0
	_update_pose(float(destination))

func _update_pose(progress: float) -> void:
	road_position = progress
	var index := mini(floori(progress), legs.size() - 1)
	var curve := legs[index]
	var distance := (progress - index) * curve.get_baked_length()
	var feet := curve.sample_baked(distance)
	var stride := distance / 11.0
	if direction != 0:
		var tangent := curve.sample_baked(distance + 1) - curve.sample_baked(distance - 1)
		flip_h = tangent.x * direction < 0
		frame_coords = WALK_FRAMES[floori(stride) % WALK_FRAMES.size()]
		feet.y -= absf(sin(stride * PI)) * 1.5
	else:
		flip_h = false
		frame_coords = Vector2i.ZERO
	position = map_origin + feet.round() * scale
