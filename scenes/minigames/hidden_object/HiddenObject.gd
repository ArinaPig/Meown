extends Node2D

const LOW_TIME_COLOR := Color("#9C383F")
const SEARCH_LEVELS := preload("res://scenes/minigames/hidden_object/SearchLevels.gd")
const SEARCH_TARGET := preload("res://scenes/minigames/hidden_object/SearchTarget.tscn")
const ROOM_PIXELS_SHADER := preload("res://scenes/minigames/hidden_object/RoomPixels.gdshader")
const UNFOUND_ICON_COLOR := Color(0.18, 0.12, 0.10, 0.75)
const MIN_TOUCH_SIZE := 44.0

@export_range(1, 600, 1) var time_limit_seconds: int = 30

@onready var room: Node2D = $Room
@onready var background: Sprite2D = $Room/Background
@onready var targets: Node2D = $Room/Targets
@onready var interface: VBoxContainer = $UI/Interface
@onready var room_slot: Control = $UI/Interface/RoomSlot
@onready var map_button: Button = $UI/Interface/Header/MapButton
@onready var level_name: Label = $UI/Interface/Header/LevelName
@onready var clock: Label = $UI/Interface/Header/Clock
@onready var icons: HBoxContainer = $UI/Interface/BottomPanel/Icons
@onready var timer: Timer = $LevelTimer
@onready var result: ColorRect = $UI/Result
@onready var result_title: Label = $UI/Result/Center/Panel/Content/Title
@onready var result_summary: Label = $UI/Result/Center/Panel/Content/Summary
@onready var next_button: Button = $UI/Result/Center/Panel/Content/Next
@onready var retry_button: Button = $UI/Result/Center/Panel/Content/Retry
@onready var result_map_button: Button = $UI/Result/Center/Panel/Content/MapButton

var _level_index := 0
var _use_landscape := false
var _found_count := 0
var _finished := false
var _shown_seconds := -1


func _ready() -> void:
	map_button.pressed.connect(GameState.return_to_map)
	result_map_button.pressed.connect(GameState.return_to_map)
	next_button.pressed.connect(_next_level)
	retry_button.pressed.connect(_retry)
	timer.timeout.connect(_finish.bind(false))
	get_viewport().size_changed.connect(_layout_interface)
	room_slot.resized.connect(_fit_room)
	_start_level()
	var dialogue := "search"
	if OS.has_feature("aurora_sdk") and GameState.story_step < GameState.StoryStep.GATHER:
		dialogue = "search_practice"
	GameState.introduce(self, dialogue)


func _start_level() -> void:
	_finished = false
	_found_count = 0
	_shown_seconds = -1
	map_button.disabled = false
	result.hide()
	clock.remove_theme_color_override("font_color")

	for container in [targets, icons]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()

	var level: Dictionary = SEARCH_LEVELS.LEVELS[_level_index]
	level_name.text = "%d/%d · %s" % [_level_index + 1, SEARCH_LEVELS.LEVELS.size(), level["name"]]
	for item in level["items"]:
		var icon := TextureRect.new()
		icon.texture = item["texture"]
		icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.modulate = UNFOUND_ICON_COLOR
		icons.add_child(icon)

		var target := SEARCH_TARGET.instantiate() as Area2D
		var sprite := Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture = item["texture"]
		if level.has("pixel_step"):
			var material := ShaderMaterial.new()
			material.shader = ROOM_PIXELS_SHADER
			sprite.material = material
		target.add_child(sprite)
		var hitbox := CollisionShape2D.new()
		hitbox.name = "Hitbox"
		hitbox.shape = RectangleShape2D.new()
		target.add_child(hitbox)
		targets.add_child(target)
		target.item_found.connect(_on_item_found.bind(icon))

	_layout_interface()
	timer.start(time_limit_seconds)
	_update_clock()
	set_process(true)


func _process(_delta: float) -> void:
	_update_clock()


func _unhandled_input(event: InputEvent) -> void:
	if _finished or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			return
	elif event is InputEventMouseButton:
		if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return
	else:
		return

	for target in targets.get_children():
		if target.try_find_at(event.position):
			get_viewport().set_input_as_handled()
			return


func _layout_interface() -> void:
	var viewport_size := get_viewport_rect().size
	var level: Dictionary = SEARCH_LEVELS.LEVELS[_level_index]
	_use_landscape = viewport_size.x > viewport_size.y and level.has("landscape")
	background.texture = level["landscape"] if _use_landscape else level["portrait"]
	var half_width := viewport_size.x * 0.46
	if viewport_size.x > viewport_size.y and not _use_landscape:
		half_width = minf(half_width, 460.0)
	interface.offset_left = -half_width
	interface.offset_right = half_width
	_size_hud(_display_scale())
	_fit_room.call_deferred()


func _size_hud(display_scale: float) -> void:
	var ui_scale := clampf(display_scale, 0.44, 0.65) / display_scale
	for button in [map_button, result_map_button, next_button, retry_button]:
		button.custom_minimum_size.y = 112.0 * ui_scale
		button.add_theme_font_size_override("font_size", roundi(30.0 * ui_scale))
	map_button.custom_minimum_size.x = 136.0 * ui_scale
	map_button.add_theme_font_size_override("font_size", roundi(26.0 * ui_scale))
	clock.custom_minimum_size.x = 100.0 * ui_scale
	level_name.add_theme_font_size_override("font_size", roundi(30.0 * ui_scale))
	clock.add_theme_font_size_override("font_size", roundi(32.0 * ui_scale))
	result_title.add_theme_font_size_override("font_size", roundi(32.0 * ui_scale))
	result_summary.add_theme_font_size_override("font_size", roundi(30.0 * ui_scale))
	for icon in icons.get_children():
		icon.custom_minimum_size.y = 104.0 * ui_scale


func _display_scale() -> float:
	return maxf(0.01, float(get_window().size.x) / maxf(1.0, get_viewport_rect().size.x))


func _fit_room() -> void:
	var slot := room_slot.get_global_rect()
	if background.texture == null or slot.size.x <= 0.0 or slot.size.y <= 0.0:
		return
	var image_size := background.texture.get_size()
	var room_scale := minf(slot.size.x / image_size.x, slot.size.y / image_size.y)
	room.scale = Vector2.ONE * room_scale
	room.position = slot.get_center() - image_size * room_scale * 0.5

	var min_hitbox := MIN_TOUCH_SIZE / (room_scale * _display_scale())
	var level: Dictionary = SEARCH_LEVELS.LEVELS[_level_index]
	var items: Array = level["items"]
	var pixel_step: float = level.get("pixel_step", 0.0)
	var step := Vector2.ONE * pixel_step
	for index in range(targets.get_child_count()):
		var item: Dictionary = items[index]
		var target := targets.get_child(index) as Area2D
		var image_position: Vector2 = item["wide_position"] if _use_landscape else item["position"]
		var sprite := target.get_node("Sprite") as Sprite2D
		var sprite_width: float = item["size"] * minf(image_size.x, image_size.y)
		var sprite_size := sprite.texture.get_size()
		var world_size := sprite_size * (sprite_width / sprite_size.x)
		var center := image_position * image_size
		if pixel_step > 0.0:
			var pixel_grid := (world_size / step).round().max(Vector2.ONE)
			world_size = pixel_grid * step
			center = (center - world_size * 0.5).snapped(step) + world_size * 0.5
			(sprite.material as ShaderMaterial).set_shader_parameter("sample_step", Vector2.ONE / pixel_grid)
		target.position = center
		sprite.scale = world_size / sprite_size

		var hitbox := target.get_node("Hitbox") as CollisionShape2D
		var hitbox_shape := hitbox.shape as RectangleShape2D
		hitbox_shape.size = world_size.max(Vector2.ONE * min_hitbox)


func _update_clock() -> void:
	var seconds := ceili(timer.time_left)
	if seconds == _shown_seconds:
		return
	_shown_seconds = seconds
	clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	if seconds <= 10:
		clock.add_theme_color_override("font_color", LOW_TIME_COLOR)


func _on_item_found(icon: TextureRect) -> void:
	if _finished or timer.time_left <= 0.0:
		return
	icon.modulate = Color.WHITE
	_found_count += 1
	if _found_count == icons.get_child_count():
		_finish(true)


func _finish(won: bool) -> void:
	if _finished:
		return
	_finished = true
	if not won:
		_update_clock()
	timer.stop()
	set_process(false)
	map_button.disabled = true
	for target in targets.get_children():
		target.input_pickable = false

	var has_next_level := _level_index + 1 < SEARCH_LEVELS.LEVELS.size()
	if won and not has_next_level:
		GameState.complete_search()
	if not won:
		result_title.text = "Время вышло!"
	elif has_next_level:
		result_title.text = "Все предметы найдены!"
	else:
		result_title.text = "Все комнаты пройдены!"
	result_summary.text = "Найдено: %d из %d" % [_found_count, icons.get_child_count()]
	next_button.visible = won and has_next_level
	result.show()
	if next_button.visible:
		next_button.grab_focus()
	else:
		retry_button.grab_focus()


func _next_level() -> void:
	_level_index += 1
	_start_level()


func _retry() -> void:
	_start_level()
