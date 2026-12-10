extends Node2D

const RESULT_PANEL := preload("res://scenes/minigames/ResultPanel.tscn")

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
@onready var navigation: HBoxContainer = $UI/Navigation
@onready var navigation_spacer: Control = $UI/Navigation/Spacer
@onready var sound_slot: GameAudio.SoundButtonSlot = $UI/Navigation/SoundSlot
@onready var map_button: Button = $UI/Navigation/MapButton
@onready var header: HBoxContainer = $UI/Interface/Header
@onready var level_name: Label = $UI/Interface/Header/LevelName
@onready var clock: Label = $UI/Interface/Header/Clock
@onready var clock_spacer: Control = $UI/Interface/Header/ClockSpacer
@onready var icons: HBoxContainer = $UI/Interface/BottomPanel/Icons
@onready var timer: Timer = $LevelTimer
var result: Control

var _level_index := 0
var _use_landscape := false
var _found_count := 0
var _finished := false
var _shown_seconds := -1


var pickup_sound := AudioStreamPlayer.new()

func _ready() -> void:
	pickup_sound.bus = &"Effects"
	pickup_sound.stream = preload("res://assets/minigames/sounds/found.wav")
	add_child(pickup_sound)
	sound_slot.custom_minimum_size = GameAudio.BUTTON_SIZE
	GameAudio.place_button_at(sound_slot)
	map_button.pressed.connect(GameState.return_to_map)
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
	if is_instance_valid(result):
		result.queue_free()
		result = null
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

	if GameAudio.sound_button.get_global_rect().has_point(event.position):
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
	var safe := GameState.interface_safe_rect(get_viewport())
	var compact_landscape := _use_landscape and GameState.uses_compact_landscape(safe.size)
	var half_width := safe.size.x * 0.46
	if compact_landscape:
		half_width = safe.size.x * 0.5 - GameAudio.BUTTON_INSET
	elif viewport_size.x > viewport_size.y and not _use_landscape:
		half_width = minf(half_width, 460.0)
	var center_offset := safe.get_center().x - viewport_size.x * 0.5
	interface.offset_left = center_offset - half_width
	interface.offset_right = center_offset + half_width
	interface.offset_top = safe.position.y + GameAudio.BUTTON_INSET
	navigation.position = safe.position + Vector2.ONE * GameAudio.BUTTON_INSET
	navigation.size = Vector2(safe.size.x - 2 * GameAudio.BUTTON_INSET, GameAudio.BUTTON_SIZE.y)
	navigation_spacer.visible = not compact_landscape
	var header_parent: BoxContainer = navigation if compact_landscape else interface
	if header.get_parent() != header_parent:
		header.reparent(header_parent, false)
		header_parent.move_child(header, 1)
	interface.add_theme_constant_override("separation", 8 if compact_landscape else 12)
	interface.offset_bottom = safe.end.y - viewport_size.y - 16
	_size_hud(safe.size, compact_landscape)
	_fit_room.call_deferred()


func _size_hud(available: Vector2, compact_landscape: bool) -> void:
	var ui_scale := clampf(minf(available.x, available.y) / 480.0, 0.9, 1.25)
	clock.custom_minimum_size.x = 76 * ui_scale
	clock_spacer.custom_minimum_size.x = clock.custom_minimum_size.x
	level_name.add_theme_font_size_override("font_size", roundi(22.0 * ui_scale))
	clock.add_theme_font_size_override("font_size", roundi(22.0 * ui_scale))
	for icon in icons.get_children():
		icon.custom_minimum_size.y = (62.0 if compact_landscape else 78.0) * ui_scale


func _fit_room() -> void:
	var slot := room_slot.get_global_rect()
	if background.texture == null or slot.size.x <= 0.0 or slot.size.y <= 0.0:
		return
	var image_size := background.texture.get_size()
	var room_scale := minf(slot.size.x / image_size.x, slot.size.y / image_size.y)
	room.scale = Vector2.ONE * room_scale
	room.position = slot.get_center() - image_size * room_scale * 0.5

	var min_hitbox := MIN_TOUCH_SIZE / room_scale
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
	pickup_sound.play()
	icon.modulate = Color.WHITE
	icon.pivot_offset = icon.size / 2
	var bounce := icon.create_tween()
	bounce.tween_property(icon, "scale", Vector2.ONE * 1.18, 0.10)
	bounce.tween_property(icon, "scale", Vector2.ONE, 0.15)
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
	var panel = RESULT_PANEL.instantiate()
	result = panel
	$UI.add_child(panel)
	var summary := "Найдено предметов: %d из %d" % [_found_count, icons.get_child_count()]
	if won and not has_next_level:
		panel.present_victory("Все комнаты пройдены!", summary)
	elif won:
		panel.present("Все предметы найдены!", summary, _retry, _next_level, "Следующая комната")
	else:
		panel.present("Время вышло!", summary, _retry)

func _next_level() -> void:
	_level_index += 1
	_start_level()


func _retry() -> void:
	_start_level()
