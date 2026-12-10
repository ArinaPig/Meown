extends Area2D

signal steered
signal bonus_used(message: String)
var shield_seconds := 0.0
var speed_seconds := 0.0
@export var markings := 0
@export var is_player := true
@export var kitten_name := "Мурчик"
@export var body_color := Color("#F29A62")

var mass := 20.0
var base_speed := 250.0
var move_direction := Vector2.RIGHT
var can_move := true
var bot_target := Vector2.ZERO
var think_timer := 0.0
var hit_boundary := false
var is_eaten := false
var spawn_protection_timer := 2.5

const ARENA_LIMIT := 1000.0
const OUTLINE := Color("#65372F")
const CREAM := Color("#FFF0D8")
const PINK := Color("#F2A5B5")
const PIXEL := 2
const START_MASS := 20.0
const MIN_CAT_SCALE := 0.65
const MAX_CAT_SCALE := 12.0
const EAT_MASS_RATIO := 1.2

func _ready() -> void:
	add_to_group("cats")
	$NameAnchor/NameLabel.text = kitten_name
	area_entered.connect(_on_area_entered)
	_set_cat_scale(_scale_for_mass(mass))
	if not is_player:
		bot_target = global_position + Vector2(randf_range(-400, 400), randf_range(-400, 400))
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = _make_cat_texture()
	add_child(sprite)
	set_process_input(is_player)

func _make_cat_texture() -> Texture2D:
	# Keep the 32x32 avatar centered on the Area2D origin so it grows evenly.
	var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	# 32x32 pixel-art avatar: round Agar.io blob with tiny cat ears.
	var fur := body_color
	var light := fur.lightened(0.30)
		# Ears and outer circular silhouette, built from crisp 2px blocks.
	var rows := [
		[10, 12], [6, 20], [4, 24], [2, 28],
		[0, 32], [0, 32], [0, 32], [0, 32],
		[2, 28], [4, 24], [6, 20], [10, 12]
	]
	for row in range(rows.size()):
		var y: int = row * PIXEL + 4
		var x: int = int(rows[row][0])
		var width: int = int(rows[row][1])
		image.fill_rect(Rect2i(x, y, width, PIXEL), OUTLINE)
	# Pixel ears on top of the round body.
	image.fill_rect(Rect2i(4, 2, 8, 4), OUTLINE)
	image.fill_rect(Rect2i(20, 2, 8, 4), OUTLINE)
	image.fill_rect(Rect2i(6, 4, 4, 4), fur)
	image.fill_rect(Rect2i(22, 4, 4, 4), fur)
	image.fill_rect(Rect2i(8, 6, 2, 2), PINK)
	image.fill_rect(Rect2i(22, 6, 2, 2), PINK)
	# Main body fill: inset rows make a rounded blob, not a square head.
	var fill_rows := [
		[8, 16], [4, 24], [2, 28], [2, 28],
		[2, 28], [4, 24], [6, 20], [8, 16]
	]
	for row in range(fill_rows.size()):
		image.fill_rect(Rect2i(fill_rows[row][0], 8 + row * 2, fill_rows[row][1], 2), fur)
	# Cream muzzle and forehead patch.
	image.fill_rect(Rect2i(10, 12, 12, 8), light)
	image.fill_rect(Rect2i(12, 20, 8, 4), light)
	image.fill_rect(Rect2i(14, 10, 4, 4), light)
	if markings & 1:
		image.fill_rect(Rect2i(4, 10, 6, 4), light)
	if markings & 2:
		image.fill_rect(Rect2i(20, 2, 6, 4), OUTLINE)
	if markings & 4:
		image.fill_rect(Rect2i(10, 24, 10, 2), CREAM)
	# Face: eyes, nose, smile and blush.
	image.fill_rect(Rect2i(9, 15, 3, 4), OUTLINE)
	image.fill_rect(Rect2i(20, 15, 3, 4), OUTLINE)
	image.fill_rect(Rect2i(10, 15, 1, 1), CREAM)
	image.fill_rect(Rect2i(21, 15, 1, 1), CREAM)
	image.fill_rect(Rect2i(15, 19, 3, 2), PINK)
	image.fill_rect(Rect2i(8, 20, 4, 2), PINK)
	image.fill_rect(Rect2i(20, 20, 4, 2), PINK)
	image.fill_rect(Rect2i(15, 22, 2, 2), OUTLINE)
	if is_player:
		image.fill_rect(Rect2i(14, 0, 4, 2), Color("#F6CF79"))
		image.fill_rect(Rect2i(12, 2, 8, 2), Color("#F6CF79"))

	return ImageTexture.create_from_image(image)

func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not is_player or not can_move:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton:
		if GameAudio.sound_button.get_global_rect().has_point(event.position):
			return
	if event is InputEventScreenTouch and event.pressed:
		_update_player_direction(event.position)
	elif event is InputEventScreenDrag:
		_update_player_direction(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_update_player_direction(event.position)

func _update_player_direction(viewport_position: Vector2) -> void:
	var direction := get_canvas_transform().affine_inverse() * viewport_position - global_position
	if direction.length() > 10.0:
		move_direction = direction.normalized()
		steered.emit()

func _physics_process(delta: float) -> void:
	if not can_move or is_eaten:
		return
	shield_seconds = maxf(0.0, shield_seconds - delta)
	spawn_protection_timer = maxf(0.0, spawn_protection_timer - delta)
	if not is_player:
		_bot_think(delta)
	var current_speed: float = maxf(85.0, base_speed / (1.0 + sqrt(mass / 100.0)))
	if speed_seconds > 0.0:
		current_speed *= 1.35
		speed_seconds = maxf(0.0, speed_seconds - delta)
	global_position += move_direction * current_speed * delta
	var center_limit := ARENA_LIMIT - 20.0 * scale.x
	if maxf(absf(global_position.x), absf(global_position.y)) >= center_limit:
		var bounds := Vector2.ONE * center_limit
		global_position = global_position.clamp(-bounds, bounds)
		hit_boundary = true
		is_eaten = true
		can_move = false
		if not is_player:
			queue_free()
		return
	if spawn_protection_timer <= 0.0:
		_eat_overlapping_cats()

func _bot_think(delta: float) -> void:
	think_timer -= delta
	if think_timer > 0.0:
		return
	think_timer = randf_range(0.18, 0.38)
	var nearest_food: Node2D
	var nearest_food_distance := INF
	var threat: Node2D
	var threat_distance := INF
	var prey: Node2D
	var prey_distance := INF
	for other_node in get_tree().get_nodes_in_group("cats"):
		var other: Area2D = other_node as Area2D
		if not is_instance_valid(other) or other == self or bool(other.get("is_eaten")):
			continue
		var distance: float = global_position.distance_squared_to(other.global_position)
		if float(other.get("mass")) > mass * 1.18 and distance < threat_distance:
			threat = other
			threat_distance = distance
		elif mass > float(other.get("mass")) * 1.25 and distance < prey_distance:
			prey = other
			prey_distance = distance
	if is_instance_valid(threat) and threat_distance < 260.0 * 260.0:
		move_direction = (global_position - threat.global_position).normalized()
		return
	if is_instance_valid(prey) and prey_distance < 220.0 * 220.0:
		move_direction = (prey.global_position - global_position).normalized()
		return
	for food_node in get_tree().get_nodes_in_group("food"):
		var food: Node2D = food_node as Node2D
		if not is_instance_valid(food):
			continue
		var distance: float = global_position.distance_squared_to(food.global_position)
		if distance < nearest_food_distance:
			nearest_food = food
			nearest_food_distance = distance
	if is_instance_valid(nearest_food) and nearest_food_distance < 420.0 * 420.0:
		move_direction = (nearest_food.global_position - global_position).normalized()
	elif global_position.distance_to(bot_target) < 50.0:
		bot_target = Vector2(randf_range(-850, 850), randf_range(-850, 850))
		move_direction = (bot_target - global_position).normalized()

func _scale_for_mass(value: float) -> float:
	# A square-root curve makes each pickup visibly affect the cat size.
	return clampf(sqrt(maxf(value, 0.0) / START_MASS), MIN_CAT_SCALE, MAX_CAT_SCALE)

func grow(amount: float) -> void:
	if amount <= 0.0 or is_eaten:
		return
	mass += amount
	var target_scale: float = _scale_for_mass(mass)
	var tween := create_tween()
	tween.tween_method(_set_cat_scale, scale.x, target_scale, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _set_cat_scale(value: float) -> void:
	scale = Vector2.ONE * value
	$NameAnchor.scale = Vector2.ONE / value

func reset_mass() -> void:
	mass = START_MASS
	_set_cat_scale(_scale_for_mass(mass))

func _on_area_entered(area: Area2D) -> void:
	if not is_instance_valid(area) or area.is_queued_for_deletion():
		return
	if is_eaten:
		return
	if area.is_in_group("party_bonus"):
		if is_player and area.consume():
			match area.get("bonus"):
				"shield":
					shield_seconds = 5.0
					bonus_used.emit("Защита от котов на 5 секунд")
				"mass":
					grow(10)
					bonus_used.emit("Подарок! +10 массы")
				"speed":
					speed_seconds = 5.0
					bonus_used.emit("Ускорение на 5 секунд")
	elif area.is_in_group("food"):
		var value: float = float(area.get("food_value"))
		if area.has_method("consume"):
			if not bool(area.call("consume")):
				return
		else:
			area.queue_free()
		grow(value)

func _eat_overlapping_cats() -> void:
	for area in get_overlapping_areas():
		if not area.is_in_group("cats") or area.is_queued_for_deletion() or area.is_eaten:
			continue
		if area.spawn_protection_timer > 0.0 or area.shield_seconds > 0.0 or mass < area.mass * EAT_MASS_RATIO:
			continue
		area.is_eaten = true
		grow(area.mass * 0.75)
		if area.is_player:
			# Keep the player node alive for the camera and results screen.
			area.can_move = false
			area.modulate.a = 0.45
		else:
			area.queue_free()
